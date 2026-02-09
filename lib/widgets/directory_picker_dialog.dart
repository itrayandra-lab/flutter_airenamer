import 'package:flutter/material.dart';
import 'dart:io';

class DirectoryPickerDialog extends StatefulWidget {
  final String currentPath;
  final Function(String) onDirectorySelected;

  const DirectoryPickerDialog({
    super.key,
    required this.currentPath,
    required this.onDirectorySelected,
  });

  @override
  State<DirectoryPickerDialog> createState() => _DirectoryPickerDialogState();
}

class _DirectoryPickerDialogState extends State<DirectoryPickerDialog> {
  late String _currentPath;
  List<Directory> _directories = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _currentPath = widget.currentPath;
    _loadDirectories();
  }

  Future<void> _loadDirectories() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final dir = Directory(_currentPath);
      final entities = await dir.list().toList();
      
      final dirs = entities
          .whereType<Directory>()
          .where((d) => !d.path.split(Platform.pathSeparator).last.startsWith('.'))
          .toList();
      
      dirs.sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
      
      setState(() {
        _directories = dirs;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _directories = [];
        _isLoading = false;
      });
    }
  }

  void _navigateToDirectory(String path) {
    setState(() {
      _currentPath = path;
    });
    _loadDirectories();
  }

  void _navigateUp() {
    final dir = Directory(_currentPath);
    final parent = dir.parent;
    if (parent.path != dir.path) {
      _navigateToDirectory(parent.path);
    }
  }

  String _getDirectoryName(String path) {
    return path.split(Platform.pathSeparator).last;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF2C2C2E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Container(
        width: 600,
        height: 500,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                const Icon(
                  Icons.folder_open,
                  color: Color(0xFF0A84FF),
                  size: 24,
                ),
                const SizedBox(width: 12),
                const Text(
                  'Select Destination Folder',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, size: 20),
                  color: const Color(0xFF8E8E93),
                ),
              ],
            ),
            
            const SizedBox(height: 16),
            
            // Current path with up button
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF38383A)),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _navigateUp,
                    icon: const Icon(Icons.arrow_upward, size: 18),
                    color: const Color(0xFF0A84FF),
                    tooltip: 'Go up',
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _currentPath,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 16),
            
            // Directory list
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E1E),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF38383A)),
                ),
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF0A84FF),
                        ),
                      )
                    : _directories.isEmpty
                        ? const Center(
                            child: Text(
                              'No folders in this directory',
                              style: TextStyle(
                                color: Color(0xFF8E8E93),
                                fontSize: 14,
                              ),
                            ),
                          )
                        : ListView.builder(
                            itemCount: _directories.length,
                            itemBuilder: (context, index) {
                              final dir = _directories[index];
                              final dirName = _getDirectoryName(dir.path);
                              
                              return InkWell(
                                onTap: () => _navigateToDirectory(dir.path),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  decoration: const BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(
                                        color: Color(0xFF38383A),
                                        width: 1,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.folder,
                                        color: Color(0xFF0A84FF),
                                        size: 20,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          dirName,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                      const Icon(
                                        Icons.chevron_right,
                                        color: Color(0xFF8E8E93),
                                        size: 20,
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
            
            // Actions
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: Color(0xFF8E8E93)),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: () {
                    widget.onDirectorySelected(_currentPath);
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A84FF),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  child: const Text('Select This Folder'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
