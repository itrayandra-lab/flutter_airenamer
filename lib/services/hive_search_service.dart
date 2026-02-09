import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:watcher/watcher.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fast search service with Hive database
class HiveSearchService {
  static final HiveSearchService _instance = HiveSearchService._internal();
  factory HiveSearchService() => _instance;
  HiveSearchService._internal();

  Box<FileEntry>? _fileBox;
  bool _isIndexing = false;
  bool _isInitialized = false;
  Isolate? _scanIsolate;
  ReceivePort? _receivePort;
  DirectoryWatcher? _watcher;
  
  final _progressController = StreamController<SearchProgress>.broadcast();
  Stream<SearchProgress> get progressStream => _progressController.stream;
  
  int _totalFiles = 0;
  int _filesProcessed = 0;
  
  bool get isIndexing => _isIndexing;
  bool get isInitialized => _isInitialized;
  int get totalFiles => _totalFiles;
  int get filesProcessed => _filesProcessed;
  Box<FileEntry>? get fileBox => _fileBox;

  /// Initialize Hive
  Future<void> initialize() async {
    if (_isInitialized) return;
    
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final hivePath = '${appDir.path}/raymaizing/hive';
      
      await Hive.initFlutter(hivePath);
      
      // Register adapter if not already registered
      if (!Hive.isAdapterRegistered(0)) {
        Hive.registerAdapter(FileEntryAdapter());
      }
      
      _fileBox = await Hive.openBox<FileEntry>('files');
      _isInitialized = true;
      _totalFiles = _fileBox!.length;
      
    } catch (e) {
      // Silent fail
    }
  }

  /// Start indexing in background
  Future<void> startIndexing(String rootPath, {bool forceReindex = false}) async {
    if (!_isInitialized) {
      await initialize();
    }
    
    if (_isIndexing) return;
    
    _isIndexing = true;
    _filesProcessed = 0;
    
    _progressController.add(SearchProgress(
      status: SearchStatus.started,
      filesProcessed: 0,
      totalFiles: _totalFiles,
    ));
    
    try {
      if (forceReindex) {
        await _fileBox!.clear();
        _totalFiles = 0;
      }
      
      _receivePort = ReceivePort();
      
      _scanIsolate = await Isolate.spawn(
        _scanFilesInIsolate,
        _IsolateParams(
          rootPath: rootPath,
          sendPort: _receivePort!.sendPort,
        ),
      );
      
      await for (final message in _receivePort!) {
        if (message is List<Map<String, dynamic>>) {
          await _insertBatch(message);
          _filesProcessed += message.length;
          _totalFiles = _filesProcessed;
          
          _progressController.add(SearchProgress(
            status: SearchStatus.indexing,
            filesProcessed: _filesProcessed,
            totalFiles: _totalFiles,
          ));
        } else if (message is _IsolateComplete) {
          _isIndexing = false;
          
          _progressController.add(SearchProgress(
            status: SearchStatus.completed,
            filesProcessed: _filesProcessed,
            totalFiles: _totalFiles,
          ));
          
          _startFileWatcher(rootPath);
          break;
        } else if (message is _IsolateError) {
          _isIndexing = false;
          
          _progressController.add(SearchProgress(
            status: SearchStatus.error,
            error: message.error,
          ));
          break;
        }
      }
      
      _receivePort?.close();
      _scanIsolate?.kill();
      
    } catch (e) {
      _isIndexing = false;
    }
  }

  /// Insert batch of files
  Future<void> _insertBatch(List<Map<String, dynamic>> entries) async {
    if (_fileBox == null) return;
    
    for (final entry in entries) {
      // Normalize path - remove double slashes and extra characters
      final normalizedPath = _normalizePath(entry['path']);
      final normalizedParentPath = _normalizePath(entry['parentPath']);
      
      final fileEntry = FileEntry(
        path: normalizedPath,
        name: entry['name'],
        extension: entry['extension'],
        size: entry['size'],
        modified: DateTime.fromMillisecondsSinceEpoch(entry['modified']),
        isDirectory: entry['isDirectory'],
        parentPath: normalizedParentPath,
        parentName: entry['parentName'],
      );
      
      await _fileBox!.put(normalizedPath, fileEntry);
    }
  }
  
  /// Normalize file path - remove double slashes and extra characters
  String _normalizePath(String path) {
    return path
        .replaceAll('/', '\\')  // Convert forward slash to backslash for Windows
        .replaceAll(RegExp(r'\\+'), '\\')  // Remove multiple backslashes
        .trim();
  }

  /// Fast search with match information
  Future<List<SearchResult>> searchWithMatchInfo(String query, {int limit = 100}) async {
    if (!_isInitialized || _fileBox == null) return [];
    if (query.trim().isEmpty) return [];
    
    final queryLower = query.toLowerCase();
    final results = <SearchResult>[];
    
    for (final entry in _fileBox!.values) {
      int score = 0;
      final matchedFields = <String>[];
      final matchedValues = <String>[];
      
      // Priority 1: Metadata fields (highest priority)
      if (entry.hasMetadata && entry.metadata != null) {
        // Event name (score: 100)
        final eventName = entry.metadata!['eventName'];
        if (eventName != null && eventName.toString().toLowerCase().contains(queryLower)) {
          score += 100;
          matchedFields.add('Event');
          matchedValues.add(eventName.toString());
        }
        
        // Tags (score: 90)
        final tags = entry.metadata!['tags'];
        if (tags != null && tags is List) {
          for (final tag in tags) {
            if (tag.toString().toLowerCase().contains(queryLower)) {
              score += 90;
              matchedFields.add('Tag');
              matchedValues.add(tag.toString());
              break;
            }
          }
        }
        
        // Description (score: 80)
        final description = entry.metadata!['description'];
        if (description != null && description.toString().toLowerCase().contains(queryLower)) {
          score += 80;
          matchedFields.add('Description');
          matchedValues.add(description.toString().length > 30 
              ? '${description.toString().substring(0, 30)}...' 
              : description.toString());
        }
        
        // People (score: 70)
        final people = entry.metadata!['people'];
        if (people != null && people is List) {
          for (final person in people) {
            if (person.toString().toLowerCase().contains(queryLower)) {
              score += 70;
              matchedFields.add('Person');
              matchedValues.add(person.toString());
              break;
            }
          }
        }
        
        // Division (score: 60)
        final division = entry.metadata!['division'];
        if (division != null && division.toString().toLowerCase().contains(queryLower)) {
          score += 60;
          matchedFields.add('Division');
          matchedValues.add(division.toString());
        }
      }
      
      // Priority 2: File name (score: 50)
      if (entry.name.toLowerCase().contains(queryLower)) {
        score += 50;
        matchedFields.add('Filename');
        matchedValues.add(entry.name);
      }
      
      // Priority 3: Parent name (score: 30)
      if (entry.parentName.toLowerCase().contains(queryLower)) {
        score += 30;
        matchedFields.add('Folder');
        matchedValues.add(entry.parentName);
      }
      
      // Priority 4: Extension (score: 20)
      if (entry.extension.toLowerCase().contains(queryLower)) {
        score += 20;
        matchedFields.add('Type');
        matchedValues.add(entry.extension.toUpperCase());
      }
      
      if (matchedFields.isNotEmpty) {
        results.add(SearchResult(
          entry: entry,
          score: score,
          matchedFields: matchedFields,
          matchedValues: matchedValues,
          isFromDatabase: true,
        ));
        if (results.length >= limit) break;
      }
    }
    
    // Sort by relevance score (highest first)
    results.sort((a, b) {
      if (a.score != b.score) return b.score.compareTo(a.score);
      return a.entry.name.toLowerCase().compareTo(b.entry.name.toLowerCase());
    });
    
    return results;
  }
  
  /// Get latest files with metadata from database
  Future<List<SearchResult>> getLatestFilesWithMetadata({int limit = 20}) async {
    if (!_isInitialized || _fileBox == null) return [];
    
    final results = <SearchResult>[];
    
    // Get all files with metadata, sorted by modified date
    final filesWithMetadata = _fileBox!.values
        .where((entry) => entry.hasMetadata && !entry.isDirectory)
        .toList();
    
    // Sort by modified date (newest first)
    filesWithMetadata.sort((a, b) => b.modified.compareTo(a.modified));
    
    // Take only the limit
    final limitedFiles = filesWithMetadata.take(limit);
    
    for (final entry in limitedFiles) {
      final matchedFields = <String>[];
      final matchedValues = <String>[];
      
      // Add metadata fields as matched fields
      if (entry.metadata != null) {
        if (entry.metadata!['eventName'] != null) {
          matchedFields.add('Event');
          matchedValues.add(entry.metadata!['eventName'].toString());
        }
        if (entry.metadata!['division'] != null) {
          matchedFields.add('Division');
          matchedValues.add(entry.metadata!['division'].toString());
        }
        if (entry.metadata!['tags'] != null && entry.metadata!['tags'] is List) {
          final tags = entry.metadata!['tags'] as List;
          if (tags.isNotEmpty) {
            matchedFields.add('Tags');
            matchedValues.add(tags.join(', '));
          }
        }
      }
      
      results.add(SearchResult(
        entry: entry,
        score: 100,
        matchedFields: matchedFields,
        matchedValues: matchedValues,
        isFromDatabase: true,
      ));
    }
    
    return results;
  }

  /// Original search function (for backward compatibility)
  Future<List<FileEntry>> search(String query, {int limit = 100}) async {
    final results = await searchWithMatchInfo(query, limit: limit);
    return results.map((r) => r.entry).toList();
  }

  /// Get files by directory
  Future<List<FileEntry>> getFilesByDirectory(String directoryPath, {int limit = 1000}) async {
    if (!_isInitialized || _fileBox == null) return [];
    
    final results = <FileEntry>[];
    
    for (final entry in _fileBox!.values) {
      if (entry.parentPath == directoryPath) {
        results.add(entry);
        if (results.length >= limit) break;
      }
    }
    
    results.sort((a, b) {
      if (a.isDirectory && !b.isDirectory) return -1;
      if (!a.isDirectory && b.isDirectory) return 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    
    return results;
  }

  /// Start file watcher
  void _startFileWatcher(String rootPath) {
    try {
      _watcher = DirectoryWatcher(rootPath);
      
      _watcher!.events.listen((event) async {
        if (event.type == ChangeType.ADD) {
          await _addFile(event.path);
        } else if (event.type == ChangeType.REMOVE) {
          await _removeFile(event.path);
        } else if (event.type == ChangeType.MODIFY) {
          await _updateFile(event.path);
        }
      });
    } catch (e) {
      // Silent fail
    }
  }

  /// Add file to index
  Future<void> _addFile(String filePath) async {
    try {
      final normalizedPath = _normalizePath(filePath);
      final file = File(normalizedPath);
      if (!await file.exists()) return;
      
      final stat = await file.stat();
      final name = normalizedPath.split(Platform.pathSeparator).last;
      final parentPath = normalizedPath.substring(0, normalizedPath.lastIndexOf(Platform.pathSeparator));
      final parentName = parentPath.split(Platform.pathSeparator).last;
      final extension = name.contains('.') ? name.split('.').last : '';
      
      final entry = FileEntry(
        path: normalizedPath,
        name: name,
        extension: extension,
        size: stat.size,
        modified: stat.modified,
        isDirectory: false,
        parentPath: parentPath,
        parentName: parentName,
      );
      
      await _fileBox!.put(normalizedPath, entry);
      _totalFiles++;
    } catch (e) {
      // Silent fail
    }
  }

  /// Remove file from index
  Future<void> _removeFile(String filePath) async {
    try {
      final normalizedPath = _normalizePath(filePath);
      await _fileBox!.delete(normalizedPath);
      _totalFiles--;
    } catch (e) {
      // Silent fail
    }
  }

  /// Update file in index
  Future<void> _updateFile(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) return;
      
      final stat = await file.stat();
      final existing = _fileBox!.get(filePath);
      
      if (existing != null) {
        existing.size = stat.size;
        existing.modified = stat.modified;
        await _fileBox!.put(filePath, existing);
      }
    } catch (e) {
      // Silent fail
    }
  }

  /// Update metadata for a file
  Future<void> updateMetadata(String filePath, Map<String, dynamic> metadata) async {
    if (!_isInitialized || _fileBox == null) return;
    
    try {
      final existing = _fileBox!.get(filePath);
      
      if (existing != null) {
        existing.metadata = metadata;
        await _fileBox!.put(filePath, existing);
      }
    } catch (e) {
      // Silent fail
    }
  }
  
  /// Update or add file with metadata (for renamed files)
  Future<void> updateOrAddFileWithMetadata(String filePath, Map<String, dynamic> metadata) async {
    if (!_isInitialized || _fileBox == null) return;
    
    try {
      final normalizedPath = _normalizePath(filePath);
      final existing = _fileBox!.get(normalizedPath);
      
      if (existing != null) {
        // File exists, update metadata
        existing.metadata = metadata;
        await _fileBox!.put(normalizedPath, existing);
      } else {
        // File doesn't exist, create new entry
        final file = File(normalizedPath);
        if (await file.exists()) {
          final stat = await file.stat();
          final name = normalizedPath.split(Platform.pathSeparator).last;
          final parentPath = normalizedPath.substring(0, normalizedPath.lastIndexOf(Platform.pathSeparator));
          final parentName = parentPath.split(Platform.pathSeparator).last;
          final extension = name.contains('.') ? name.split('.').last : '';
          
          final entry = FileEntry(
            path: normalizedPath,
            name: name,
            extension: extension,
            size: stat.size,
            modified: stat.modified,
            isDirectory: false,
            parentPath: parentPath,
            parentName: parentName,
            metadata: metadata,
          );
          
          await _fileBox!.put(normalizedPath, entry);
          _totalFiles++;
        }
      }
    } catch (e) {
      // Silent fail
      print('Update or add file error: $e');
    }
  }

  /// Get metadata for a file
  Map<String, dynamic>? getMetadata(String filePath) {
    if (!_isInitialized || _fileBox == null) return null;
    
    try {
      final entry = _fileBox!.get(filePath);
      return entry?.metadata;
    } catch (e) {
      return null;
    }
  }

  /// Search in metadata
  Future<List<FileEntry>> searchInMetadata(String query, {int limit = 100}) async {
    if (!_isInitialized || _fileBox == null) return [];
    if (query.trim().isEmpty) return [];
    
    final queryLower = query.toLowerCase();
    final results = <FileEntry>[];
    
    for (final entry in _fileBox!.values) {
      if (entry.hasMetadata) {
        final metadataStr = entry.metadata.toString().toLowerCase();
        if (metadataStr.contains(queryLower)) {
          results.add(entry);
          if (results.length >= limit) break;
        }
      }
    }
    
    return results;
  }

  /// Auto-index important locations on first run
  Future<void> startAutoIndexing() async {
    if (!_isInitialized) {
      await initialize();
    }
    
    if (_isIndexing) return;
    
    // Check if already indexed
    final prefs = await SharedPreferences.getInstance();
    final hasIndexed = prefs.getBool('has_auto_indexed') ?? false;
    
    if (hasIndexed) {
      print('Auto-indexing already completed');
      return;
    }
    
    print('Starting auto-indexing...');
    
    _isIndexing = true;
    _filesProcessed = 0;
    
    _progressController.add(SearchProgress(
      status: SearchStatus.started,
      filesProcessed: 0,
      totalFiles: 0,
    ));
    
    try {
      final userProfile = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
      if (userProfile == null) return;
      
      // Priority locations to scan
      final priorityPaths = <String>[
        '$userProfile\\Desktop',
        '$userProfile\\Documents',
        '$userProfile\\Music',
        '$userProfile\\Videos',
        '$userProfile\\Pictures',
        '$userProfile\\Downloads',
      ];
      
      // Scan priority locations first
      for (final path in priorityPaths) {
        final dir = Directory(path);
        if (await dir.exists()) {
          print('Scanning: $path');
          await _scanDirectoryWithFilter(path);
        }
      }
      
      // Scan other drives (C, D, E, F, G) with filters
      final drives = ['C:', 'D:', 'E:', 'F:', 'G:'];
      for (final drive in drives) {
        final driveDir = Directory(drive);
        if (await driveDir.exists()) {
          print('Scanning drive: $drive');
          await _scanDriveWithFilter(drive);
        }
      }
      
      // Mark as indexed
      await prefs.setBool('has_auto_indexed', true);
      
      _isIndexing = false;
      
      _progressController.add(SearchProgress(
        status: SearchStatus.completed,
        filesProcessed: _filesProcessed,
        totalFiles: _filesProcessed,
      ));
      
      print('Auto-indexing completed: $_filesProcessed files indexed');
      
    } catch (e) {
      _isIndexing = false;
      print('Auto-indexing error: $e');
    }
  }

  /// Scan directory with file type filter
  Future<void> _scanDirectoryWithFilter(String path) async {
    try {
      final dir = Directory(path);
      final entities = dir.listSync(recursive: true, followLinks: false);
      
      final batch = <Map<String, dynamic>>[];
      
      for (final entity in entities) {
        try {
          if (entity is File) {
            final filePath = entity.path;
            final name = filePath.split(Platform.pathSeparator).last;
            final extension = name.contains('.') ? name.split('.').last.toLowerCase() : '';
            
            // Filter: Only important file types
            if (_isImportantFileType(extension)) {
              final stat = await entity.stat();
              final parentPath = filePath.substring(0, filePath.lastIndexOf(Platform.pathSeparator));
              final parentName = parentPath.split(Platform.pathSeparator).last;
              
              batch.add({
                'path': filePath,
                'name': name,
                'extension': extension,
                'size': stat.size,
                'modified': stat.modified.millisecondsSinceEpoch,
                'isDirectory': false,
                'parentPath': parentPath,
                'parentName': parentName,
              });
              
              if (batch.length >= 100) {
                await _insertBatch(batch);
                _filesProcessed += batch.length;
                batch.clear();
                
                _progressController.add(SearchProgress(
                  status: SearchStatus.indexing,
                  filesProcessed: _filesProcessed,
                  totalFiles: _filesProcessed,
                ));
              }
            }
          } else if (entity is Directory) {
            // Index folders too
            final folderPath = entity.path;
            final name = folderPath.split(Platform.pathSeparator).last;
            
            // Skip hidden folders and system folders
            if (!name.startsWith('.') && !name.startsWith('\$')) {
              final stat = await entity.stat();
              final parentPath = folderPath.substring(0, folderPath.lastIndexOf(Platform.pathSeparator));
              final parentName = parentPath.split(Platform.pathSeparator).last;
              
              batch.add({
                'path': folderPath,
                'name': name,
                'extension': '',
                'size': 0,
                'modified': stat.modified.millisecondsSinceEpoch,
                'isDirectory': true,
                'parentPath': parentPath,
                'parentName': parentName,
              });
              
              if (batch.length >= 100) {
                await _insertBatch(batch);
                _filesProcessed += batch.length;
                batch.clear();
                
                _progressController.add(SearchProgress(
                  status: SearchStatus.indexing,
                  filesProcessed: _filesProcessed,
                  totalFiles: _filesProcessed,
                ));
              }
            }
          }
        } catch (e) {
          continue;
        }
      }
      
      if (batch.isNotEmpty) {
        await _insertBatch(batch);
        _filesProcessed += batch.length;
      }
      
    } catch (e) {
      print('Scan directory error: $e');
    }
  }

  /// Scan drive with filters (skip system folders)
  Future<void> _scanDriveWithFilter(String drive) async {
    try {
      final driveDir = Directory(drive);
      
      // Skip these system folders
      final skipFolders = [
        'Windows',
        'Program Files',
        'Program Files (x86)',
        'ProgramData',
        '\$Recycle.Bin',
        'System Volume Information',
        'Recovery',
        'PerfLogs',
        'AppData',
        'node_modules',
        '.git',
        '.vscode',
        'temp',
        'tmp',
      ];
      
      final entities = driveDir.listSync(followLinks: false);
      
      for (final entity in entities) {
        try {
          if (entity is Directory) {
            final dirName = entity.path.split(Platform.pathSeparator).last;
            
            // Skip system folders
            if (skipFolders.any((skip) => dirName.toLowerCase() == skip.toLowerCase())) {
              continue;
            }
            
            // Scan this directory
            await _scanDirectoryWithFilter(entity.path);
          }
        } catch (e) {
          continue;
        }
      }
      
    } catch (e) {
      print('Scan drive error: $e');
    }
  }

  /// Check if file type is important
  bool _isImportantFileType(String extension) {
    final importantTypes = [
      // Documents
      'pdf', 'doc', 'docx', 'txt', 'rtf', 'odt',
      // Spreadsheets
      'xls', 'xlsx', 'csv', 'ods',
      // Presentations
      'ppt', 'pptx', 'odp',
      // Images
      'jpg', 'jpeg', 'png', 'gif', 'bmp', 'svg', 'webp', 'tiff', 'ico',
      // Videos
      'mp4', 'avi', 'mov', 'wmv', 'flv', 'webm', 'mkv', '3gp', 'mpeg', 'mpg',
      // Audio
      'mp3', 'wav', 'flac', 'aac', 'ogg', 'wma', 'm4a',
      // Archives
      'zip', 'rar', '7z', 'tar', 'gz', 'bz2',
      // Code
      'html', 'css', 'js', 'ts', 'jsx', 'tsx', 'json', 'xml', 'yaml', 'yml',
      'py', 'java', 'cpp', 'c', 'h', 'cs', 'php', 'rb', 'go', 'rs', 'swift',
      // Database
      'sql', 'db', 'sqlite', 'mdb', 'accdb',
      // Design
      'psd', 'ai', 'sketch', 'fig', 'xd',
      // Others
      'md', 'log', 'ini', 'cfg', 'conf',
    ];
    
    return importantTypes.contains(extension);
  }

  /// Clear index
  Future<void> clearIndex() async {
    if (_fileBox != null) {
      await _fileBox!.clear();
      _totalFiles = 0;
      _filesProcessed = 0;
    }
  }

  /// Dispose
  void dispose() {
    _scanIsolate?.kill();
    _receivePort?.close();
    _watcher?.events.drain();
    _progressController.close();
    _fileBox?.close();
  }
}

