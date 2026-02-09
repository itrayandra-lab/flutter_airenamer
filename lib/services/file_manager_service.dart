import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/file_item.dart';
import 'hive_search_service.dart';

class FileManagerService {
  static Directory? _currentDirectory;
  static List<String> _pathHistory = [];
  static List<String> _navigationHistory = [];
  static int _currentHistoryIndex = -1;
  
  // Batch processing configuration
  static const int _defaultBatchSize = 10;
  static const int _batchDelayMs = 1000; // 1 second between batches
  static const int _fileDelayMs = 50;    // 50ms between files
  static const int _metadataDelayMs = 100; // 100ms for metadata operations
  
  // Cancellation support
  static bool _isCancelled = false;
  static String _cancellationReason = '';

  // Cancellation management
  static void cancelOrganization([String reason = 'User cancelled']) {
    _isCancelled = true;
    _cancellationReason = reason;
  }
  
  static void resetCancellation() {
    _isCancelled = false;
    _cancellationReason = '';
  }
  
  static bool get isCancelled => _isCancelled;
  static String get cancellationReason => _cancellationReason;

  static Directory? get currentDirectory => _currentDirectory;
  static List<String> get currentPath => _pathHistory;
  static bool get canGoBack => _currentHistoryIndex > 0;
  static bool get canGoForward => _currentHistoryIndex < _navigationHistory.length - 1;

  // Initialize dengan current directory
  static Future<void> initialize() async {
    try {
      _currentDirectory = Directory.current;
      _pathHistory = ['This PC', 'Current Directory'];
    } catch (e) {
      // Fallback
      _currentDirectory = Directory.current;
      _pathHistory = ['This PC'];
    }
  }

