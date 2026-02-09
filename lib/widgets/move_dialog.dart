import 'dart:io';
import 'package:flutter/material.dart';
import '../models/file_item.dart';
import '../services/file_manager_service.dart';
import '../services/system_service.dart';
import '../utils/file_utils.dart';
import '../utils/toast_utils.dart';

class MoveDialog extends StatefulWidget {
  final FileItem file;

  const MoveDialog({
    super.key,
    required this.file,
  });

  @override
  State<MoveDialog> createState() => _MoveDialogState();
}

class _MoveDialogState extends State<MoveDialog> {
  Directory? _currentDirectory;
  List<FileItem> _folders = [];
  bool _isLoading = true;
  String _currentPath = '';
  List<String> _pathHistory = [];

  @override
  void initState() {
    super.initState();
    _loadInitialDirectory();
  }

  Future<void> _loadInitialDirectory() async {
    // Start from current directory
    _currentDirectory = FileManagerService.currentDirectory ?? Directory.current;
    _currentPath = _currentDirectory!.path;
    _updatePathHistory();
    await _loadFolders();
  }

  void _updatePathHistory() {
    final parts = _currentPath.split(Platform.pathSeparator);
    _pathHistory = ['This PC'];
    
    for (int i = 0; i < parts.length; i++) {
      if (parts[i].isNotEmpty) {
        _pathHistory.add(parts[i]);
      }
    }
  }

  Future<void> _loadFolders() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final entities = await _currentDirectory!.list().toList();
      List<FileItem> folders = [];

      for (var entity in entities) {
        if (entity is Directory) {
          try {
            final stat = await entity.stat();
            final name = entity.path.split(Platform.pathSeparator).last;
            
            folders.add(FileItem(
              name: name,
              icon: Icons.folder,
              type: 'Folder',
              size: 'Folder',
              dateModified: stat.modified,
              path: entity.path,
            ));
          } catch (e) {
            // Skip folders that can't be accessed
            continue;
          }
        }
      }

      // Sort folders alphabetically
      folders.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

      setState(() {
        _folders = folders;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _folders = [];
        _isLoading = false;
      });
    }
  }

  Future<void> _navigateToFolder(String path) async {
    try {
      final dir = Directory(path);
      if (await dir.exists()) {
        _currentDirectory = dir;
        _currentPath = path;
        _updatePathHistory();
        await _loadFolders();
      }
    } catch (e) {
      // Handle error
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cannot access folder: ${e.toString()}'),
          backgroundColor: const Color(0xFFFF453A),
        ),
      );
    }
  }

  Future<void> _navigateUp() async {
    if (_currentDirectory != null) {
      try {
        final parent = _currentDirectory!.parent;
        if (await parent.exists()) {
          await _navigateToFolder(parent.path);
        }
      } catch (e) {
        // Handle error
      }
    }
  }

  Future<void> _navigateToPathIndex(int index) async {
    if (index < 0 || index >= _pathHistory.length) return;
    
    String path = '';
    if (index == 0) {
      // This PC - show drives
      _showDriveSelection();
      return;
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
    
    await _navigateToFolder(path);
  }

  void _showDriveSelection() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(5),
        ),
        title: const Text(
          'Select Drive',
          style: TextStyle(color: Colors.white),
        ),
        content: SizedBox(
          width: 300,
          height: 200,
          child: ListView(
            children: SystemService.getSystemItems()
                .where((item) => item.title == 'This PC')
                .expand((item) => item.items)
                .where((subItem) => subItem.path != null)
                .map((drive) => ListTile(
                      leading: Icon(
                        drive.icon,
                        color: const Color(0xFF8E8E93),
                      ),
                      title: Text(
                        drive.title,
                        style: const TextStyle(color: Colors.white),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        _navigateToFolder(drive.path!);
                      },
                    ))
                .toList(),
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
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF2C2C2E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(5),
      ),
      child: Container(
        width: 600,
        height: 500,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                const Icon(
                  Icons.drive_file_move,
                  color: Color(0xFF0A84FF),
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Move "${widget.file.name}" to:',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(
                    Icons.close,
                    color: Color(0xFF8E8E93),
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Navigation toolbar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: const Color(0xFF38383A)),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _navigateUp,
                    icon: const Icon(
                      Icons.arrow_upward,
                      size: 16,
                      color: Color(0xFF8E8E93),
                    ),
                    tooltip: 'Up',
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.folder_open,
                    size: 16,
                    color: Color(0xFF8E8E93),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _buildPathBreadcrumbs(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            
            // Folder list
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E1E),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: const Color(0xFF38383A)),
                ),
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF0A84FF),
                        ),
                      )
                    : _folders.isEmpty
                        ? const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.folder_off,
                                  size: 48,
                                  color: Color(0xFF8E8E93),
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'No folders found',
                                  style: TextStyle(
                                    color: Color(0xFF8E8E93),
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            itemCount: _folders.length,
                            itemBuilder: (context, index) {
                              final folder = _folders[index];
                              return InkWell(
                                onTap: () => _navigateToFolder(folder.path),
                                onHover: (isHovered) {
                                  // Add hover effect if needed
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: const BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(
                                        color: Color(0xFF38383A),
                                        width: 0.5,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.folder,
                                        size: 18,
                                        color: FileUtils.getFileIconColor('Folder'),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          folder.name,
                                          style: const TextStyle(
                                            color: Color(0xFFFFFFFF),
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                      const Icon(
                                        Icons.chevron_right,
                                        size: 16,
                                        color: Color(0xFF8E8E93),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ),
            const SizedBox(height: 16),
            
            // Current selection info
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: const Color(0xFF38383A)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 16,
                    color: Color(0xFF0A84FF),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Moving to: $_currentPath',
                      style: const TextStyle(
                        color: Color(0xFF8E8E93),
                        fontSize: 12,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            
            // Actions
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: Color(0xFF8E8E93)),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () async {
                    if (_currentDirectory != null) {
                      // Check if trying to move to the same directory
                      if (_currentDirectory!.path == 
                          Directory(widget.file.path).parent.path) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Cannot move to the same location'),
                            backgroundColor: Color(0xFFFF9F0A),
                          ),
                        );
                        return;
                      }
                      
                      final success = await FileManagerService.moveItem(
                        widget.file.path,
                        _currentDirectory!.path,
                      );
                      
                      if (success) {
                        Navigator.pop(context, true);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Failed to move file'),
                            backgroundColor: Color(0xFFFF453A),
                          ),
                        );
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A84FF),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  child: const Text('Move Here'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildPathBreadcrumbs() {
    List<Widget> breadcrumbs = [];
    
    for (int i = 0; i < _pathHistory.length; i++) {
      // Add separator if not first item
      if (i > 0) {
        breadcrumbs.add(
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Icon(
              Icons.chevron_right,
              size: 14,
              color: Color(0xFF8E8E93),
            ),
          ),
        );
      }
      
      // Add path item
      breadcrumbs.add(
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: () => _navigateToPathIndex(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                _pathHistory[i],
                style: TextStyle(
                  fontSize: 13,
                  color: i == _pathHistory.length - 1 
                      ? const Color(0xFFFFFFFF) 
                      : const Color(0xFF0A84FF),
                ),
              ),
            ),
          ),
        ),
      );
    }
    
    return breadcrumbs;
  }
}