/// Isolate entry point
void _scanFilesInIsolate(_IsolateParams params) async {
  final sendPort = params.sendPort;
  final List<Map<String, dynamic>> batch = [];
  const batchSize = 50;
  
  try {
    final dir = Directory(params.rootPath);
    
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      try {
        final filePath = entity.path;
        final name = filePath.split(Platform.pathSeparator).last;
        
        if (name.startsWith('.')) continue;
        
        final stat = await entity.stat();
        final isDirectory = entity is Directory;
        final parentPath = filePath.substring(0, filePath.lastIndexOf(Platform.pathSeparator));
        final parentName = parentPath.split(Platform.pathSeparator).last;
        final extension = isDirectory ? '' : (name.contains('.') ? name.split('.').last : '');
        
        batch.add({
          'path': filePath,
          'name': name,
          'extension': extension,
          'size': isDirectory ? 0 : stat.size,
          'modified': stat.modified.millisecondsSinceEpoch,
          'isDirectory': isDirectory,
          'parentPath': parentPath,
          'parentName': parentName,
        });
        
        if (batch.length >= batchSize) {
          sendPort.send(List<Map<String, dynamic>>.from(batch));
          batch.clear();
          await Future.delayed(const Duration(milliseconds: 10));
        }
      } catch (e) {
        continue;
      }
    }
    
    if (batch.isNotEmpty) {
      sendPort.send(List<Map<String, dynamic>>.from(batch));
    }
    
    sendPort.send(_IsolateComplete());
    
  } catch (e) {
    sendPort.send(_IsolateError(error: e.toString()));
  }
}