  // Get files dan folders dari directory saat ini
  static Future<List<FileItem>> getFiles() async {
    if (_currentDirectory == null) await initialize();
    
    try {
      final entities = await _currentDirectory!.list().toList();
      List<FileItem> items = [];

      for (var entity in entities) {
        try {
          final stat = await entity.stat();
          final name = entity.path.split(Platform.pathSeparator).last;
          
          if (entity is Directory) {
            items.add(FileItem(
              name: name,
              icon: Icons.folder,
              type: 'Folder',
              size: '${await _getDirectoryItemCount(entity)} items',
              dateModified: stat.modified,
              path: entity.path,
            ));
          } else if (entity is File) {
            final extension = name.split('.').last.toLowerCase();
            items.add(FileItem(
              name: name,
              icon: _getFileIcon(extension),
              type: _getFileType(extension),
              size: _formatFileSize(stat.size),
              dateModified: stat.modified,
              path: entity.path,
            ));
          }
        } catch (e) {
          // Skip files yang tidak bisa diakses
          continue;
        }
      }

      // Sort: folders first, then files, alphabetically
      items.sort((a, b) {
        if (a.type == 'Folder' && b.type != 'Folder') return -1;
        if (a.type != 'Folder' && b.type == 'Folder') return 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

      return items;
    } catch (e) {
      return [];
    }
  }

  // Navigate ke directory
  static Future<bool> navigateToDirectory(String path) async {
    try {
      final dir = Directory(path);
      if (await dir.exists()) {
        _currentDirectory = dir;
        _updatePathHistory(path);
        _addToNavigationHistory(path);
        return true;
      }
    } catch (e) {
      // Handle error
    }
    return false;
  }

  // Navigate back in history
  static Future<bool> navigateBack() async {
    if (!canGoBack) return false;
    
    _currentHistoryIndex--;
    final path = _navigationHistory[_currentHistoryIndex];
    
    try {
      final dir = Directory(path);
      if (await dir.exists()) {
        _currentDirectory = dir;
        _updatePathHistory(path);
        return true;
      }
    } catch (e) {
      // Handle error
    }
    return false;
  }

  // Navigate forward in history
  static Future<bool> navigateForward() async {
    if (!canGoForward) return false;
    
    _currentHistoryIndex++;
    final path = _navigationHistory[_currentHistoryIndex];
    
    try {
      final dir = Directory(path);
      if (await dir.exists()) {
        _currentDirectory = dir;
        _updatePathHistory(path);
        return true;
      }
    } catch (e) {
      // Handle error
    }
    return false;
  }

  // Navigate to parent directory
  static Future<bool> navigateUp() async {
    if (_currentDirectory == null) return false;
    
    try {
      final parent = _currentDirectory!.parent;
      if (await parent.exists()) {
        return await navigateToDirectory(parent.path);
      }
    } catch (e) {
      // Handle error
    }
    return false;
  }

  // Navigate to specific path from breadcrumb
  static Future<bool> navigateToPathIndex(int index) async {
    if (index < 0 || index >= _pathHistory.length) return false;
    
    // Reconstruct path from breadcrumb
    String path = '';
    if (index == 0) {
      // This PC - go to current directory root
      return await navigateToDirectory(_currentDirectory?.path ?? Directory.current.path);
    } else {
      // Build path from segments
      List<String> segments = [];
      for (int i = 1; i <= index; i++) {
        if (i == 1 && _pathHistory[i].endsWith(':')) {
          segments.add(_pathHistory[i] + Platform.pathSeparator);
        } else {
          segments.add(_pathHistory[i]);
        }
      }
      path = segments.join(Platform.pathSeparator);
    }
    
    return await navigateToDirectory(path);
  }

  // Rename file/folder
  static Future<bool> renameItem(String oldPath, String newName) async {
    try {
      print('Attempting to rename: $oldPath to $newName');
      
      final entity = FileSystemEntity.isDirectorySync(oldPath) 
          ? Directory(oldPath) 
          : File(oldPath);
      
      final parentPath = entity.parent.path;
      final newPath = '$parentPath${Platform.pathSeparator}$newName';
      
      print('New path will be: $newPath');
      
      // Check if new path already exists
      if (await FileSystemEntity.isDirectory(newPath) || await FileSystemEntity.isFile(newPath)) {
        print('Error: File/folder with name $newName already exists');
        return false;
      }
      
      await entity.rename(newPath);
      print('Rename successful');
      return true;
    } catch (e) {
      print('Rename error: $e');
      return false;
    }
  }

  // Move file/folder
  static Future<bool> moveItem(String sourcePath, String destinationDir) async {
    try {
      final entity = FileSystemEntity.isDirectorySync(sourcePath) 
          ? Directory(sourcePath) 
          : File(sourcePath);
      
      final fileName = sourcePath.split(Platform.pathSeparator).last;
      final newPath = '$destinationDir${Platform.pathSeparator}$fileName';
      
      await entity.rename(newPath);
      return true;
    } catch (e) {
      print('Move error: $e');
      return false;
    }
  }

  // Create new folder
  static Future<bool> createFolder(String folderName) async {
    try {
      if (_currentDirectory == null) return false;
      
      print('Creating folder: $folderName in ${_currentDirectory!.path}');
      
      final newFolderPath = '${_currentDirectory!.path}${Platform.pathSeparator}$folderName';
      
      // Check if folder already exists
      if (await Directory(newFolderPath).exists()) {
        print('Error: Folder $folderName already exists');
        return false;
      }
      
      final newFolder = Directory(newFolderPath);
      await newFolder.create();
      print('Folder created successfully');
      return true;
    } catch (e) {
      print('Create folder error: $e');
      return false;
    }
  }

  // Get file extension category
  static String getFileCategory(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    
    switch (extension) {
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'gif':
      case 'bmp':
      case 'webp':
      case 'svg':
      case 'tiff':
        return 'IMG';
      
      case 'mp4':
      case 'avi':
      case 'mov':
      case 'wmv':
      case 'flv':
      case 'webm':
      case 'mkv':
      case '3gp':
        return 'VID';
      
      case 'doc':
      case 'docx':
        return 'DOC';
      
      case 'xls':
      case 'xlsx':
      case 'csv':
        return 'EXCEL';
      
      case 'pdf':
        return 'PDF';
      
      case 'txt':
      case 'md':
      case 'json':
      case 'xml':
      case 'html':
      case 'css':
      case 'js':
      case 'ts':
      case 'dart':
      case 'py':
      case 'java':
      case 'cpp':
      case 'c':
      case 'h':
      case 'cs':
      case 'php':
      case 'rb':
      case 'go':
      case 'rs':
      case 'yaml':
      case 'yml':
      case 'ini':
      case 'cfg':
      case 'conf':
      case 'log':
        return 'FILE';
      
      default:
        return 'OTHER';
    }
  }

  // Get file creation date
  static Future<DateTime> getFileCreationDate(String filePath) async {
    try {
      final file = File(filePath);
      final stat = await file.stat();
      return stat.changed; // Use changed date as creation date
    } catch (e) {
      return DateTime.now(); // Fallback to current date
    }
  }

  // Monitor system resources and adjust batch size if needed
  static int _calculateOptimalBatchSize(int totalFiles) {
    if (totalFiles <= 50) return 5;        // Small batch for small jobs
    if (totalFiles <= 200) return 10;      // Medium batch for medium jobs
    if (totalFiles <= 500) return 15;      // Larger batch for big jobs
    return 20;                             // Maximum batch size for very large jobs
  }
  
  // Safe file operation with retry mechanism
  static Future<bool> _safeFileOperation(
    String operation,
    Future<bool> Function() fileOperation,
    Function(String) onProgress,
    String fileName,
  ) async {
    const int maxRetries = 3;
    int retryCount = 0;
    
    while (retryCount < maxRetries) {
      try {
        final result = await fileOperation();
        return result;
      } catch (e) {
        retryCount++;
        if (retryCount < maxRetries) {
          onProgress('$operation failed for $fileName, retrying ($retryCount/$maxRetries)...');
          await Future.delayed(Duration(milliseconds: 500 * retryCount)); // Exponential backoff
        } else {
          onProgress('$operation failed for $fileName after $maxRetries attempts: $e');
          return false;
        }
      }
    }
    return false;
  }
  static String cleanEventNameForFilename(String eventName) {
    // Remove or replace invalid filename characters
    String cleaned = eventName
        .replaceAll(RegExp(r'[<>:"/\\|?*]'), '-') // Replace invalid chars with dash
        .replaceAll(RegExp(r'\s+'), '-') // Replace multiple spaces with single dash
        .trim();
    
    // Remove leading/trailing dashes and clean up multiple consecutive dashes
    cleaned = cleaned.replaceAll(RegExp(r'^-+|-+$'), '');
    cleaned = cleaned.replaceAll(RegExp(r'-+'), '-');
    
    // Ensure it's not empty
    if (cleaned.isEmpty) {
      cleaned = 'Event';
    }
    
    return cleaned;
  }
  static String formatDateForFilename(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  /// Batch save metadata to Hive database in background
  static Future<void> _batchSaveMetadataToHive(List<Map<String, dynamic>> entries) async {
    // Run in background without blocking
    Future.microtask(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final fastSearchEnabled = prefs.getBool('fast_search_enabled') ?? false;
        
        if (!fastSearchEnabled) {
          print('Search Mode disabled, skipping database save');
          return;
        }
        
        print('Background: Saving ${entries.length} metadata entries to database...');
        
        final hiveService = HiveSearchService();
        await hiveService.initialize();
        
        int successCount = 0;
        int failCount = 0;
        
        // Batch update
        for (final entry in entries) {
          try {
            await hiveService.updateOrAddFileWithMetadata(
              entry['filePath'] as String,
              entry['metadata'] as Map<String, dynamic>,
            );
            successCount++;
          } catch (e) {
            failCount++;
            print('Failed to save metadata for ${entry['filePath']}: $e');
          }
        }
        
        print('Background: Metadata save completed - $successCount success, $failCount failed');
      } catch (e) {
        // Silent fail - don't block main process
        print('Background batch metadata save error: $e');
      }
    });
  }

  // Metadata structure for files
  static Map<String, dynamic> createFileMetadata({
    required String eventName,
    required String division,
    DateTime? selectedDate,
    List<String>? people,
    List<String>? tags,
    String? description,
    required DateTime processedDate,
  }) {
    return {
      'eventName': eventName,
      'division': division,
      'date': selectedDate?.toIso8601String(),
      'people': people ?? [],
      'tags': tags ?? [],
      'description': description ?? '',
      'processedDate': processedDate.toIso8601String(),
      'version': '1.0',
    };
  }

  // Write metadata to file using Windows NTFS Alternate Data Stream
  static Future<bool> writeFileMetadata(String filePath, Map<String, dynamic> metadata) async {
    try {
      final metadataJson = jsonEncode(metadata);
      
      // Escape quotes in JSON for PowerShell
      final escapedJson = metadataJson.replaceAll("'", "''");
      
      // Use PowerShell to write to alternate data stream
      final result = await Process.run('powershell', [
        '-Command',
        'Set-Content -Path "$filePath" -Value \'$escapedJson\' -Stream fileorganizer_metadata'
      ]);
      
      if (result.exitCode == 0) {
        print('✅ Metadata written to: $filePath');
        return true;
      } else {
        print('❌ Failed to write metadata: ${result.stderr}');
        return false;
      }
    } catch (e) {
      print('❌ Error writing metadata: $e');
      return false;
    }
  }

  // Read metadata from file using Windows NTFS Alternate Data Stream
  static Future<Map<String, dynamic>?> readFileMetadata(String filePath) async {
    try {
      // Use PowerShell to read from alternate data stream
      final result = await Process.run('powershell', [
        '-Command',
        'Get-Content -Path "$filePath" -Stream fileorganizer_metadata -ErrorAction SilentlyContinue'
      ]);
      
      if (result.exitCode == 0 && result.stdout.toString().trim().isNotEmpty) {
        final metadataJson = result.stdout.toString().trim();
        final metadata = jsonDecode(metadataJson) as Map<String, dynamic>;
        return metadata;
      }
    } catch (e) {
      print('Error reading metadata: $e');
    }
    return null;
  }

  // Check if file has metadata
  static Future<bool> hasFileMetadata(String filePath) async {
    try {
      final result = await Process.run('powershell', [
        '-Command',
        'Get-Item -Path "$filePath" -Stream fileorganizer_metadata -ErrorAction SilentlyContinue'
      ]);
      
      return result.exitCode == 0;
    } catch (e) {
      return false;
    }
  }

  // List all alternate data streams for a file (for debugging)
  static Future<List<String>> listFileStreams(String filePath) async {
    try {
      final result = await Process.run('powershell', [
        '-Command',
        'Get-Item -Path "$filePath" -Stream * | Select-Object -ExpandProperty Stream'
      ]);
      
      if (result.exitCode == 0) {
        final streams = result.stdout.toString()
            .split('\n')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
        return streams;
      }
    } catch (e) {
      print('Error listing streams: $e');
    }
    return [];
  }
  // Start file organization process with batch processing and cancellation support
  static Future<bool> startFileOrganization({
    required List<String> selectedFilePaths,
    required String eventName,
    required String division,
    DateTime? selectedDate,
    List<String>? people,
    List<String>? tags,
    String? description,
    required Function(String) onProgress,
  }) async {
    try {
      if (_currentDirectory == null) return false;
      
      // Reset cancellation state
      resetCancellation();
      
      // Filter only files (not folders) from selectedFilePaths
      List<String> filesToProcess = [];
      for (String path in selectedFilePaths) {
        final fileSystemEntity = FileSystemEntity.typeSync(path);
        if (fileSystemEntity == FileSystemEntityType.file) {
          filesToProcess.add(path);
        }
      }
      
      // If no files to process, show message and return
      if (filesToProcess.isEmpty) {
        onProgress('No files selected. Folders are not processed.');
        await Future.delayed(const Duration(seconds: 2));
        return false;
      }
      
      // List to collect metadata for batch save
      final List<Map<String, dynamic>> metadataEntries = [];
      
      onProgress('Starting file organization...');
      await Future.delayed(const Duration(milliseconds: 500));
      
      // Check for cancellation
      if (_isCancelled) {
        onProgress('Organization cancelled: $_cancellationReason');
        return false;
      }
      
      // Create metadata for all files
      final processedDate = DateTime.now();
      final metadata = createFileMetadata(
        eventName: eventName,
        division: division,
        selectedDate: selectedDate,
        people: people,
        tags: tags,
        description: description,
        processedDate: processedDate,
      );
      
      onProgress('Preparing metadata...');
      await Future.delayed(const Duration(milliseconds: 300));
      
      if (_isCancelled) {
        onProgress('Organization cancelled: $_cancellationReason');
        return false;
      }
      
      // Group files by category
      Map<String, List<String>> categorizedFiles = {};
      Map<String, int> categoryCounters = {};
      
      // Format event name for folder: uppercase with underscores
      final formattedEventName = eventName.trim().toUpperCase().replaceAll(' ', '_');
      
      onProgress('Analyzing files...');
      await Future.delayed(const Duration(milliseconds: 300));
      
      for (String filePath in filesToProcess) {
        if (_isCancelled) {
          onProgress('Organization cancelled during analysis: $_cancellationReason');
          return false;
        }
        
        final file = File(filePath);
        if (!await file.exists()) continue;
        
        final fileName = filePath.split(Platform.pathSeparator).last;
        final category = getFileCategory(fileName);
        
        // Create folder name with format: CATEGORY_EVENT_NAME
        final folderName = '${category}_$formattedEventName';
        
        if (!categorizedFiles.containsKey(folderName)) {
          categorizedFiles[folderName] = [];
          categoryCounters[folderName] = 0;
        }
        
        categorizedFiles[folderName]!.add(filePath);
      }
      
      // Create folders for each category (only if they don't exist)
      onProgress('Creating category folders...');
      await Future.delayed(const Duration(milliseconds: 500));
      
      if (_isCancelled) {
        onProgress('Organization cancelled: $_cancellationReason');
        return false;
      }
      
      Set<String> createdFolders = {}; // Track created folders
      
      for (String folderName in categorizedFiles.keys) {
        if (_isCancelled) {
          onProgress('Organization cancelled during folder creation: $_cancellationReason');
          return false;
        }
        
        final folderPath = '${_currentDirectory!.path}${Platform.pathSeparator}$folderName';
        final folder = Directory(folderPath);
        
        if (!await folder.exists() && !createdFolders.contains(folderName)) {
          await folder.create();
          createdFolders.add(folderName);
          onProgress('Creating folder: $folderName');
          await Future.delayed(const Duration(milliseconds: 200));
        } else if (await folder.exists()) {
          onProgress('Using existing folder: $folderName');
          await Future.delayed(const Duration(milliseconds: 100));
        }
      }
      
      // Process files in batches to prevent system overload
      final totalFiles = filesToProcess.length;
      final optimalBatchSize = _calculateOptimalBatchSize(totalFiles);
      int processedFiles = 0;
      int metadataSuccessCount = 0;
      int failedFiles = 0;
      
      onProgress('Starting batch processing ($optimalBatchSize files per batch)...');
      await Future.delayed(const Duration(milliseconds: 300));
      
      for (String folderName in categorizedFiles.keys) {
        if (_isCancelled) {
          onProgress('Organization cancelled: $_cancellationReason');
          onProgress('Partial completion: $processedFiles/$totalFiles files processed');
          return false;
        }
        
        final files = categorizedFiles[folderName]!;
        categoryCounters[folderName] = 0;
        
        // Process files in batches
        for (int batchStart = 0; batchStart < files.length; batchStart += optimalBatchSize) {
          if (_isCancelled) {
            onProgress('Organization cancelled during batch processing: $_cancellationReason');
            onProgress('Partial completion: $processedFiles/$totalFiles files processed');
            return false;
          }
          
          final batchEnd = (batchStart + optimalBatchSize < files.length) 
              ? batchStart + optimalBatchSize 
              : files.length;
          
          final batch = files.sublist(batchStart, batchEnd);
          final batchNumber = (batchStart ~/ optimalBatchSize) + 1;
          final totalBatches = ((files.length - 1) ~/ optimalBatchSize) + 1;
          
          onProgress('Processing batch $batchNumber/$totalBatches for $folderName (${batch.length} files)');
          await Future.delayed(const Duration(milliseconds: 200));
          
          // Process each file in the current batch
          for (String filePath in batch) {
            if (_isCancelled) {
              onProgress('Organization cancelled: $_cancellationReason');
              onProgress('Partial completion: $processedFiles/$totalFiles files processed');
              return false;
            }
            
            processedFiles++;
            final file = File(filePath);
            if (!await file.exists()) {
              failedFiles++;
              continue;
            }
            
            final fileName = filePath.split(Platform.pathSeparator).last;
            final fileExtension = fileName.contains('.') ? '.${fileName.split('.').last}' : '';
            
            // Determine date to use
            DateTime dateToUse;
            if (selectedDate != null) {
              dateToUse = selectedDate;
            } else {
              dateToUse = await getFileCreationDate(filePath);
            }
            
            // Generate new filename
            categoryCounters[folderName] = categoryCounters[folderName]! + 1;
            final counter = categoryCounters[folderName]!.toString().padLeft(3, '0');
            final dateStr = formatDateForFilename(dateToUse);
            final cleanEventName = cleanEventNameForFilename(eventName);
            final newFileName = '$cleanEventName-$dateStr-$counter$fileExtension';
            
            // Move and rename file
            final newFilePath = '${_currentDirectory!.path}${Platform.pathSeparator}$folderName${Platform.pathSeparator}$newFileName';
            
            onProgress('$fileName → $folderName/$newFileName ($processedFiles/$totalFiles)');
            
            bool operationSuccess = true;
            
            // Write metadata with retry mechanism
            final metadataSuccess = await _safeFileOperation(
              'Metadata embedding',
              () async => await writeFileMetadata(filePath, metadata),
              onProgress,
              fileName,
            );
            
            if (metadataSuccess) {
              metadataSuccessCount++;
            }
            
            // Small delay to prevent system overload
            await Future.delayed(Duration(milliseconds: _metadataDelayMs));
            
            // Check for cancellation before file operation
            if (_isCancelled) {
              onProgress('Organization cancelled: $_cancellationReason');
              onProgress('Partial completion: $processedFiles/$totalFiles files processed');
              return false;
            }
            
            // Move and rename file with retry mechanism
            final moveSuccess = await _safeFileOperation(
              'File move/rename',
              () async {
                await file.rename(newFilePath);
                return true;
              },
              onProgress,
              fileName,
            );
            
            if (moveSuccess) {
              // Verify metadata is still accessible after move
              if (metadataSuccess) {
                final verifyMetadata = await readFileMetadata(newFilePath);
                if (verifyMetadata == null) {
                  onProgress('Warning: Metadata verification failed for $newFileName');
                } else {
                  // Collect metadata for batch save (don't wait)
                  metadataEntries.add({
                    'filePath': newFilePath,
                    'metadata': metadata,
                  });
                }
              }
            } else {
              failedFiles++;
              operationSuccess = false;
            }
            
            // Small delay between files to prevent system overload
            await Future.delayed(Duration(milliseconds: _fileDelayMs));
          }
          
          // Longer delay between batches to allow system recovery
          if (batchEnd < files.length) {
            onProgress('Batch $batchNumber completed, pausing...');
            await Future.delayed(Duration(milliseconds: _batchDelayMs));
          }
        }
      }
      
      // Final summary
      final successFiles = processedFiles - failedFiles;
      onProgress('File organization completed!');
      onProgress('Summary: $successFiles successful, $failedFiles failed, $metadataSuccessCount with metadata');
      
      // Save all metadata to database in background (non-blocking)
      if (metadataEntries.isNotEmpty) {
        onProgress('Saving metadata to database in background...');
        _batchSaveMetadataToHive(metadataEntries);
      }
      
      await Future.delayed(const Duration(milliseconds: 500));
      
      return true;
    } catch (e) {
      onProgress('Error during organization: $e');
      print('Organization error: $e');
      return false;
    }
  }

  // Helper methods
  static void _addToNavigationHistory(String path) {
    // Remove any forward history if we're navigating to a new path
    if (_currentHistoryIndex < _navigationHistory.length - 1) {
      _navigationHistory = _navigationHistory.sublist(0, _currentHistoryIndex + 1);
    }
    
    _navigationHistory.add(path);
    _currentHistoryIndex = _navigationHistory.length - 1;
  }

  static void _updatePathHistory(String path) {
    final parts = path.split(Platform.pathSeparator);
    _pathHistory = ['This PC'];
    
    for (int i = 0; i < parts.length; i++) {
      if (parts[i].isNotEmpty) {
        _pathHistory.add(parts[i]);
      }
    }
  }

  static Future<int> _getDirectoryItemCount(Directory dir) async {
    try {
      return await dir.list().length;
    } catch (e) {
      return 0;
    }
  }

  static IconData _getFileIcon(String extension) {
    switch (extension) {
      case 'pdf':
        return Icons.picture_as_pdf;
      case 'doc':
      case 'docx':
        return Icons.description;
      case 'xls':
      case 'xlsx':
        return Icons.table_chart;
      case 'ppt':
      case 'pptx':
        return Icons.slideshow;
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'gif':
      case 'bmp':
        return Icons.image;
      case 'mp4':
      case 'avi':
      case 'mov':
      case 'wmv':
        return Icons.video_file;
      case 'mp3':
      case 'wav':
      case 'flac':
        return Icons.audio_file;
      case 'zip':
      case 'rar':
      case '7z':
        return Icons.archive;
      case 'txt':
        return Icons.text_snippet;
      case 'exe':
        return Icons.apps;
      default:
        return Icons.insert_drive_file;
    }
  }

  static String _getFileType(String extension) {
    switch (extension) {
      case 'pdf':
        return 'PDF Document';
      case 'doc':
      case 'docx':
        return 'Word Document';
      case 'xls':
      case 'xlsx':
        return 'Excel Spreadsheet';
      case 'ppt':
      case 'pptx':
        return 'PowerPoint Presentation';
      case 'jpg':
      case 'jpeg':
        return 'JPEG Image';
      case 'png':
        return 'PNG Image';
      case 'gif':
        return 'GIF Image';
      case 'mp4':
        return 'MP4 Video';
      case 'mp3':
        return 'MP3 Audio';
      case 'zip':
        return 'ZIP Archive';
      case 'txt':
        return 'Text Document';
      case 'exe':
        return 'Application';
      default:
        return '${extension.toUpperCase()} File';
    }
  }

  static String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  // Get current directory path
  static String getCurrentDirectory() {
    if (_currentDirectory == null) {
      return Directory.current.path;
    }
    return _currentDirectory!.path;
  }

  // Move file to destination directory
  static Future<bool> moveFile(String sourcePath, String destinationDirectory) async {
    try {
      final sourceFile = File(sourcePath);
      
      // Check if source file exists
      if (!await sourceFile.exists()) {
        print('Source file does not exist: $sourcePath');
        return false;
      }

      // Get filename
      final fileName = sourcePath.split(Platform.pathSeparator).last;
      
      // Build destination path
      final destinationPath = '$destinationDirectory${Platform.pathSeparator}$fileName';
      
      // Check if destination already exists
      if (await File(destinationPath).exists()) {
        print('File already exists at destination: $destinationPath');
        return false;
      }

      // Use PowerShell to move file (preserves metadata better than Dart's rename)
      final result = await Process.run(
        'powershell',
        [
          '-Command',
          'Move-Item -Path "${sourcePath.replaceAll('/', '\\')}" -Destination "${destinationPath.replaceAll('/', '\\')}" -Force'
        ],
      );

      if (result.exitCode == 0) {
        print('Successfully moved: $fileName to $destinationDirectory');
        return true;
      } else {
        print('Failed to move file: ${result.stderr}');
        return false;
      }
    } catch (e) {
      print('Error moving file: $e');
      return false;
    }
  }
}
