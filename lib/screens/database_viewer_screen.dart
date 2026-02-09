import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:io';
import 'package:url_launcher/url_launcher.dart';
import '../services/hive_search_service.dart';
import '../services/zip_service.dart';
import '../widgets/file_viewer_overlay.dart';
import '../models/file_item.dart';
import '../utils/toast_utils.dart';

class DatabaseViewerScreen extends StatefulWidget {
  const DatabaseViewerScreen({super.key});

  @override
  State<DatabaseViewerScreen> createState() => _DatabaseViewerScreenState();
}

class _DatabaseViewerScreenState extends State<DatabaseViewerScreen> {
  final TextEditingController _searchController = TextEditingController();
  final HiveSearchService _searchService = HiveSearchService();
  
  List<SearchResult> _results = [];
  bool _isSearching = false;
  bool _isScanning = false;
  String _scanningStatus = '';
  int _scannedFiles = 0;
  Timer? _debounceTimer;
  SearchResult? _selectedResult;
  
  static const _debounceDuration = Duration(milliseconds: 300);
  
  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _loadAllFiles();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _debounceTimer?.cancel();
    
    if (!_isSearching) {
      setState(() => _isSearching = true);
    }
    
    _debounceTimer = Timer(_debounceDuration, _performSearch);
  }

  void _performSearch() async {
    final query = _searchController.text.trim();
    
    if (query.isEmpty) {
      _loadAllFiles();
      return;
    }
    
    final results = await _searchService.searchWithMatchInfo(query, limit: 500);
    
    setState(() {
      _results = results;
      _isSearching = false;
      _selectedResult = null;
    });
  }

  void _loadAllFiles() async {
    setState(() => _isSearching = true);
    
    // Load all files from database
    final allFiles = _searchService.fileBox?.values.toList() ?? [];
    
    setState(() {
      _results = allFiles.map((entry) => SearchResult(
        entry: entry,
        score: 0,
        matchedFields: [],
        matchedValues: [],
      )).toList();
      _isSearching = false;
      _selectedResult = null;
    });
  }

  void _selectResult(SearchResult result) {
    setState(() {
      _selectedResult = result;
    });
  }

  void _closeDetails() {
    setState(() {
      _selectedResult = null;
    });
  }

  void _openFileDirectly() async {
    if (_selectedResult == null) return;
    
    final entry = _selectedResult!.entry;
    
    if (entry.isDirectory) {
      // Open folder in File Explorer
      try {
        if (Platform.isWindows) {
          final normalizedPath = entry.path
              .replaceAll('/', '\\')
              .replaceAll(RegExp(r'\\+'), '\\')
              .trim();
          
          print('Opening folder with Windows: $normalizedPath');
          
          // Use PowerShell Invoke-Item with properly quoted path
          final psCommand = 'Invoke-Item -LiteralPath "$normalizedPath"';
          print('PowerShell command: $psCommand');
          
          final result = await Process.run(
            'powershell',
            ['-NoProfile', '-Command', psCommand],
            runInShell: false,
          );
          
          print('Exit code: ${result.exitCode}');
          if (result.stderr.toString().isNotEmpty) {
            print('Stderr: ${result.stderr}');
          }
          
          if (result.exitCode == 0) {
            if (mounted) {
              ToastUtils.showSuccess(
                context,
                message: 'Opening folder in File Explorer...',
              );
            }
          } else {
            throw Exception('Failed to open folder: ${result.stderr}');
          }
        }
      } catch (e) {
        print('Error opening folder: $e');
        if (mounted) {
          ToastUtils.showError(
            context,
            message: 'Failed to open folder: ${e.toString()}',
          );
        }
      }
    } else {
      // Open file with default application
      try {
        String filePath = entry.path;
        
        print('Checking file...');
        print('Original: $filePath');
        
        // Check if file exists
        File file = File(filePath);
        
        if (!await file.exists()) {
          print('✗ File not found');
          
          if (mounted) {
            showDialog(
              context: context,
              builder: (context) => AlertDialog(
                backgroundColor: const Color(0xFF2C2C2E),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                title: const Row(
                  children: [
                    Icon(Icons.error_outline, color: Colors.red, size: 28),
                    SizedBox(width: 12),
                    Text(
                      'File Not Found',
                      style: TextStyle(color: Colors.white),
                    ),
                  ],
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'This file may have been moved or deleted.',
                      style: TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1E1E),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.folder_off,
                            color: Color(0xFF8E8E93),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              entry.path,
                              style: const TextStyle(
                                color: Color(0xFF8E8E93),
                                fontSize: 12,
                              ),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      'OK',
                      style: TextStyle(color: Color(0xFF0A84FF)),
                    ),
                  ),
                ],
              ),
            );
          }
          return;
        }
        
        print('✓ File exists');
        
        // File exists, open it with Windows default app using PowerShell
        if (Platform.isWindows) {
          print('Opening file with PowerShell...');
          
          // Use PowerShell Invoke-Item with properly quoted path
          final psCommand = 'Invoke-Item -LiteralPath "$filePath"';
          print('PowerShell command: $psCommand');
          
          final result = await Process.run(
            'powershell',
            ['-NoProfile', '-Command', psCommand],
            runInShell: false,
          );
          
          print('Exit code: ${result.exitCode}');
          if (result.stderr.toString().isNotEmpty) {
            print('Stderr: ${result.stderr}');
          }
          
          if (result.exitCode == 0) {
            if (mounted) {
              ToastUtils.showSuccess(
                context,
                message: 'Opening file...',
              );
            }
          } else {
            throw Exception('Failed to open file: ${result.stderr}');
          }
        }
      } catch (e) {
        print('Error opening file: $e');
        print('File path: ${entry.path}');
        if (mounted) {
          ToastUtils.showError(
            context,
            message: 'Failed to open file: ${e.toString()}',
          );
        }
      }
    }
  }

  void _zipFolder(FileEntry entry) async {
    if (!entry.isDirectory) return;

    // Show progress dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _ZipProgressDialog(),
    );

    try {
      final folderPath = entry.path;
      final outputPath = '$folderPath.zip';

      print('Starting zip operation for: $folderPath');

      // Perform zip operation
      final result = await ZipService.zipFolder(
        sourcePath: folderPath,
        outputPath: outputPath,
        onProgress: (progress) {
          // Update progress if needed
          print('Zip progress: ${(progress * 100).toStringAsFixed(1)}%');
        },
      );

      // Close progress dialog
      if (mounted) {
        Navigator.pop(context);
      }

      if (result != null) {
        // Show success message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Folder zipped successfully!\n$result'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 3),
              action: SnackBarAction(
                label: 'Open',
                textColor: Colors.white,
                onPressed: () async {
                  // Open folder containing the zip file
                  final dir = Directory(entry.parentPath);
                  if (await dir.exists() && Platform.isWindows) {
                    // Normalize path for Windows
                    final normalizedPath = entry.parentPath
                        .replaceAll('/', '\\')
                        .replaceAll(RegExp(r'\\+'), '\\')
                        .trim();
                    await Process.run(
                      'explorer',
                      [normalizedPath],
                      runInShell: true,
                    );
                  }
                },
              ),
            ),
          );
        }
      }
    } catch (e) {
      print('Error zipping folder: $e');
      
      // Close progress dialog
      if (mounted) {
        Navigator.pop(context);
      }

      // Show error message
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF2C2C2E),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            title: const Row(
              children: [
                Icon(Icons.error_outline, color: Colors.red),
                SizedBox(width: 12),
                Text(
                  'Zip Failed',
                  style: TextStyle(color: Colors.white),
                ),
              ],
            ),
            content: Text(
              'Failed to zip folder:\n${e.toString()}',
              style: const TextStyle(color: Color(0xFF8E8E93)),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'OK',
                  style: TextStyle(color: Color(0xFF0A84FF)),
                ),
              ),
            ],
          ),
        );
      }
    }
  }

  void _unzipFile(FileEntry entry) async {
    if (entry.isDirectory || entry.extension.toLowerCase() != 'zip') return;

    // Show progress dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const _UnzipProgressDialog(),
    );

    try {
      final zipPath = entry.path;
      
      // Generate output directory name (remove .zip extension)
      final outputDir = zipPath.substring(0, zipPath.length - 4);

      print('Starting unzip operation for: $zipPath');

      // Perform unzip operation
      final result = await ZipService.unzipFile(
        zipPath: zipPath,
        outputDir: outputDir,
        onProgress: (progress) {
          print('Unzip progress: ${(progress * 100).toStringAsFixed(1)}%');
        },
      );

      // Close progress dialog
      if (mounted) {
        Navigator.pop(context);
      }

      if (result != null) {
        // Show success message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('ZIP extracted successfully!\n$result'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 3),
              action: SnackBarAction(
                label: 'Open',
                textColor: Colors.white,
                onPressed: () async {
                  // Open extracted folder
                  if (Platform.isWindows) {
                    await Process.run(
                      'explorer',
                      [result],
                      runInShell: true,
                    );
                  }
                },
              ),
            ),
          );
        }
      }
    } catch (e) {
      print('Error unzipping file: $e');
      
      // Close progress dialog
      if (mounted) {
        Navigator.pop(context);
      }

      // Show error message
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF2C2C2E),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            title: const Row(
              children: [
                Icon(Icons.error_outline, color: Colors.red),
                SizedBox(width: 12),
                Text(
                  'Extraction Failed',
                  style: TextStyle(color: Colors.white),
                ),
              ],
            ),
            content: Text(
              'Failed to extract ZIP file:\n${e.toString()}',
              style: const TextStyle(color: Color(0xFF8E8E93)),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'OK',
                  style: TextStyle(color: Color(0xFF0A84FF)),
                ),
              ),
            ],
          ),
        );
      }
    }
  }

  void _showScanDialog() async {
    await showDialog(
      context: context,
      builder: (context) => _ScanDialog(
        onScan: _startScan,
      ),
    );
  }
  
  void _cleanDatabase() async {
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        title: const Row(
          children: [
            Icon(Icons.cleaning_services, color: Color(0xFFFF9500)),
            SizedBox(width: 12),
            Text(
              'Clean Database',
              style: TextStyle(color: Colors.white),
            ),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This will:',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 12),
            Text(
              '• Fix double slashes in paths (// → /)',
              style: TextStyle(color: Color(0xFF8E8E93), fontSize: 13),
            ),
            SizedBox(height: 6),
            Text(
              '• Fix double extensions (.mp44 → .mp4)',
              style: TextStyle(color: Color(0xFF8E8E93), fontSize: 13),
            ),
            SizedBox(height: 6),
            Text(
              '• Remove entries for deleted files',
              style: TextStyle(color: Color(0xFF8E8E93), fontSize: 13),
            ),
            SizedBox(height: 6),
            Text(
              '• Normalize all file paths',
              style: TextStyle(color: Color(0xFF8E8E93), fontSize: 13),
            ),
            SizedBox(height: 16),
            Text(
              'This process may take a few minutes.',
              style: TextStyle(color: Color(0xFFFF9500), fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Color(0xFF8E8E93)),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF9500),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
              ),
            ),
            child: const Text('Clean Now'),
          ),
        ],
      ),
    );
    
    if (confirmed != true) return;
    
    // Start cleaning
    setState(() {
      _isScanning = true;
      _scanningStatus = 'Cleaning database...';
    });
    
    try {
      int totalFiles = _searchService.fileBox?.length ?? 0;
      int fixedCount = 0;
      int deletedCount = 0;
      
      final entriesToFix = <String, FileEntry>{};
      final keysToDelete = <String>[];
      
      // Find and fix invalid entries
      for (final entry in _searchService.fileBox?.values ?? []) {
        if (!_isScanning) break;
        
        setState(() {
          _scanningStatus = 'Checking: ${entry.name}';
        });
        
        String originalPath = entry.path;
        String fixedPath = originalPath;
        bool needsFix = false;
        
        // Fix 1: Double slashes (// -> /)
        if (fixedPath.contains('//')) {
          fixedPath = fixedPath.replaceAll('//', '/');
          needsFix = true;
        }
        
        // Fix 2: Double backslashes (\\ -> \)
        if (fixedPath.contains('\\\\')) {
          fixedPath = fixedPath.replaceAll('\\\\', '\\');
          needsFix = true;
        }
        
        // Fix 3: Double extensions (.mp44 -> .mp4, .txt4 -> .txt, etc)
        if (fixedPath.contains(RegExp(r'\.\w{3}4$'))) {
          fixedPath = fixedPath.replaceAll(RegExp(r'(\.\w{3})4$'), r'\$1');
          needsFix = true;
        }
        
        // Fix 4: Any extension with trailing number
        if (fixedPath.contains(RegExp(r'\.\w+\d+$'))) {
          fixedPath = fixedPath.replaceAll(RegExp(r'(\.\w+)\d+$'), r'\$1');
          needsFix = true;
        }
        
        if (needsFix) {
          print('Path needs fix:');
          print('  Original: $originalPath');
          print('  Fixed: $fixedPath');
          
          final file = File(fixedPath);
          if (await file.exists()) {
            // Create corrected entry
            final fixedEntry = FileEntry(
              path: fixedPath,
              name: fixedPath.split(Platform.pathSeparator).last,
              extension: entry.extension,
              size: entry.size,
              modified: entry.modified,
              isDirectory: entry.isDirectory,
              parentPath: entry.parentPath,
              parentName: entry.parentName,
              metadata: entry.metadata,
            );
            
            entriesToFix[fixedPath] = fixedEntry;
            keysToDelete.add(originalPath);
            fixedCount++;
            print('  ✓ Fixed and will update database');
          } else {
            keysToDelete.add(originalPath);
            deletedCount++;
            print('  ✗ File not found, will delete from database');
          }
        }
        // Check if file still exists (for paths that don't need fixing)
        else if (!entry.isDirectory) {
          final file = File(entry.path);
          if (!await file.exists()) {
            keysToDelete.add(entry.path);
            deletedCount++;
          }
        } else {
          final dir = Directory(entry.path);
          if (!await dir.exists()) {
            keysToDelete.add(entry.path);
            deletedCount++;
          }
        }
      }
      
      // Apply fixes
      setState(() {
        _scanningStatus = 'Applying fixes...';
      });
      
      for (final key in keysToDelete) {
        await _searchService.fileBox?.delete(key);
      }
      
      for (final entry in entriesToFix.entries) {
        await _searchService.fileBox?.put(entry.key, entry.value);
      }
      
      setState(() {
        _isScanning = false;
        _scanningStatus = '';
      });
      
      // Reload results
      _loadAllFiles();
      
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF2C2C2E),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            title: const Row(
              children: [
                Icon(Icons.check_circle, color: Color(0xFF34C759)),
                SizedBox(width: 12),
                Text(
                  'Cleanup Complete',
                  style: TextStyle(color: Colors.white),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total files: $totalFiles',
                  style: const TextStyle(color: Colors.white),
                ),
                const SizedBox(height: 8),
                Text(
                  'Fixed paths: $fixedCount',
                  style: const TextStyle(color: Color(0xFF34C759)),
                ),
                const SizedBox(height: 4),
                Text(
                  'Deleted invalid: $deletedCount',
                  style: const TextStyle(color: Color(0xFFFF9500)),
                ),
                const SizedBox(height: 8),
                Text(
                  'Final count: ${_searchService.fileBox?.length ?? 0}',
                  style: const TextStyle(
                    color: Color(0xFF0A84FF),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0A84FF),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isScanning = false;
        _scanningStatus = '';
      });
      
      if (mounted) {
        ToastUtils.showError(context, message: 'Cleanup error: $e');
      }
    }
  }

  void _startScan(List<String> selectedPaths) async {
    setState(() {
      _isScanning = true;
      _scannedFiles = 0;
      _scanningStatus = 'Initializing scan...';
    });

    try {
      await _searchService.initialize();
      
      for (final path in selectedPaths) {
        if (!_isScanning) break; // Allow cancellation
        
        setState(() {
          _scanningStatus = 'Scanning $path...';
        });
        
        await _scanPath(path);
      }
      
      setState(() {
        _isScanning = false;
        _scanningStatus = '';
      });
      
      // Reload results
      _loadAllFiles();
      
      if (mounted) {
        ToastUtils.showSuccess(context, message: 'Scan completed! $_scannedFiles files indexed.');
      }
    } catch (e) {
      setState(() {
        _isScanning = false;
        _scanningStatus = '';
      });
      
      if (mounted) {
        ToastUtils.showError(context, message: 'Scan error: $e');
      }
    }
  }

  Future<void> _scanPath(String path) async {
    try {
      final dir = Directory(path);
      if (!await dir.exists()) return;
      
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (!_isScanning) break;
        
        try {
          if (entity is File) {
            final filePath = entity.path;
            final name = filePath.split(Platform.pathSeparator).last;
            
            // Skip hidden files
            if (name.startsWith('.')) continue;
            
            final extension = name.contains('.') ? name.split('.').last.toLowerCase() : '';
            
            // Debug: Print file info
            if (extension == 'mp4') {
              print('Scanning MP4: $name');
              print('  Path: $filePath');
              print('  Extension: $extension');
            }
            
            // Only index important file types
            if (_isImportantFileType(extension)) {
              // Check if already in database
              final existing = _searchService.fileBox?.get(filePath);
              if (existing == null) {
                final stat = await entity.stat();
                final parentPath = filePath.substring(0, filePath.lastIndexOf(Platform.pathSeparator));
                final parentName = parentPath.split(Platform.pathSeparator).last;
                
                final fileEntry = FileEntry(
                  path: filePath,
                  name: name,
                  extension: extension,
                  size: stat.size,
                  modified: stat.modified,
                  isDirectory: false,
                  parentPath: parentPath,
                  parentName: parentName,
                );
                
                await _searchService.fileBox?.put(filePath, fileEntry);
                
                setState(() {
                  _scannedFiles++;
                  _scanningStatus = 'Scanning: $name ($_scannedFiles files)';
                });
              }
            }
          } else if (entity is Directory) {
            final folderPath = entity.path;
            final name = folderPath.split(Platform.pathSeparator).last;
            
            // Skip system folders
            if (_isSystemFolder(name)) continue;
            
            // Check if already in database
            final existing = _searchService.fileBox?.get(folderPath);
            if (existing == null) {
              final stat = await entity.stat();
              final parentPath = folderPath.substring(0, folderPath.lastIndexOf(Platform.pathSeparator));
              final parentName = parentPath.split(Platform.pathSeparator).last;
              
              final folderEntry = FileEntry(
                path: folderPath,
                name: name,
                extension: '',
                size: 0,
                modified: stat.modified,
                isDirectory: true,
                parentPath: parentPath,
                parentName: parentName,
              );
              
              await _searchService.fileBox?.put(folderPath, folderEntry);
            }
          }
        } catch (e) {
          // Skip files that can't be accessed
          continue;
        }
      }
    } catch (e) {
      print('Scan path error: $e');
    }
  }

  bool _isImportantFileType(String extension) {
    final importantTypes = [
      'pdf', 'doc', 'docx', 'txt', 'rtf', 'odt',
      'xls', 'xlsx', 'csv', 'ods',
      'ppt', 'pptx', 'odp',
      'jpg', 'jpeg', 'png', 'gif', 'bmp', 'svg', 'webp', 'tiff', 'ico',
      'mp4', 'avi', 'mov', 'wmv', 'flv', 'webm', 'mkv', '3gp', 'mpeg', 'mpg',
      'mp3', 'wav', 'flac', 'aac', 'ogg', 'wma', 'm4a',
      'zip', 'rar', '7z', 'tar', 'gz', 'bz2',
      'html', 'css', 'js', 'ts', 'jsx', 'tsx', 'json', 'xml', 'yaml', 'yml',
      'py', 'java', 'cpp', 'c', 'h', 'cs', 'php', 'rb', 'go', 'rs', 'swift',
      'sql', 'db', 'sqlite', 'mdb', 'accdb',
      'psd', 'ai', 'sketch', 'fig', 'xd',
      'md', 'log', 'ini', 'cfg', 'conf',
    ];
    
    return importantTypes.contains(extension);
  }

  bool _isSystemFolder(String name) {
    final systemFolders = [
      'Windows', 'Program Files', 'Program Files (x86)', 'ProgramData',
      '\$Recycle.Bin', 'System Volume Information', 'Recovery', 'PerfLogs',
      'AppData', 'node_modules', '.git', '.vscode', 'temp', 'tmp',
    ];
    
    return systemFolders.any((folder) => name.toLowerCase() == folder.toLowerCase()) ||
           name.startsWith('.') || name.startsWith('\$');
  }

  void _stopScan() {
    setState(() {
      _isScanning = false;
      _scanningStatus = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1E1E1E),
      body: Stack(
        children: [
          Column(
            children: [
              _buildHeader(),
              _buildSearchBar(),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      flex: _selectedResult == null ? 1 : 2,
                      child: _buildResultsList(),
                    ),
                    if (_selectedResult != null)
                      Container(
                        width: 1,
                        color: const Color(0xFF38383A),
                      ),
                    if (_selectedResult != null)
                      Expanded(
                        flex: 1,
                        child: _buildDetailsPanel(),
                      ),
                  ],
                ),
              ),
            ],
          ),
          
          // Scanning overlay
          if (_isScanning)
            Container(
              color: Colors.black.withOpacity(0.7),
              child: Center(
                child: Container(
                  width: 400,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2C2C2E),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF0A84FF)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(
                        color: Color(0xFF0A84FF),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Scanning Files...',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _scanningStatus,
                        style: const TextStyle(
                          color: Color(0xFF8E8E93),
                          fontSize: 13,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$_scannedFiles files indexed',
                        style: const TextStyle(
                          color: Color(0xFF0A84FF),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: _stopScan,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(5),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),
                        ),
                        child: const Text('Stop Scan'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: Color(0xFF2C2C2E),
        border: Border(
          bottom: BorderSide(color: Color(0xFF38383A), width: 1),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          const SizedBox(width: 8),
          const Icon(
            Icons.folder_open,
            color: Color(0xFF0A84FF),
            size: 24,
          ),
          const SizedBox(width: 12),
          const Text(
            'Smart Search',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          // Clean Data button - HIDDEN
          // ElevatedButton.icon(
          //   onPressed: _isScanning ? null : _cleanDatabase,
          //   icon: const Icon(Icons.cleaning_services, size: 18),
          //   label: const Text('Clean Data'),
          //   style: ElevatedButton.styleFrom(
          //     backgroundColor: const Color(0xFFFF9500),
          //     foregroundColor: Colors.white,
          //     disabledBackgroundColor: const Color(0xFF38383A),
          //     shape: RoundedRectangleBorder(
          //       borderRadius: BorderRadius.circular(5),
          //     ),
          //     padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          //   ),
          // ),
          // const SizedBox(width: 12),
          ElevatedButton.icon(
            onPressed: _isScanning ? null : _showScanDialog,
            icon: const Icon(Icons.scanner, size: 18),
            label: const Text('Scan Folders'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0A84FF),
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFF38383A),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
          ),
          const SizedBox(width: 16),
          Text(
            '${_results.length} files',
            style: const TextStyle(
              color: Color(0xFF8E8E93),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: Color(0xFF2C2C2E),
        border: Border(
          bottom: BorderSide(color: Color(0xFF38383A), width: 1),
        ),
      ),
      child: TextField(
        controller: _searchController,
        style: const TextStyle(color: Colors.white, fontSize: 14),
        decoration: InputDecoration(
          hintText: 'Search by name, tags, people, event, description...',
          hintStyle: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 14),
          filled: true,
          fillColor: const Color(0xFF1E1E1E),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(5),
            borderSide: const BorderSide(color: Color(0xFF38383A)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(5),
            borderSide: const BorderSide(color: Color(0xFF38383A)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(5),
            borderSide: const BorderSide(color: Color(0xFF0A84FF), width: 2),
          ),
          prefixIcon: const Icon(Icons.search, color: Color(0xFF8E8E93), size: 20),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  onPressed: () {
                    _searchController.clear();
                    _loadAllFiles();
                  },
                  icon: const Icon(Icons.clear, size: 18),
                  color: const Color(0xFF8E8E93),
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
    );
  }

  Widget _buildResultsList() {
    if (_isSearching) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF0A84FF)),
      );
    }
    
    if (_results.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _searchController.text.isEmpty ? Icons.folder_open : Icons.search_off,
              size: 64,
              color: Colors.white.withOpacity(0.2),
            ),
            const SizedBox(height: 16),
            Text(
              _searchController.text.isEmpty 
                  ? 'No files indexed yet' 
                  : 'No results found',
              style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 16),
            ),
          ],
        ),
      );
    }
    
    return ListView.builder(
      itemCount: _results.length,
      itemBuilder: (context, index) => _buildResultItem(_results[index]),
    );
  }

  Widget _buildResultItem(SearchResult result) {
    final entry = result.entry;
    final isSelected = _selectedResult?.entry.path == entry.path;
    
    return InkWell(
      onTap: () => _selectResult(result),
      onDoubleTap: () async {
        // Double click to open file location in File Explorer
        final entry = result.entry;
        
        try {
          // Get the actual file path
          String filePath = entry.path;
          
          // Check if file/folder exists
          final file = File(filePath);
          final dir = Directory(filePath);
          
          if (!await file.exists() && !await dir.exists()) {
            ToastUtils.showError(
              context,
              message: 'File not found: ${entry.name}',
            );
            return;
          }
          
          if (entry.isDirectory) {
            // For folders, open the folder itself
            final psCommand = 'explorer.exe "$filePath"';
            
            await Process.run(
              'cmd',
              ['/c', psCommand],
              runInShell: false,
            );
            
            ToastUtils.showSuccess(
              context,
              message: 'Opening folder...',
            );
          } else {
            // For files, open File Explorer and select the file
            final psCommand = 'explorer.exe /select,"$filePath"';
            
            await Process.run(
              'cmd',
              ['/c', psCommand],
              runInShell: false,
            );
            
            ToastUtils.showSuccess(
              context,
              message: 'Opening file location...',
            );
          }
        } catch (e) {
          print('Exception: $e');
          ToastUtils.showError(
            context,
            message: 'Error: ${e.toString()}',
          );
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF0A84FF).withOpacity(0.1) : null,
          border: const Border(
            bottom: BorderSide(color: Color(0xFF38383A), width: 0.5),
          ),
        ),
        child: Row(
          children: [
            Icon(
              entry.isDirectory ? Icons.folder : _getFileIcon(entry.extension),
              color: entry.isDirectory 
                  ? const Color(0xFF0A84FF) 
                  : _getFileColor(entry.extension),
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (result.matchedFields.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: List.generate(
                        result.matchedFields.length,
                        (index) => _buildMatchBadge(
                          result.matchedFields[index],
                          result.matchedValues[index],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    entry.parentPath,
                    style: const TextStyle(
                      color: Color(0xFF8E8E93),
                      fontSize: 11,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              entry.formattedSize,
              style: const TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMatchBadge(String field, String value) {
    IconData icon;
    Color color;
    
    switch (field) {
      case 'Person':
        icon = Icons.person;
        color = const Color(0xFFFF9500);
        break;
      case 'Tag':
        icon = Icons.local_offer;
        color = const Color(0xFF34C759);
        break;
      case 'Event':
        icon = Icons.event;
        color = const Color(0xFF0A84FF);
        break;
      case 'Description':
        icon = Icons.description;
        color = const Color(0xFF5856D6);
        break;
      case 'Division':
        icon = Icons.business;
        color = const Color(0xFFFF2D55);
        break;
      case 'Filename':
        icon = Icons.insert_drive_file;
        color = const Color(0xFF8E8E93);
        break;
      case 'Folder':
        icon = Icons.folder;
        color = const Color(0xFF8E8E93);
        break;
      case 'Type':
        icon = Icons.category;
        color = const Color(0xFF8E8E93);
        break;
      default:
        icon = Icons.label;
        color = const Color(0xFF8E8E93);
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsPanel() {
    if (_selectedResult == null) return const SizedBox.shrink();
    
    final entry = _selectedResult!.entry;
    final metadata = entry.metadata;
    
    return Container(
      color: const Color(0xFF2C2C2E),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Color(0xFF38383A), width: 1),
              ),
            ),
            child: Row(
              children: [
                const Text(
                  'Details',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: _closeDetails,
                  icon: const Icon(Icons.close, size: 20),
                  color: const Color(0xFF8E8E93),
                ),
              ],
            ),
          ),
          
          // Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Icon and Name
                  Row(
                    children: [
                      Icon(
                        entry.isDirectory 
                            ? Icons.folder 
                            : _getFileIcon(entry.extension),
                        color: entry.isDirectory 
                            ? const Color(0xFF0A84FF) 
                            : _getFileColor(entry.extension),
                        size: 48,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              entry.isDirectory ? 'Folder' : entry.extension.toUpperCase(),
                              style: const TextStyle(
                                color: Color(0xFF8E8E93),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Basic Info
                  _buildInfoSection('Basic Information', [
                    _buildInfoRow('Size', entry.formattedSize),
                    _buildInfoRow('Modified', _formatDate(entry.modified)),
                    _buildInfoRow('Location', entry.parentPath),
                  ]),
                  
                  // Metadata
                  if (metadata != null && metadata.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _buildInfoSection('Metadata', [
                      if (metadata['eventName'] != null)
                        _buildInfoRow('Event', metadata['eventName'].toString()),
                      if (metadata['division'] != null)
                        _buildInfoRow('Division', metadata['division'].toString()),
                      if (metadata['date'] != null)
                        _buildInfoRow('Event Date', _formatDate(DateTime.parse(metadata['date']))),
                      if (metadata['people'] != null && (metadata['people'] as List).isNotEmpty)
                        _buildInfoRow('People', (metadata['people'] as List).join(', ')),
                      if (metadata['tags'] != null && (metadata['tags'] as List).isNotEmpty)
                        _buildInfoRow('Tags', (metadata['tags'] as List).join(', ')),
                      if (metadata['description'] != null && metadata['description'].toString().isNotEmpty)
                        _buildInfoRow('Description', metadata['description'].toString(), multiline: true),
                    ]),
                  ],
                ],
              ),
            ),
          ),
          
          // Action Buttons
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: Color(0xFF38383A), width: 1),
              ),
            ),
            child: Column(
              children: [
                // First row: Close and Open
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _closeDetails,
                        icon: const Icon(Icons.close, size: 18),
                        label: const Text('Close'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF38383A),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(5),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _openFileDirectly,
                        icon: Icon(
                          entry.isDirectory ? Icons.folder_open : Icons.open_in_new,
                          size: 18,
                        ),
                        label: Text(entry.isDirectory ? 'Open Folder' : 'Open File'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0A84FF),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(5),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
                // Second row: Share & Copy button
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      try {
                        print('=== DEBUG COPY FILE ===');
                        print('File path: ${entry.path}');
                        print('Is directory: ${entry.isDirectory}');
                        
                        // Copy file to Windows clipboard using PowerShell
                        // Use Get-Item to get the file object, then set to clipboard
                        final escapedPath = entry.path.replaceAll('\\', '\\\\').replaceAll('"', '`"');
                        print('Escaped path: $escapedPath');
                        
                        final psCommand = 'Get-Item -LiteralPath "$escapedPath" | Set-Clipboard';
                        print('PowerShell command: $psCommand');
                        
                        final result = await Process.run(
                          'powershell',
                          ['-NoProfile', '-Command', psCommand],
                          runInShell: false,
                        );
                        
                        print('Exit code: ${result.exitCode}');
                        print('Stdout: ${result.stdout}');
                        print('Stderr: ${result.stderr}');
                        
                        if (result.exitCode == 0) {
                          ToastUtils.showSuccess(
                            context,
                            message: entry.isDirectory 
                                ? 'Folder copied! You can paste it anywhere'
                                : 'File copied! You can paste it anywhere',
                          );
                        } else {
                          print('ERROR: Command failed with exit code ${result.exitCode}');
                          ToastUtils.showError(
                            context,
                            message: 'Failed to copy: ${result.stderr}',
                          );
                        }
                      } catch (e) {
                        print('EXCEPTION: $e');
                        ToastUtils.showError(
                          context,
                          message: 'Error: ${e.toString()}',
                        );
                      }
                    },
                    icon: const Icon(Icons.share, size: 18),
                    label: const Text('Copy And Share'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0A84FF),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFF8E8E93),
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 12),
        ...children,
      ],
    );
  }

  Widget _buildInfoRow(String label, String value, {bool multiline = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF8E8E93),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
            ),
            maxLines: multiline ? null : 1,
            overflow: multiline ? null : TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  IconData _getFileIcon(String ext) {
    final e = ext.toLowerCase();
    if (['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'].contains(e)) return Icons.image;
    if (['mp4', 'avi', 'mov', 'wmv', 'mkv'].contains(e)) return Icons.video_file;
    if (['doc', 'docx', 'txt', 'rtf'].contains(e)) return Icons.description;
    if (e == 'pdf') return Icons.picture_as_pdf;
    if (['xls', 'xlsx', 'csv'].contains(e)) return Icons.table_chart;
    if (['mp3', 'wav', 'flac'].contains(e)) return Icons.audio_file;
    if (['zip', 'rar', '7z'].contains(e)) return Icons.folder_zip;
    return Icons.insert_drive_file;
  }

  Color _getFileColor(String ext) {
    final e = ext.toLowerCase();
    if (['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'].contains(e)) return Colors.green;
    if (['mp4', 'avi', 'mov', 'wmv', 'mkv'].contains(e)) return Colors.purple;
    if (['doc', 'docx', 'txt', 'rtf'].contains(e)) return Colors.blue;
    if (e == 'pdf') return Colors.red;
    if (['xls', 'xlsx', 'csv'].contains(e)) return Colors.teal;
    if (['mp3', 'wav', 'flac'].contains(e)) return Colors.orange;
    if (['zip', 'rar', '7z'].contains(e)) return Colors.amber;
    return const Color(0xFF8E8E93);
  }
}


// Scan Dialog Widget
class _ScanDialog extends StatefulWidget {
  final Function(List<String>) onScan;
  
  const _ScanDialog({required this.onScan});

  @override
  State<_ScanDialog> createState() => _ScanDialogState();
}

class _ScanDialogState extends State<_ScanDialog> {
  final Map<String, bool> _selectedDrives = {};
  final Map<String, bool> _selectedFolders = {};
  bool _isLoadingDrives = true;
  
  @override
  void initState() {
    super.initState();
    _loadAvailableDrives();
    _loadUserFolders();
  }
  
  void _loadAvailableDrives() async {
    setState(() => _isLoadingDrives = true);
    
    final drives = ['C:', 'D:', 'E:', 'F:', 'G:', 'H:'];
    
    for (final drive in drives) {
      final dir = Directory(drive);
      if (await dir.exists()) {
        _selectedDrives[drive] = false;
      }
    }
    
    setState(() => _isLoadingDrives = false);
  }
  
  void _loadUserFolders() {
    final userProfile = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
    if (userProfile != null) {
      _selectedFolders['$userProfile\\Desktop'] = false;
      _selectedFolders['$userProfile\\Documents'] = false;
      _selectedFolders['$userProfile\\Downloads'] = false;
      _selectedFolders['$userProfile\\Pictures'] = false;
      _selectedFolders['$userProfile\\Videos'] = false;
      _selectedFolders['$userProfile\\Music'] = false;
    }
  }
  
  void _browseFolderDialog() async {
    final controller = TextEditingController();
    
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(5),
        ),
        title: const Text(
          'Add Custom Folder',
          style: TextStyle(color: Colors.white),
        ),
        content: TextField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'Enter folder path (e.g., C:\\MyFolder)',
            hintStyle: TextStyle(color: Color(0xFF8E8E93)),
            border: OutlineInputBorder(),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Color(0xFF38383A)),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Color(0xFF0A84FF)),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Color(0xFF8E8E93)),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              final path = controller.text.trim();
              if (path.isNotEmpty) {
                setState(() {
                  _selectedFolders[path] = true;
                });
                Navigator.pop(context);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0A84FF),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
              ),
            ),
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }
  
  void _startScan() {
    final selectedPaths = <String>[];
    
    // Add selected drives
    _selectedDrives.forEach((drive, selected) {
      if (selected) selectedPaths.add(drive);
    });
    
    // Add selected folders
    _selectedFolders.forEach((folder, selected) {
      if (selected) selectedPaths.add(folder);
    });
    
    if (selectedPaths.isEmpty) {
      ToastUtils.showWarning(context, message: 'Please select at least one location to scan');
      return;
    }
    
    Navigator.pop(context);
    widget.onScan(selectedPaths);
  }
  
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF2C2C2E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
      title: const Row(
        children: [
          Icon(Icons.scanner, color: Color(0xFF0A84FF)),
          SizedBox(width: 12),
          Text(
            'Select Locations to Scan',
            style: TextStyle(color: Colors.white, fontSize: 18),
          ),
        ],
      ),
      content: SizedBox(
        width: 500,
        child: _isLoadingDrives
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF0A84FF)),
              )
            : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Drives Section
                    const Text(
                      'Available Drives',
                      style: TextStyle(
                        color: Color(0xFF8E8E93),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ..._selectedDrives.keys.map((drive) => CheckboxListTile(
                      value: _selectedDrives[drive],
                      onChanged: (value) {
                        setState(() {
                          _selectedDrives[drive] = value ?? false;
                        });
                      },
                      title: Row(
                        children: [
                          const Icon(
                            Icons.storage,
                            color: Color(0xFF0A84FF),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Drive $drive',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                      activeColor: const Color(0xFF0A84FF),
                      checkColor: Colors.white,
                      contentPadding: EdgeInsets.zero,
                    )),
                    
                    const SizedBox(height: 16),
                    const Divider(color: Color(0xFF38383A)),
                    const SizedBox(height: 16),
                    
                    // User Folders Section
                    Row(
                      children: [
                        const Text(
                          'User Folders',
                          style: TextStyle(
                            color: Color(0xFF8E8E93),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: _browseFolderDialog,
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Add Custom'),
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFF0A84FF),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ..._selectedFolders.keys.map((folder) {
                      final folderName = folder.split(Platform.pathSeparator).last;
                      return CheckboxListTile(
                        value: _selectedFolders[folder],
                        onChanged: (value) {
                          setState(() {
                            _selectedFolders[folder] = value ?? false;
                          });
                        },
                        title: Row(
                          children: [
                            const Icon(
                              Icons.folder,
                              color: Color(0xFF0A84FF),
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    folderName,
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                  Text(
                                    folder,
                                    style: const TextStyle(
                                      color: Color(0xFF8E8E93),
                                      fontSize: 11,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        activeColor: const Color(0xFF0A84FF),
                        checkColor: Colors.white,
                        contentPadding: EdgeInsets.zero,
                      );
                    }),
                    
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1E1E),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: Color(0xFF0A84FF),
                            size: 16,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Only important file types will be indexed. System folders will be skipped.',
                              style: TextStyle(
                                color: Color(0xFF8E8E93),
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Cancel',
            style: TextStyle(color: Color(0xFF8E8E93)),
          ),
        ),
        ElevatedButton.icon(
          onPressed: _startScan,
          icon: const Icon(Icons.scanner, size: 18),
          label: const Text('Start Scan'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0A84FF),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(5),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
        ),
      ],
    );
  }
}


// Zip Progress Dialog Widget
class _ZipProgressDialog extends StatelessWidget {
  const _ZipProgressDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF2C2C2E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(
              color: Color(0xFFFF9500),
            ),
            const SizedBox(height: 20),
            const Text(
              'Zipping Folder...',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Please wait while we compress your folder',
              style: TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 13,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// Unzip Progress Dialog Widget
class _UnzipProgressDialog extends StatelessWidget {
  const _UnzipProgressDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF2C2C2E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(
              color: Color(0xFF34C759),
            ),
            const SizedBox(height: 20),
            const Text(
              'Extracting ZIP...',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Please wait while we extract your files',
              style: TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 13,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