/// File entry model
@HiveType(typeId: 0)
class FileEntry extends HiveObject {
  @HiveField(0)
  String path;
  
  @HiveField(1)
  String name;
  
  @HiveField(2)
  String extension;
  
  @HiveField(3)
  int size;
  
  @HiveField(4)
  DateTime modified;
  
  @HiveField(5)
  bool isDirectory;
  
  @HiveField(6)
  String parentPath;
  
  @HiveField(7)
  String parentName;
  
  @HiveField(8)
  Map<String, dynamic>? metadata;

  FileEntry({
    required this.path,
    required this.name,
    required this.extension,
    required this.size,
    required this.modified,
    required this.isDirectory,
    required this.parentPath,
    required this.parentName,
    this.metadata,
  });

  String get formattedSize {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
  
  bool get hasMetadata => metadata != null && metadata!.isNotEmpty;
  
  String? get eventName => metadata?['eventName'];
  String? get division => metadata?['division'];
  List<String>? get people => metadata?['people'] != null 
      ? List<String>.from(metadata!['people']) 
      : null;
  List<String>? get tags => metadata?['tags'] != null 
      ? List<String>.from(metadata!['tags']) 
      : null;
  String? get description => metadata?['description'];
}

/// Hive adapter for FileEntry
class FileEntryAdapter extends TypeAdapter<FileEntry> {
  @override
  final int typeId = 0;

