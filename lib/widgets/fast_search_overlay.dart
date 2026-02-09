import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import '../services/file_index_service.dart';

/// Fast search overlay using indexed search
class FastSearchOverlay extends StatefulWidget {
  final VoidCallback onClose;
  final Function(FileIndexEntry) onFileSelected;

  const FastSearchOverlay({
    super.key,
    required this.onClose,
    required this.onFileSelected,
  });

  @override
  State<FastSearchOverlay> createState() => _FastSearchOverlayState();
}

class _FastSearchOverlayState extends State<FastSearchOverlay> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final FileIndexService _indexService = FileIndexService();
  
  List<FileIndexEntry> _searchResults = [];
  bool _isSearching = false;
  Timer? _debounceTimer;
  
  // Debounce duration
  static const _debounceDuration = Duration(milliseconds: 300);
  
  @override
  void initState() {
    super.initState();
    _searchFocusNode.requestFocus();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  /// Handle search input with debounce
  void _onSearchChanged() {
    // Cancel previous timer
    _debounceTimer?.cancel();
    
    // Set searching state
    if (!_isSearching) {
      setState(() {
        _isSearching = true;
      });
    }
    
    // Start new timer
    _debounceTimer = Timer(_debounceDuration, () {
      _performSearch();
    });
  }

  /// Perform actual search
  void _performSearch() {
    final query = _searchController.text.trim();
    
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }
    
    // Search using index (instant!)
    final stopwatch = Stopwatch()..start();
    final results = _indexService.search(
      query,
      limit: 100,
      searchMetadata: true,
    );
    stopwatch.stop();
    
    print('FastSearch: Found ${results.length} results in ${stopwatch.elapsedMilliseconds}ms');
    
    setState(() {
      _searchResults = results;
      _isSearching = false;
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
            width: 700,
            height: 600,
            margin: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF2C2C2E).withOpacity(0.95),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF38383A)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.5),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              children: [
                // Header
                _buildHeader(),
                
                // Search input
                _buildSearchInput(),
                
                // Index status
                _buildIndexStatus(),
                
                // Results
                Expanded(
                  child: _buildResults(),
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
        border: Border(
          bottom: BorderSide(color: Color(0xFF38383A)),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.search,
            color: Color(0xFF0A84FF),
            size: 24,
          ),
          const SizedBox(width: 12),
          const Text(
            'Fast Search',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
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
          hintText: 'Search files... (instant search)',
          hintStyle: TextStyle(color: Colors.white.withOpacity(0.4)),
          filled: true,
          fillColor: const Color(0xFF1E1E1E),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFF38383A)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFF38383A)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFF0A84FF), width: 2),
          ),
          prefixIcon: const Icon(Icons.search, color: Color(0xFF8E8E93)),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  onPressed: () {
                    _searchController.clear();
                  },
                  icon: const Icon(Icons.clear, size: 20),
                  color: const Color(0xFF8E8E93),
                )
              : null,
        ),
      ),
    );
  }

  Widget _buildIndexStatus() {
    if (!_indexService.isIndexed) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        color: Colors.orange.withOpacity(0.1),
        child: Text(
          _indexService.isIndexing
              ? 'Indexing files... Please wait.'
              : 'Index not ready. Search may be slow.',
          style: const TextStyle(color: Colors.orange, fontSize: 12),
        ),
      );
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        '${_indexService.totalFiles} files indexed • Instant search enabled',
        style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 12),
      ),
    );
  }

  Widget _buildResults() {
    if (_isSearching) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF0A84FF)),
      );
    }
    
    if (_searchController.text.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search,
              size: 64,
              color: Colors.white.withOpacity(0.2),
            ),
            const SizedBox(height: 16),
            Text(
              'Start typing to search',
              style: TextStyle(
                color: Colors.white.withOpacity(0.4),
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Search in ${_indexService.totalFiles} indexed files',
              style: TextStyle(
                color: Colors.white.withOpacity(0.3),
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }
    
    if (_searchResults.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 64,
              color: Colors.white.withOpacity(0.2),
            ),
            const SizedBox(height: 16),
            Text(
              'No results found',
              style: TextStyle(
                color: Colors.white.withOpacity(0.4),
                fontSize: 16,
              ),
            ),
          ],
        ),
      );
    }
    
    return ListView.builder(
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        final entry = _searchResults[index];
        return _buildResultItem(entry);
      },
    );
  }

  Widget _buildResultItem(FileIndexEntry entry) {
    return InkWell(
      onTap: () {
        widget.onFileSelected(entry);
        widget.onClose();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Color(0xFF38383A), width: 0.5),
          ),
        ),
        child: Row(
          children: [
            Icon(
              _getFileIcon(entry),
              color: _getFileColor(entry),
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
                  const SizedBox(height: 2),
                  Text(
                    entry.parentPath,
                    style: const TextStyle(
                      color: Color(0xFF8E8E93),
                      fontSize: 12,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              _formatSize(entry.size),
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

  IconData _getFileIcon(FileIndexEntry entry) {
    if (entry.isDirectory) return Icons.folder;
    
    switch (entry.type) {
      case FileType.image:
        return Icons.image;
      case FileType.video:
        return Icons.video_file;
      case FileType.document:
        return Icons.description;
      case FileType.pdf:
        return Icons.picture_as_pdf;
      case FileType.excel:
        return Icons.table_chart;
      case FileType.audio:
        return Icons.audio_file;
      case FileType.archive:
        return Icons.folder_zip;
      case FileType.code:
        return Icons.code;
      default:
        return Icons.insert_drive_file;
    }
  }

  Color _getFileColor(FileIndexEntry entry) {
    if (entry.isDirectory) return const Color(0xFF0A84FF);
    
    switch (entry.type) {
      case FileType.image:
        return Colors.green;
      case FileType.video:
        return Colors.purple;
      case FileType.document:
        return Colors.blue;
      case FileType.pdf:
        return Colors.red;
      case FileType.excel:
        return Colors.teal;
      case FileType.audio:
        return Colors.orange;
      case FileType.archive:
        return Colors.amber;
      case FileType.code:
        return Colors.cyan;
      default:
        return const Color(0xFF8E8E93);
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}
