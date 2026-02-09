import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:io';
import '../services/hive_search_service.dart';
import '../services/file_manager_service.dart';
import '../utils/toast_utils.dart';

/// Fast search widget with debounce - Global search from indexed database
class FastSearchWidget extends StatefulWidget {
  final VoidCallback onClose;
  final Function(FileEntry) onFileSelected;

  const FastSearchWidget({
    super.key,
    required this.onClose,
    required this.onFileSelected,
  });

  @override
  State<FastSearchWidget> createState() => _FastSearchWidgetState();
}

class _FastSearchWidgetState extends State<FastSearchWidget> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final HiveSearchService _searchService = HiveSearchService();
  
  List<SearchResult> _results = [];
  bool _isSearching = false;
  bool _isLoadingInitial = true;
  bool _isScanning = false;
  String _scanningStatus = '';
  int _scannedFiles = 0;
  int _totalIndexedFiles = 0;
  Timer? _debounceTimer;
  
  // Debounce 300ms
  static const _debounceDuration = Duration(milliseconds: 300);
  
  @override
  void initState() {
    super.initState();
    _searchFocusNode.requestFocus();
    _searchController.addListener(_onSearchChanged);
    _initializeSearch();
  }
  
  /// Initialize search service and load data
  Future<void> _initializeSearch() async {
    setState(() => _isLoadingInitial = true);
    
    try {
      await _searchService.initialize();
      
      // Get total indexed files
      _totalIndexedFiles = _searchService.totalFiles;
      
      // Load initial files
      if (_totalIndexedFiles > 0) {
        await _loadAllFiles();
      }
      
      if (mounted) {
        setState(() => _isLoadingInitial = false);
      }
    } catch (e) {
      print('Error initializing search: $e');
      if (mounted) {
        setState(() => _isLoadingInitial = false);
      }
    }
  }
  
  /// Load all files from database
  Future<void> _loadAllFiles() async {
    final allFiles = _searchService.fileBox?.values.toList() ?? [];
    
    setState(() {
      _results = allFiles.map((entry) => SearchResult(
        entry: entry,
        score: 0,
        matchedFields: [],
        matchedValues: [],
        isFromDatabase: true,
      )).toList();
      
      // Sort by modified date (newest first)
      _results.sort((a, b) => b.entry.modified.compareTo(a.entry.modified));
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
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
      setState(() => _isSearching = false);
      return;
    }
    
    final results = await _searchService.searchWithMatchInfo(query, limit: 500);
    
    setState(() {
      _results = results;
      _isSearching = false;
    });
  }
  
  /// Show scan dialog
  void _showScanDialog() async {
    await showDialog(
      context: context,
      builder: (context) => _ScanDialog(
        onScan: _startScan,
      ),
    );
  }
  
  /// Start scanning selected paths
  void _startScan(List<String> selectedPaths) async {
    setState(() {
      _isScanning = true;
      _scannedFiles = 0;
      _scanningStatus = 'Initializing scan...';
    });

    try {
      await _searchService.initialize();
      
      for (final path in selectedPaths) {
        if (!_isScanning) break;
        
        setState(() {
          _scanningStatus = 'Scanning $path...';
        });
        
        await _scanPath(path);
      }
      
      setState(() {
        _isScanning = false;
        _scanningStatus = '';
        _totalIndexedFiles = _searchService.totalFiles;
      });
      
      // Reload results
      await _loadAllFiles();
      
      if (mounted) {
        ToastUtils.showSuccess(
          context,
          message: 'Scan completed! $_scannedFiles files indexed.',
        );
      }
    } catch (e) {
      setState(() {
        _isScanning = false;
        _scanningStatus = '';
      });
      
      if (mounted) {
        ToastUtils.showError(
          context,
          message: 'Scan error: $e',
        );
      }
    }
  }
  
  /// Scan a specific path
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
            
            if (name.startsWith('.')) continue;
            
            final extension = name.contains('.') ? name.split('.').last.toLowerCase() : '';
            
            if (_isImportantFileType(extension)) {
              final existing = _searchService.fileBox?.get(filePath);
              if (existing == null) {
                final stat = await entity.stat();
                final parentPath = filePath.substring(0, filePath.lastIndexOf(Platform.pathSeparator));
                final parentName = parentPath.split(Platform.pathSeparator).last;
                
                // Read metadata if available
                Map<String, dynamic>? metadata;
                try {
                  metadata = await FileManagerService.readFileMetadata(filePath);
                  if (metadata != null && metadata.isNotEmpty) {
                    print('✓ Metadata found for: $name');
                    print('  Event: ${metadata['eventName']}');
                    print('  Tags: ${metadata['tags']}');
                    print('  People: ${metadata['people']}');
                  }
                } catch (e) {
                  // Metadata not available, continue without it
                  metadata = null;
                }
                
                final fileEntry = FileEntry(
                  path: filePath,
                  name: name,
                  extension: extension,
                  size: stat.size,
                  modified: stat.modified,
                  isDirectory: false,
                  parentPath: parentPath,
                  parentName: parentName,
                  metadata: metadata,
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
            
            if (_isSystemFolder(name)) continue;
            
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
    return KeyboardListener(
      focusNode: FocusNode(),
      autofocus: true,
      onKeyEvent: (event) {
        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
          widget.onClose();
        }
      },
      child: Container(
        color: Colors.black.withOpacity(0.5),
        child: Center(
          child: Container(
            width: 800,
            height: 650,
            margin: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF2C2C2E).withOpacity(0.95),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: const Color(0xFF38383A)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.5),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Stack(
              children: [
                Column(
                  children: [
                    _buildHeader(),
                    _buildSearchInput(),
                    Expanded(child: _buildResults()),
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
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFF38383A))),
      ),
      child: Row(
        children: [
          const Icon(Icons.search, color: Color(0xFF0A84FF), size: 24),
          const SizedBox(width: 12),
          const Text(
            'Global Search',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          // Scan button - HIDDEN
          // ElevatedButton.icon(
          //   onPressed: _isScanning ? null : _showScanDialog,
          //   icon: const Icon(Icons.scanner, size: 16),
          //   label: const Text('Scan Folders'),
          //   style: ElevatedButton.styleFrom(
          //     backgroundColor: const Color(0xFF0A84FF),
          //     foregroundColor: Colors.white,
          //     disabledBackgroundColor: const Color(0xFF38383A),
          //     shape: RoundedRectangleBorder(
          //       borderRadius: BorderRadius.circular(5),
          //     ),
          //     padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          //   ),
          // ),
          // const SizedBox(width: 12),
          // Total files indicator - HIDDEN
          // Container(
          //   padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          //   decoration: BoxDecoration(
          //     color: const Color(0xFF1E1E1E),
          //     borderRadius: BorderRadius.circular(5),
          //     border: Border.all(color: const Color(0xFF38383A)),
          //   ),
          //   child: Row(
          //     children: [
          //       const Icon(Icons.storage, size: 14, color: Color(0xFF0A84FF)),
          //       const SizedBox(width: 6),
          //       Text(
          //         '$_totalIndexedFiles files',
          //         style: const TextStyle(
          //           color: Color(0xFF8E8E93),
          //           fontSize: 12,
          //           fontWeight: FontWeight.w600,
          //         ),
          //       ),
          //     ],
          //   ),
          // ),
          // const SizedBox(width: 12),
          IconButton(
            onPressed: widget.onClose,
            icon: const Icon(Icons.close, size: 20),
            color: const Color(0xFF8E8E93),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchInput() {
    return Container(
      padding: const EdgeInsets.all(16),
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocusNode,
        style: const TextStyle(color: Colors.white, fontSize: 16),
        decoration: InputDecoration(
          hintText: 'Search by name, tags, people, event, description... (Global)',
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
          prefixIcon: const Icon(Icons.search, color: Color(0xFF8E8E93)),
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
        ),
      ),
    );
  }

  Widget _buildResults() {
    // Show loading for initial files
    if (_isLoadingInitial) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Color(0xFF0A84FF)),
            SizedBox(height: 16),
            Text(
              'Loading indexed files...',
              style: TextStyle(color: Color(0xFF8E8E93), fontSize: 14),
            ),
          ],
        ),
      );
    }
    
    // Show searching indicator
    if (_isSearching) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF0A84FF)),
      );
    }
    
    // Show empty state if no files indexed
    if (_totalIndexedFiles == 0) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.folder_open, size: 64, color: Colors.white.withOpacity(0.2)),
            const SizedBox(height: 16),
            Text(
              'No files indexed yet',
              style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              'Click "Scan Folders" to index your files',
              style: TextStyle(color: Colors.white.withOpacity(0.3), fontSize: 12),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _showScanDialog,
              icon: const Icon(Icons.scanner, size: 18),
              label: const Text('Scan Folders'),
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
        ),
      );
    }
    
    // Show no results
    if (_results.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off, size: 64, color: Colors.white.withOpacity(0.2)),
            const SizedBox(height: 16),
            Text(
              'No results found',
              style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              'Try different keywords',
              style: TextStyle(color: Colors.white.withOpacity(0.3), fontSize: 12),
            ),
          ],
        ),
      );
    }
    
    // Show results with header
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFF38383A))),
          ),
          child: Row(
            children: [
              Icon(
                _searchController.text.isEmpty ? Icons.folder : Icons.search,
                size: 16,
                color: const Color(0xFF8E8E93),
              ),
              const SizedBox(width: 8),
              Text(
                _searchController.text.isEmpty
                    ? 'All Indexed Files (${_results.length})'
                    : 'Search Results (${_results.length})',
                style: const TextStyle(
                  color: Color(0xFF8E8E93),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _results.length,
            itemBuilder: (context, index) => _buildResultItem(_results[index]),
          ),
        ),
      ],
    );
  }

  Widget _buildResultItem(SearchResult result) {
    final entry = result.entry;
    final isFromDatabase = result.isFromDatabase ?? true;
    
    return InkWell(
      onTap: () {
        widget.onFileSelected(entry);
        widget.onClose();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFF38383A), width: 0.5)),
        ),
        child: Row(
          children: [
            Icon(
              entry.isDirectory ? Icons.folder : _getFileIcon(entry.extension),
              color: entry.isDirectory ? const Color(0xFF0A84FF) : _getFileColor(entry.extension),
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.name,
                          style: const TextStyle(color: Colors.white, fontSize: 14),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      // const SizedBox(width: 8),
                      // Source indicator tag - HIDDEN
                      // _buildSourceTag(isFromDatabase),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // Match badges
                  if (result.matchedFields.isNotEmpty)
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
  
  /// Build source indicator tag (Database or Manual)
  Widget _buildSourceTag(bool isFromDatabase) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: isFromDatabase 
            ? const Color(0xFF0A84FF).withOpacity(0.15)
            : const Color(0xFFFF9500).withOpacity(0.15),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(
          color: isFromDatabase 
              ? const Color(0xFF0A84FF).withOpacity(0.4)
              : const Color(0xFFFF9500).withOpacity(0.4),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isFromDatabase ? Icons.storage : Icons.folder_open,
            size: 10,
            color: isFromDatabase ? const Color(0xFF0A84FF) : const Color(0xFFFF9500),
          ),
          const SizedBox(width: 4),
          Text(
            isFromDatabase ? 'DB' : 'LIVE',
            style: TextStyle(
              color: isFromDatabase ? const Color(0xFF0A84FF) : const Color(0xFFFF9500),
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMatchBadge(String field, String value) {
    IconData icon;
    Color color;
    
    switch (field) {
      case 'Person':
        icon = Icons.person;
        color = const Color(0xFFFF9500); // Orange
        break;
      case 'Tag':
        icon = Icons.local_offer;
        color = const Color(0xFF34C759); // Green
        break;
      case 'Event':
        icon = Icons.event;
        color = const Color(0xFF0A84FF); // Blue
        break;
      case 'Description':
        icon = Icons.description;
        color = const Color(0xFF5856D6); // Purple
        break;
      case 'Division':
        icon = Icons.business;
        color = const Color(0xFFFF2D55); // Red
        break;
      case 'Filename':
        icon = Icons.insert_drive_file;
        color = const Color(0xFF8E8E93); // Gray
        break;
      case 'Folder':
        icon = Icons.folder;
        color = const Color(0xFF8E8E93); // Gray
        break;
      case 'Type':
        icon = Icons.category;
        color = const Color(0xFF8E8E93); // Gray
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


// Scan Dialog Widget - Same as Indexed Files Browser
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
      ToastUtils.showWarning(
        context,
        message: 'Please select at least one location to scan',
      );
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

