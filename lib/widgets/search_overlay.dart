import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import '../services/search_service.dart';
import '../services/file_manager_service.dart';
import '../utils/file_utils.dart';

class SearchOverlay extends StatefulWidget {
  final VoidCallback onClose;
  final Function(String) onNavigateToPath;
  final Function(String) onOpenFile;

  const SearchOverlay({
    super.key,
    required this.onClose,
    required this.onNavigateToPath,
    required this.onOpenFile,
  });

  @override
  State<SearchOverlay> createState() => _SearchOverlayState();
}

class _SearchOverlayState extends State<SearchOverlay> with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  List<SearchResult> _allResults = []; // All files/folders in current directory
  List<SearchResult> _filteredResults = []; // Filtered results based on query
  bool _isLoading = false;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  int _selectedIndex = -1;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );
    _animationController.forward();
    
    // Load all files/folders immediately
    _loadAllFiles();
    
    // Auto-focus search field
    Future.delayed(const Duration(milliseconds: 100), () {
      _searchFocusNode.requestFocus();
    });
    
    // Listen to search input for filtering
    _searchController.addListener(_filterResults);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadAllFiles() async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      // Get initial limited files (20 items)
      final results = await SearchService.getInitialFiles(limit: 20);
      
      if (mounted) {
        setState(() {
          _allResults = results;
          _filteredResults = results; // Show initial items
          _isLoading = false;
        });
      }
    } catch (e) {
      print('SearchOverlay: Error loading files: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _filterResults() {
    final query = _searchController.text.toLowerCase().trim();
    
    if (query.isEmpty) {
      // Show initial items if no query
      setState(() {
        _filteredResults = _allResults;
      });
    } else {
      // Search all files when user types
      _performSearch(query);
    }
  }

  Future<void> _performSearch(String query) async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      // Search all files in current directory
      final results = await SearchService.searchInCurrentDirectory(query);
      
      if (mounted) {
        setState(() {
          _filteredResults = results;
          _isLoading = false;
          _selectedIndex = -1;
        });
      }
    } catch (e) {
      print('SearchOverlay: Error searching: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _handleResultClick(SearchResult result) {
    if (result.file.type == 'Folder') {
      // Navigate to folder
      widget.onNavigateToPath(result.file.path);
      widget.onClose();
    } else {
      // Open file
      widget.onOpenFile(result.file.path);
      widget.onClose();
    }
  }

  void _handleKeyPress(KeyEvent event) {
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
        setState(() {
          if (_filteredResults.isEmpty) return;
          if (_selectedIndex < _filteredResults.length - 1) {
            _selectedIndex++;
          }
        });
      } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
        setState(() {
          if (_filteredResults.isEmpty) return;
          if (_selectedIndex > 0) {
            _selectedIndex--;
          } else if (_selectedIndex == -1 && _filteredResults.isNotEmpty) {
            _selectedIndex = 0;
          }
        });
      } else if (event.logicalKey == LogicalKeyboardKey.enter) {
        // Open selected item
        if (_selectedIndex >= 0 && _selectedIndex < _filteredResults.length) {
          _handleResultClick(_filteredResults[_selectedIndex]);
        }
        // If no selection but has results, select first
        else if (_filteredResults.isNotEmpty) {
          setState(() {
            _selectedIndex = 0;
          });
        }
      } else if (event.logicalKey == LogicalKeyboardKey.escape) {
        widget.onClose();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return KeyboardListener(
      focusNode: FocusNode(),
      onKeyEvent: _handleKeyPress,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: GestureDetector(
          onTap: widget.onClose,
          child: Container(
            color: Colors.black.withOpacity(0.5),
            child: Center(
              child: GestureDetector(
                onTap: () {}, // Prevent closing when clicking inside
                child: Container(
                  width: 700,
                  height: 600,
                  margin: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2C2C2E).withOpacity(0.95), // Semi-transparent
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF38383A).withOpacity(0.5),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.5),
                        blurRadius: 30,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Search header
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: Color(0xFF38383A), width: 1),
                          ),
                        ),
                        child: Column(
                          children: [
                            // Search input row
                            Row(
                              children: [
                                const Icon(
                                  Icons.search,
                                  color: Color(0xFF0A84FF),
                                  size: 24,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextField(
                                    controller: _searchController,
                                    focusNode: _searchFocusNode,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                    ),
                                    decoration: const InputDecoration(
                                      hintText: 'Filter files and folders...',
                                      hintStyle: TextStyle(
                                        color: Color(0xFF8E8E93),
                                        fontSize: 18,
                                      ),
                                      border: InputBorder.none,
                                    ),
                                  ),
                                ),
                                if (_searchController.text.isNotEmpty)
                                  IconButton(
                                    onPressed: () {
                                      _searchController.clear();
                                    },
                                    icon: const Icon(
                                      Icons.clear,
                                      color: Color(0xFF8E8E93),
                                      size: 20,
                                    ),
                                  ),
                                IconButton(
                                  onPressed: widget.onClose,
                                  icon: const Icon(
                                    Icons.close,
                                    color: Color(0xFF8E8E93),
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                            
                            // No filter buttons needed - just show all files
                          ],
                        ),
                      ),
                      
                      // Search results
                      Expanded(
                        child: _buildSearchResults(),
                      ),
                      
                      // Footer
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        decoration: const BoxDecoration(
                          border: Border(
                            top: BorderSide(color: Color(0xFF38383A), width: 1),
                          ),
                        ),
                        child: Row(
                          children: [
                            _buildKeyboardHint('↑↓', 'Navigate'),
                            const SizedBox(width: 16),
                            _buildKeyboardHint('Enter', 'Open'),
                            const SizedBox(width: 16),
                            _buildKeyboardHint('Esc', 'Close'),
                            const Spacer(),
                            Text(
                              _searchController.text.isEmpty 
                                  ? '${_filteredResults.length} items (showing first 20)'
                                  : '${_filteredResults.length} results',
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
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKeyboardHint(String key, String label) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0xFF38383A),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: const Color(0xFF8E8E93).withOpacity(0.3)),
          ),
          child: Text(
            key,
            style: const TextStyle(
              color: Color(0xFF8E8E93),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF8E8E93),
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  Widget _buildSearchResults() {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              color: Color(0xFF0A84FF),
            ),
            SizedBox(height: 16),
            Text(
              'Loading files...',
              style: TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }
    
    if (_allResults.isEmpty) {
      return _buildEmptyState(
        icon: Icons.folder_open,
        title: 'No files or folders',
        subtitle: 'This directory is empty',
      );
    }
    
    if (_filteredResults.isEmpty && _searchController.text.isNotEmpty) {
      return _buildEmptyState(
        icon: Icons.search_off,
        title: 'No matches found',
        subtitle: 'Try different keywords',
      );
    }
    
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: _filteredResults.length,
      itemBuilder: (context, index) {
        final result = _filteredResults[index];
        final isSelected = index == _selectedIndex;
        
        return _buildResultItem(result, isSelected);
      },
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 64,
            color: const Color(0xFF8E8E93),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const TextStyle(
              color: Color(0xFF8E8E93),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultItem(SearchResult result, bool isSelected) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _handleResultClick(result),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 2),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isSelected 
                ? const Color(0xFF0A84FF).withOpacity(0.1)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: isSelected
                ? Border.all(color: const Color(0xFF0A84FF), width: 1)
                : null,
          ),
          child: Row(
            children: [
              // Icon
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFF38383A),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  result.file.icon,
                  color: FileUtils.getFileIconColor(result.file.type),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              
              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // File name
                    Text(
                      result.file.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    
                    // Match info
                    Row(
                      children: [
                        _buildMatchBadge(result.matchType),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            result.matchedText,
                            style: const TextStyle(
                              color: Color(0xFF8E8E93),
                              fontSize: 12,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    
                    // Path
                    const SizedBox(height: 4),
                    Text(
                      result.file.path,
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
              
              // Arrow icon
              const Icon(
                Icons.arrow_forward_ios,
                color: Color(0xFF8E8E93),
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMatchBadge(String matchType) {
    Color badgeColor;
    String badgeText;
    
    switch (matchType) {
      case 'filename':
        badgeColor = const Color(0xFF0A84FF);
        badgeText = 'File';
        break;
      case 'folder':
        badgeColor = const Color(0xFFFF9500);
        badgeText = 'Folder';
        break;
      case 'metadata':
        badgeColor = const Color(0xFF32D74B);
        badgeText = 'Metadata';
        break;
      default:
        badgeColor = const Color(0xFF8E8E93);
        badgeText = 'Other';
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: badgeColor.withOpacity(0.2),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: badgeColor.withOpacity(0.5), width: 1),
      ),
      child: Text(
        badgeText,
        style: TextStyle(
          color: badgeColor,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}