  @override
  FileEntry read(BinaryReader reader) {
    final numFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numFields; i++) reader.readByte(): reader.read(),
    };
    
    return FileEntry(
      path: fields[0] as String,
      name: fields[1] as String,
      extension: fields[2] as String,
      size: fields[3] as int,
      modified: DateTime.fromMillisecondsSinceEpoch(fields[4] as int),
      isDirectory: fields[5] as bool,
      parentPath: fields[6] as String,
      parentName: fields[7] as String,
      metadata: fields[8] != null ? Map<String, dynamic>.from(fields[8] as Map) : null,
    );
  }

  @override
  void write(BinaryWriter writer, FileEntry obj) {
    writer
      ..writeByte(9) // number of fields
      ..writeByte(0)
      ..write(obj.path)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.extension)
      ..writeByte(3)
      ..write(obj.size)
      ..writeByte(4)
      ..write(obj.modified.millisecondsSinceEpoch)
      ..writeByte(5)
      ..write(obj.isDirectory)
      ..writeByte(6)
      ..write(obj.parentPath)
      ..writeByte(7)
      ..write(obj.parentName)
      ..writeByte(8)
      ..write(obj.metadata);
  }
}

/// Search progress
class SearchProgress {
  final SearchStatus status;
  final int filesProcessed;
  final int totalFiles;
  final String? error;

  SearchProgress({
    required this.status,
    this.filesProcessed = 0,
    this.totalFiles = 0,
    this.error,
  });

  double get progress {
    if (totalFiles == 0) return 0;
    return filesProcessed / totalFiles;
  }
}

enum SearchStatus {
  started,
  indexing,
  completed,
  error,
}

/// Isolate communication
class _IsolateParams {
  final String rootPath;
  final SendPort sendPort;

  _IsolateParams({
    required this.rootPath,
    required this.sendPort,
  });
}

class _IsolateComplete {}

class _IsolateError {
  final String error;
  _IsolateError({required this.error});
}


/// Search result with match information
class SearchResult {
  final FileEntry entry;
  final int score;
  final List<String> matchedFields;
  final List<String> matchedValues;
  final bool isFromDatabase; // true = from database, false = from manual search
  
  SearchResult({
    required this.entry,
    required this.score,
    required this.matchedFields,
    required this.matchedValues,
    this.isFromDatabase = false,
  });
}
