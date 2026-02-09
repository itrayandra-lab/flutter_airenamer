import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import '../utils/toast_utils.dart';
import '../widgets/sidebar.dart';
import '../widgets/top_toolbar.dart';
import '../widgets/file_grid_view.dart';
import '../widgets/file_list_view.dart';
import '../widgets/move_dialog.dart';
import '../widgets/file_viewer_overlay.dart';
import '../widgets/file_properties_dialog.dart';
import '../widgets/description_panel.dart';
import '../widgets/search_overlay.dart';
import '../widgets/fast_search_widget.dart';
import '../services/hive_search_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../widgets/directory_picker_dialog.dart';
import '../screens/settings_screen.dart';
import '../screens/user_screen.dart';
import '../screens/database_viewer_screen.dart';
import '../services/file_manager_service.dart';
import '../services/zip_service.dart';
import '../models/file_item.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int selectedViewIndex = 0;
  List<FileItem> files = [];
  bool isLoading = true;
  String activeScreen = 'files'; // 'files', 'settings', 'user'
  Set<String> selectedFiles = {}; // Track selected file paths
  bool showDescriptionPanel = false;
  bool isOrganizing = false; // Track organization state
  bool showSearchOverlay = false; // Track search overlay state
  bool _fastSearchEnabled = false; // Track fast search setting
  late FocusNode _keyboardFocusNode;
  
  // Clipboard for copy/cut/paste
  Set<String> _clipboardFiles = {};
  bool _isCutOperation = false; // true = cut, false = copy
  
  // Undo stack - menyimpan state sebelum operasi
  List<Map<String, dynamic>> _undoStack = [];
  static const int _maxUndoStack = 10;

  void _pushUndoState(String operation, Map<String, dynamic> data) {
    _undoStack.add({
      'operation': operation,
      'data': data,
      'timestamp': DateTime.now(),
    });
    
    // Limit stack size
    if (_undoStack.length > _maxUndoStack) {
      _undoStack.removeAt(0);
    }
  }

  Future<void> _performUndo() async {
    if (_undoStack.isEmpty) {
      ToastUtils.showWarning(
        context,
        message: "Nothing to undo",
      );
      return;
    }

    final undoState = _undoStack.removeLast();
    final operation = undoState['operation'];
    final data = undoState['data'];

    try {
      switch (operation) {
        case 'select':
          // Undo selection - restore previous selection state
          setState(() {
            selectedFiles = Set<String>.from(data['previousSelection'] ?? {});
            showDescriptionPanel = selectedFiles.isNotEmpty;
          });
          ToastUtils.showSuccess(
            context,
            message: "Selection restored",
          );
          break;

        case 'copy':
          // Undo copy - restore previous clipboard state and clear current
          setState(() {
            _clipboardFiles = Set<String>.from(data['previousClipboard'] ?? {});
            _isCutOperation = data['previousIsCut'] ?? false;
          });
          ToastUtils.showSuccess(
            context,
            message: "Copy cancelled",
          );
          break;

        case 'cut':
          // Undo cut - restore previous clipboard state and clear current
          setState(() {
            _clipboardFiles = Set<String>.from(data['previousClipboard'] ?? {});
            _isCutOperation = data['previousIsCut'] ?? false;
          });
          ToastUtils.showSuccess(
            context,
            message: "Cut cancelled",
          );
          break;

        case 'paste':
          // Undo paste - delete pasted files
          final pastedFiles = data['pastedFiles'] as List<String>?;
          if (pastedFiles != null) {
            for (final filePath in pastedFiles) {
              try {
                final file = File(filePath);
                final directory = Directory(filePath);
                if (await file.exists()) {
                  await file.delete();
                } else if (await directory.exists()) {
                  await directory.delete(recursive: true);
                }
              } catch (e) {
                // Continue with other files
              }
            }
            await _reloadCurrentDirectory();
            ToastUtils.showSuccess(
              context,
              message: "Paste undone",
            );
          }
          break;

        default:
          ToastUtils.showWarning(
            context,
            message: "Cannot undo this operation",
          );
      }
    } catch (e) {
      ToastUtils.showError(
        context,
        message: "Undo failed: ${e.toString()}",
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _keyboardFocusNode = FocusNode();
    _loadFiles();
    _loadFastSearchSetting();
  }

  @override
  void dispose() {
    _keyboardFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadFastSearchSetting() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _fastSearchEnabled = prefs.getBool('fast_search_enabled') ?? false;
    });
  }

  Future<void> _loadFiles() async {
    setState(() {
      isLoading = true;
    });
    
    await FileManagerService.initialize();
    final loadedFiles = await FileManagerService.getFiles();
    
    setState(() {
      files = loadedFiles;
      isLoading = false;
    });
  }

  Future<void> _navigateToDirectory(String path) async {
    setState(() {
      isLoading = true;
    });
    
    final success = await FileManagerService.navigateToDirectory(path);
    if (success) {
      final loadedFiles = await FileManagerService.getFiles();
      setState(() {
        files = loadedFiles;
        isLoading = false;
      });
    } else {
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> _navigateBack() async {
    setState(() {
      isLoading = true;
    });
    
    final success = await FileManagerService.navigateBack();
    if (success) {
      final loadedFiles = await FileManagerService.getFiles();
      setState(() {
        files = loadedFiles;
        isLoading = false;
      });
    } else {
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> _navigateForward() async {
    setState(() {
      isLoading = true;
    });
    
    final success = await FileManagerService.navigateForward();
    if (success) {
      final loadedFiles = await FileManagerService.getFiles();
      setState(() {
        files = loadedFiles;
        isLoading = false;
      });
    } else {
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> _navigateToPathIndex(int index) async {
    setState(() {
      isLoading = true;
    });
    
    final success = await FileManagerService.navigateToPathIndex(index);
    if (success) {
      final loadedFiles = await FileManagerService.getFiles();
      setState(() {
        files = loadedFiles;
        isLoading = false;
      });
    } else {
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> _reloadCurrentDirectory() async {
    setState(() {
      isLoading = true;
    });
    
    // Reload files from current directory without changing location
    final loadedFiles = await FileManagerService.getFiles();
    
    setState(() {
      files = loadedFiles;
      isLoading = false;
    });
  }

  Future<void> _showRenameDialog(FileItem file) async {
    final controller = TextEditingController(text: file.name);
    
    Future<void> performRename() async {
      final newName = controller.text.trim();
      if (newName.isNotEmpty && newName != file.name) {
        final success = await FileManagerService.renameItem(file.path, newName);
        if (success) {
          Navigator.pop(context, true);
        } else {
          // Show error message
          ToastUtils.showError(context, message: 'Failed to rename file. File may already exist or be in use.');
          Navigator.pop(context, false);
        }
      } else {
        Navigator.pop(context, false);
      }
    }
    
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(5),
        ),
        title: const Text(
          'Rename',
          style: TextStyle(color: Colors.white),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Color(0xFF38383A)),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Color(0xFF0A84FF)),
            ),
          ),
          onSubmitted: (_) => performRename(),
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
            onPressed: performRename,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0A84FF),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
              ),
            ),
            child: const Text('Rename'),
          ),
        ],
      ),
    );

    // Refresh current directory if rename was successful
    if (result == true) {
      final loadedFiles = await FileManagerService.getFiles();
      setState(() {
        files = loadedFiles;
      });
    }
  }

  Future<void> _showMoveDialog(FileItem file) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => MoveDialog(file: file),
    );

    // Refresh current directory if move was successful
    if (result == true) {
      final loadedFiles = await FileManagerService.getFiles();
      setState(() {
        files = loadedFiles;
      });
    }
  }

  Future<void> _showFileViewer(FileItem file) async {
    await Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            FileViewerOverlay(file: file),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 200),
        opaque: false,
      ),
    );
  }

  Future<void> _showPropertiesDialog(FileItem file) async {
    await showDialog(
      context: context,
      builder: (context) => FilePropertiesDialog(file: file),
    );
  }

  Future<void> _showNewFolderDialog() async {
    final controller = TextEditingController(text: 'New Folder');
    
    Future<void> performCreate() async {
      final folderName = controller.text.trim();
      if (folderName.isNotEmpty) {
        final success = await FileManagerService.createFolder(folderName);
        if (success) {
          Navigator.pop(context, true);
        } else {
          // Show error message
          ToastUtils.showError(context, message: 'Failed to create folder. Folder may already exist.');
          Navigator.pop(context, false);
        }
      } else {
        Navigator.pop(context, false);
      }
    }
    
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(5),
        ),
        title: const Text(
          'New Folder',
          style: TextStyle(color: Colors.white),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Color(0xFF38383A)),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Color(0xFF0A84FF)),
            ),
            hintText: 'Folder name',
            hintStyle: TextStyle(color: Color(0xFF8E8E93)),
          ),
          onSubmitted: (_) => performCreate(),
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
            onPressed: performCreate,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0A84FF),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
              ),
            ),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    // Refresh current directory if folder creation was successful
    if (result == true) {
      final loadedFiles = await FileManagerService.getFiles();
      setState(() {
        files = loadedFiles;
      });
    }
  }

  void _navigateToScreen(String screenName) {
    setState(() {
      activeScreen = screenName;
      // Clear selections when switching screens
      selectedFiles.clear();
      showDescriptionPanel = false;
    });
  }

  void _toggleFileSelection(FileItem file) {
    // Save undo state
    _pushUndoState('select', {
      'previousSelection': Set<String>.from(selectedFiles),
    });
    
    // Allow selection of both files and folders
    setState(() {
      if (selectedFiles.contains(file.path)) {
        selectedFiles.remove(file.path);
      } else {
        selectedFiles.add(file.path);
      }
      
      // Show/hide description panel based on selection
      showDescriptionPanel = selectedFiles.isNotEmpty;
    });
  }

  void _selectAllFiles() {
    // Save undo state
    _pushUndoState('select', {
      'previousSelection': Set<String>.from(selectedFiles),
    });
    
    setState(() {
      // Get all items (files and folders) in current directory
      if (selectedFiles.length == files.length) {
        // If all items are selected, deselect all
        selectedFiles.clear();
        showDescriptionPanel = false;
      } else {
        // Select all items (files and folders)
        selectedFiles.clear();
        for (final file in files) {
          selectedFiles.add(file.path);
        }
        showDescriptionPanel = selectedFiles.isNotEmpty;
      }
    });
  }

  void _moveAllSelectedFiles() async {
    if (selectedFiles.isEmpty) {
      ToastUtils.showWarning(context, message: 'No files selected');
      return;
    }

    // Show directory picker dialog
    final selectedDirectory = await _showDirectoryPickerDialog();
    
    if (selectedDirectory == null) {
      return; // User cancelled
    }

    // Show confirmation dialog
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        title: const Text(
          'Move Files',
          style: TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Move ${selectedFiles.length} file(s) to:',
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.folder, color: Color(0xFF0A84FF), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      selectedDirectory,
                      style: const TextStyle(color: Color(0xFF0A84FF), fontSize: 13),
                      maxLines: 2,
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
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Color(0xFF8E8E93)),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0A84FF),
              foregroundColor: Colors.white,
            ),
            child: const Text('Move'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    // Show progress dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: Color(0xFF0A84FF)),
            const SizedBox(height: 16),
            Text(
              'Moving ${selectedFiles.length} file(s)...',
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
      ),
    );

    // Move all files
    int successCount = 0;
    int failCount = 0;
    
    for (final filePath in selectedFiles.toList()) {
      try {
        final success = await FileManagerService.moveFile(filePath, selectedDirectory);
        if (success) {
          successCount++;
        } else {
          failCount++;
        }
      } catch (e) {
        failCount++;
      }
    }

    // Close progress dialog
    if (mounted) Navigator.pop(context);

    // Show result
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            failCount == 0
                ? 'Successfully moved $successCount file(s)'
                : 'Moved $successCount file(s), failed $failCount',
          ),
          backgroundColor: failCount == 0 ? Colors.green : Colors.orange,
        ),
      );
    }

    // Clear selection and reload
    _clearSelection();
    await _reloadCurrentDirectory();
  }

  Future<String?> _showDirectoryPickerDialog() async {
    String? selectedPath;
    
    await showDialog(
      context: context,
      builder: (context) => DirectoryPickerDialog(
        currentPath: FileManagerService.getCurrentDirectory(),
        onDirectorySelected: (path) {
          selectedPath = path;
        },
      ),
    );
    
    return selectedPath;
  }

  void _clearSelection() {
    setState(() {
      selectedFiles.clear();
      showDescriptionPanel = false;
      isOrganizing = false;
    });
  }

  void _startRealtimeRefresh() {
    // Start real-time refresh during organization
    setState(() {
      isOrganizing = true;
    });
    
    // Refresh every 10 seconds during organization
    _refreshTimer();
  }

  void _refreshTimer() async {
    if (!isOrganizing) return;
    
    // Refresh every 10 seconds during organization (reduced from 2 seconds)
    await Future.delayed(const Duration(seconds: 10));
    if (isOrganizing && mounted) {
      await _reloadCurrentDirectory();
      _refreshTimer(); // Continue refreshing
    }
  }

  void _stopRealtimeRefresh() {
    setState(() {
      isOrganizing = false;
    });
  }

  void _showSearch() {
    setState(() {
      showSearchOverlay = true;
    });
  }

  void _hideSearch() {
    setState(() {
      showSearchOverlay = false;
    });
  }

  void _navigateToSearchPath(String path) async {
    await _navigateToDirectory(path);
  }

  void _openSearchFile(String filePath) async {
    final file = files.firstWhere(
      (f) => f.path == filePath,
      orElse: () => FileItem(
        name: filePath.split(Platform.pathSeparator).last,
        icon: Icons.insert_drive_file,
        type: 'File',
        size: '0 B',
        dateModified: DateTime.now(),
        path: filePath,
      ),
    );
    
    await _showFileViewer(file);
  }

  void _openFastSearchFile(FileEntry result) async {
    // Navigate to parent directory
    await _navigateToDirectory(result.parentPath);
    
    // If it's a file, open viewer
    if (!result.isDirectory) {
      final file = files.firstWhere(
        (f) => f.path == result.path,
        orElse: () => FileItem(
          name: result.name,
          icon: Icons.insert_drive_file,
          type: 'File',
          size: result.formattedSize,
          dateModified: result.modified,
          path: result.path,
        ),
      );
      
      await _showFileViewer(file);
    }
  }

  // Clipboard Operations
  void _copyFiles() async {
    if (selectedFiles.isEmpty) {
      ToastUtils.showWarning(
        context,
        message: 'No files selected to copy',
      );
      return;
    }
    
    // Save undo state
    _pushUndoState('copy', {
      'previousClipboard': Set<String>.from(_clipboardFiles),
      'previousIsCut': _isCutOperation,
    });
    
    setState(() {
      _clipboardFiles = Set.from(selectedFiles);
      _isCutOperation = false;
    });
    
    // Also copy to Windows clipboard for external paste
    try {
      if (Platform.isWindows && selectedFiles.isNotEmpty) {
        // Build PowerShell command to copy multiple files
        final paths = selectedFiles.map((path) {
          final escapedPath = path.replaceAll('\\', '\\\\').replaceAll('"', '`"');
          return '"$escapedPath"';
        }).join(',');
        
        final psCommand = 'Set-Clipboard -Path @($paths)';
        
        final result = await Process.run(
          'powershell',
          ['-NoProfile', '-Command', psCommand],
          runInShell: false,
        );
        
        if (result.exitCode == 0) {
          ToastUtils.showSuccess(
            context,
            message: 'Copied ${_clipboardFiles.length} file(s) - Ready to paste anywhere!',
          );
        } else {
          // Fallback to internal clipboard only
          ToastUtils.showSuccess(
            context,
            message: 'Copied ${_clipboardFiles.length} file(s)',
          );
        }
      } else {
        ToastUtils.showSuccess(
          context,
          message: 'Copied ${_clipboardFiles.length} file(s)',
        );
      }
    } catch (e) {
      // If Windows clipboard fails, still show success for internal clipboard
      ToastUtils.showSuccess(
        context,
        message: 'Copied ${_clipboardFiles.length} file(s)',
      );
    }
  }

  void _cutFiles() {
    if (selectedFiles.isEmpty) {
      ToastUtils.showWarning(
        context,
        message: 'No files selected to cut',
      );
      return;
    }
    
    // Save undo state
    _pushUndoState('cut', {
      'previousClipboard': Set<String>.from(_clipboardFiles),
      'previousIsCut': _isCutOperation,
    });
    
    setState(() {
      _clipboardFiles = Set.from(selectedFiles);
      _isCutOperation = true;
    });
    
    ToastUtils.showInfo(
      context,
      message: 'Cut ${_clipboardFiles.length} file(s)',
    );
  }

  void _pasteFiles() async {
    if (_clipboardFiles.isEmpty) {
      ToastUtils.showWarning(
        context,
        message: 'Clipboard is empty',
      );
      return;
    }

    final targetDirectory = FileManagerService.getCurrentDirectory();
    
    // Progress tracking with ValueNotifier for real-time updates
    final progressNotifier = ValueNotifier<Map<String, dynamic>>({
      'operation': '',
      'total': 0,
      'processed': 0,
    });
    
    // Show progress dialog with ValueListenableBuilder for real-time updates
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => ValueListenableBuilder<Map<String, dynamic>>(
        valueListenable: progressNotifier,
        builder: (context, progress, child) {
          final operation = progress['operation'] as String;
          final total = progress['total'] as int;
          final processed = progress['processed'] as int;
          
          return AlertDialog(
            backgroundColor: const Color(0xFF2C2C2E),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: Color(0xFF0A84FF)),
                const SizedBox(height: 16),
                Text(
                  _isCutOperation 
                      ? 'Moving ${_clipboardFiles.length} item(s)...'
                      : 'Copying ${_clipboardFiles.length} item(s)...',
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
                if (total > 0) ...[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: total > 0 ? processed / total : 0,
                    backgroundColor: const Color(0xFF38383A),
                    color: const Color(0xFF0A84FF),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$processed / $total files',
                    style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 12),
                  ),
                ],
                if (operation.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: 250,
                    child: Text(
                      operation,
                      style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );

    int successCount = 0;
    int failCount = 0;
    
    // Helper function to update progress
    void updateProgress(String operation, int total, int processed) {
      progressNotifier.value = {
        'operation': operation,
        'total': total,
        'processed': processed,
      };
    }
    
    for (final filePath in _clipboardFiles.toList()) {
      try {
        final file = File(filePath);
        final directory = Directory(filePath);
        
        if (await file.exists()) {
          // Single file - paste directly to target directory
          final fileName = filePath.split(Platform.pathSeparator).last;
          String targetPath = '$targetDirectory${Platform.pathSeparator}$fileName';
          
          updateProgress('Copying $fileName...', 1, 0);
          
          // Check if file already exists and generate unique name
          targetPath = await _getUniqueFilePath(targetPath);
          
          if (_isCutOperation) {
            // Move file
            await file.rename(targetPath);
          } else {
            // Copy file
            await file.copy(targetPath);
          }
          updateProgress('Copied $fileName', 1, 1);
          successCount++;
        } else if (await directory.exists()) {
          // Folder - create folder first, then copy all contents inside it
          final dirName = filePath.split(Platform.pathSeparator).last;
          String targetFolderPath = '$targetDirectory${Platform.pathSeparator}$dirName';
          
          // Check if directory already exists and generate unique name
          targetFolderPath = await _getUniqueFolderPath(targetFolderPath);
          
          if (_isCutOperation) {
            // Move entire folder
            updateProgress('Moving folder $dirName...', 1, 0);
            await directory.rename(targetFolderPath);
            updateProgress('Moved folder $dirName', 1, 1);
          } else {
            // Copy folder: Create target folder first, then copy contents
            updateProgress('Creating folder $dirName...', 0, 0);
            final targetDir = Directory(targetFolderPath);
            await targetDir.create(recursive: true);
            
            // Count total files in source directory
            updateProgress('Analyzing folder $dirName...', 0, 0);
            final totalFiles = await _countFilesInDirectory(filePath);
            updateProgress('Copying contents of $dirName...', totalFiles, 0);
            
            // Copy all contents INTO the target folder (not extracting them)
            await _copyDirectoryContentsWithProgress(
              filePath, 
              targetFolderPath,
              totalFiles,
              (current, total, fileName) {
                updateProgress('Copying $fileName...', total, current);
              },
            );
          }
          successCount++;
        } else {
          failCount++;
        }
      } catch (e) {
        print('Paste error: $e');
        failCount++;
      }
    }

    // Close progress dialog
    progressNotifier.dispose();
    if (mounted) Navigator.pop(context);

    // Clear clipboard if cut operation
    if (_isCutOperation) {
      setState(() {
        _clipboardFiles.clear();
      });
    }

    // Show result
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            failCount == 0
                ? 'Successfully ${_isCutOperation ? "moved" : "copied"} $successCount item(s)'
                : '${_isCutOperation ? "Moved" : "Copied"} $successCount item(s), failed $failCount',
          ),
          backgroundColor: failCount == 0 ? Colors.green : Colors.orange,
        ),
      );
    }

    // Reload directory
    await _reloadCurrentDirectory();
  }

  /// Generate unique file path if file already exists
  Future<String> _getUniqueFilePath(String originalPath) async {
    final file = File(originalPath);
    if (!await file.exists()) {
      return originalPath;
    }
    
    final directory = originalPath.substring(0, originalPath.lastIndexOf(Platform.pathSeparator));
    final fullName = originalPath.split(Platform.pathSeparator).last;
    
    String nameWithoutExt;
    String extension;
    
    if (fullName.contains('.')) {
      final lastDot = fullName.lastIndexOf('.');
      nameWithoutExt = fullName.substring(0, lastDot);
      extension = fullName.substring(lastDot);
    } else {
      nameWithoutExt = fullName;
      extension = '';
    }
    
    int counter = 1;
    String newPath;
    
    do {
      newPath = '$directory${Platform.pathSeparator}$nameWithoutExt-$counter$extension';
      counter++;
    } while (await File(newPath).exists());
    
    return newPath;
  }

  /// Generate unique folder path if folder already exists
  Future<String> _getUniqueFolderPath(String originalPath) async {
    final dir = Directory(originalPath);
    if (!await dir.exists()) {
      return originalPath;
    }
    
    final parentPath = originalPath.substring(0, originalPath.lastIndexOf(Platform.pathSeparator));
    final folderName = originalPath.split(Platform.pathSeparator).last;
    
    int counter = 1;
    String newPath;
    
    do {
      newPath = '$parentPath${Platform.pathSeparator}$folderName-$counter';
      counter++;
    } while (await Directory(newPath).exists());
    
    return newPath;
  }

  /// Count total files in directory (recursive)
  Future<int> _countFilesInDirectory(String dirPath) async {
    int count = 0;
    try {
      final dir = Directory(dirPath);
      await for (final entity in dir.list(recursive: true)) {
        if (entity is File) {
          count++;
        }
      }
    } catch (e) {
      print('Error counting files: $e');
    }
    return count;
  }

  /// Copy directory contents with progress (keeps folder structure intact)
  Future<void> _copyDirectoryContentsWithProgress(
    String sourcePath, 
    String targetPath,
    int totalFiles,
    Function(int current, int total, String fileName) onProgress,
  ) async {
    int processedFiles = 0;
    
    // Copy all contents recursively, maintaining folder structure
    await _copyDirectoryRecursiveInternal(
      sourcePath, 
      targetPath, 
      totalFiles,
      processedFiles,
      onProgress,
    );
  }

  /// Helper function for recursive directory copy (internal use)
  Future<int> _copyDirectoryRecursiveInternal(
    String sourcePath,
    String targetPath,
    int totalFiles,
    int processedFiles,
    Function(int current, int total, String fileName) onProgress,
  ) async {
    final sourceDir = Directory(sourcePath);
    final targetDir = Directory(targetPath);
    
    // Ensure target directory exists
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }
    
    // Copy all contents (files and subdirectories)
    await for (final entity in sourceDir.list(recursive: false)) {
      final name = entity.path.split(Platform.pathSeparator).last;
      final newPath = '$targetPath${Platform.pathSeparator}$name';
      
      if (entity is File) {
        // Copy file
        await entity.copy(newPath);
        processedFiles++;
        onProgress(processedFiles, totalFiles, name);
      } else if (entity is Directory) {
        // Recursively copy subdirectory
        processedFiles = await _copyDirectoryRecursiveInternal(
          entity.path,
          newPath,
          totalFiles,
          processedFiles,
          onProgress,
        );
      }
    }
    
    return processedFiles;
  }

  /// Recursively copy directory with progress callback (DEPRECATED - use _copyDirectoryContentsWithProgress)
  Future<void> _copyDirectoryWithProgress(
    String sourcePath, 
    String targetPath,
    Function(int current, int total, String fileName) onProgress,
  ) async {
    final sourceDir = Directory(sourcePath);
    final targetDir = Directory(targetPath);
    
    // Create target directory
    await targetDir.create(recursive: true);
    
    // Count total files first
    final totalFiles = await _countFilesInDirectory(sourcePath);
    int processedFiles = 0;
    
    // Copy all contents recursively
    await _copyDirectoryRecursiveInternal(
      sourcePath, 
      targetPath, 
      totalFiles,
      processedFiles,
      onProgress,
    );
  }

  /// Recursively copy directory (simple version without progress)
  Future<void> _copyDirectory(String sourcePath, String targetPath) async {
    final sourceDir = Directory(sourcePath);
    final targetDir = Directory(targetPath);
    
    // Create target directory
    await targetDir.create(recursive: true);
    
    // Copy all contents
    await for (final entity in sourceDir.list(recursive: false)) {
      final name = entity.path.split(Platform.pathSeparator).last;
      final newPath = '$targetPath${Platform.pathSeparator}$name';
      
      if (entity is File) {
        await entity.copy(newPath);
      } else if (entity is Directory) {
        await _copyDirectory(entity.path, newPath);
      }
    }
  }

  void _deleteSelectedFiles() async {
    if (selectedFiles.isEmpty) {
      ToastUtils.showWarning(context, message: 'No files selected to delete');
      return;
    }

    // Show confirmation dialog
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        title: const Text(
          'Delete Files',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Are you sure you want to delete ${selectedFiles.length} file(s)?\n\nThis action cannot be undone.',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF8E8E93))),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    // Show progress dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: Color(0xFF0A84FF)),
            const SizedBox(height: 16),
            Text(
              'Deleting ${selectedFiles.length} file(s)...',
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
      ),
    );

    int successCount = 0;
    int failCount = 0;
    
    for (final filePath in selectedFiles.toList()) {
      try {
        final file = File(filePath);
        final directory = Directory(filePath);
        
        if (await file.exists()) {
          await file.delete();
          successCount++;
        } else if (await directory.exists()) {
          await directory.delete(recursive: true);
          successCount++;
        } else {
          failCount++;
        }
      } catch (e) {
        failCount++;
      }
    }

    // Close progress dialog
    if (mounted) Navigator.pop(context);

    // Clear selection
    _clearSelection();

    // Show result
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            failCount == 0
                ? 'Successfully deleted $successCount file(s)'
                : 'Deleted $successCount file(s), failed $failCount',
          ),
          backgroundColor: failCount == 0 ? Colors.green : Colors.orange,
        ),
      );
    }

    // Reload directory
    await _reloadCurrentDirectory();
  }

  void _renameSelectedFile() async {
    if (selectedFiles.isEmpty) {
      ToastUtils.showWarning(context, message: 'Please select a file to rename');
      return;
    }

    if (selectedFiles.length > 1) {
      ToastUtils.showWarning(context, message: 'Please select only one file to rename');
      return;
    }

    // Get the selected file
    final filePath = selectedFiles.first;
    final file = files.firstWhere((f) => f.path == filePath);
    
    await _showRenameDialog(file);
  }

  void _refreshDirectory() async {
    // Clear all states when refreshing
    setState(() {
      selectedFiles.clear();
      showDescriptionPanel = false;
      _clipboardFiles.clear();
      _isCutOperation = false;
      isOrganizing = false;
    });
    
    // Reload directory
    await _reloadCurrentDirectory();
    
    ToastUtils.showSuccess(
      context,
      message: 'Directory refreshed',
    );
  }

  void _deleteSingleFile(FileItem file) async {
    // Show confirmation dialog
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        title: Text(
          'Delete ${file.type}',
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          'Are you sure you want to delete "${file.name}"?\n\nThis action cannot be undone.',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF8E8E93))),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final fileObj = File(file.path);
      final directory = Directory(file.path);
      
      if (await fileObj.exists()) {
        await fileObj.delete();
      } else if (await directory.exists()) {
        await directory.delete(recursive: true);
      }

      if (mounted) {
        ToastUtils.showSuccess(context, message: 'Successfully deleted');
      }

      await _reloadCurrentDirectory();
    } catch (e) {
      if (mounted) {
        ToastUtils.showError(context, message: 'Failed to delete: ${e.toString()}');
      }
    }
  }

  void _copySingleFile(FileItem file) async {
    // Save undo state
    _pushUndoState('copy', {
      'previousClipboard': Set<String>.from(_clipboardFiles),
      'previousIsCut': _isCutOperation,
    });
    
    setState(() {
      // If switching from cut to copy, clear clipboard first
      if (_isCutOperation && _clipboardFiles.isNotEmpty) {
        _clipboardFiles.clear();
      }
      
      // Add to clipboard instead of replacing
      _clipboardFiles.add(file.path);
      _isCutOperation = false;
    });
    
    // Also copy to Windows clipboard for external paste
    try {
      if (Platform.isWindows) {
        final escapedPath = file.path.replaceAll('\\', '\\\\').replaceAll('"', '`"');
        final psCommand = 'Set-Clipboard -Path @("$escapedPath")';
        
        final result = await Process.run(
          'powershell',
          ['-NoProfile', '-Command', psCommand],
          runInShell: false,
        );
        
        if (result.exitCode == 0) {
          ToastUtils.showSuccess(
            context,
            message: 'Copied (${_clipboardFiles.length} ${_clipboardFiles.length == 1 ? 'item' : 'items'}) - Ready to paste anywhere!',
          );
        } else {
          ToastUtils.showSuccess(
            context,
            message: 'Copied (${_clipboardFiles.length} ${_clipboardFiles.length == 1 ? 'item' : 'items'})',
          );
        }
      } else {
        ToastUtils.showSuccess(
          context,
          message: 'Copied (${_clipboardFiles.length} ${_clipboardFiles.length == 1 ? 'item' : 'items'})',
        );
      }
    } catch (e) {
      ToastUtils.showSuccess(
        context,
        message: 'Copied (${_clipboardFiles.length} ${_clipboardFiles.length == 1 ? 'item' : 'items'})',
      );
    }
  }

  void _cutSingleFile(FileItem file) {
    // Save undo state
    _pushUndoState('cut', {
      'previousClipboard': Set<String>.from(_clipboardFiles),
      'previousIsCut': _isCutOperation,
    });
    
    setState(() {
      // If switching from copy to cut, clear clipboard first
      if (!_isCutOperation && _clipboardFiles.isNotEmpty) {
        _clipboardFiles.clear();
      }
      
      // Add to clipboard instead of replacing
      _clipboardFiles.add(file.path);
      _isCutOperation = true;
    });
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Cut (${_clipboardFiles.length} ${_clipboardFiles.length == 1 ? 'item' : 'items'})'),
        backgroundColor: Colors.blue,
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _zipFolder(FileItem folder) async {
    if (folder.type != 'Folder') return;

    print('=== ZIP FOLDER START ===');
    print('Folder: ${folder.name}');
    print('Path: ${folder.path}');

    // Show progress dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: Color(0xFF0A84FF)),
            const SizedBox(height: 20),
            const Text(
              'Zipping Folder...',
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              folder.name,
              style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );

    try {
      final folderPath = folder.path;
      
      // Check if folder exists
      final dir = Directory(folderPath);
      if (!await dir.exists()) {
        throw Exception('Folder not found: $folderPath');
      }
      
      print('Folder exists: ✓');
      
      // Check if output path already exists
      String baseOutputPath = '$folderPath.zip';
      String outputPath = baseOutputPath;
      int counter = 2;
      
      while (await File(outputPath).exists()) {
        outputPath = '${folderPath}-$counter.zip';
        counter++;
      }
      
      if (outputPath != baseOutputPath) {
        print('ZIP file already exists, using: $outputPath');
      }

      print('Starting zip operation...');
      print('Source: $folderPath');
      print('Output: $outputPath');

      // Perform zip operation
      final result = await ZipService.zipFolder(
        sourcePath: folderPath,
        outputPath: outputPath,
        onProgress: (progress) {
          print('Zip progress: ${(progress * 100).toStringAsFixed(1)}%');
        },
      );

      print('Zip result: $result');

      // Close progress dialog
      if (mounted) {
        Navigator.pop(context);
      }

      if (result != null) {
        // Success
        print('✓ Zip completed successfully');
        if (mounted) {
          final zipFileName = outputPath.split(Platform.pathSeparator).last;
          ToastUtils.showSuccess(
            context,
            message: outputPath != baseOutputPath
                ? 'Zipped to: $zipFileName'
                : 'Folder zipped successfully!',
          );
          
          // Refresh directory to show the new zip file
          _refreshDirectory();
        }
      } else {
        throw Exception('Zip operation returned null');
      }
    } catch (e) {
      print('✗ Error zipping folder: $e');
      print('Stack trace: ${StackTrace.current}');
      
      // Close progress dialog
      if (mounted) {
        Navigator.pop(context);
      }
      
      // Show error
      if (mounted) {
        ToastUtils.showError(
          context,
          message: 'Failed to zip folder: ${e.toString()}',
        );
      }
    }
    
    print('=== ZIP FOLDER END ===');
  }

  void _extractZip(FileItem zipFile) async {
    if (!zipFile.name.toLowerCase().endsWith('.zip')) return;

    // Show progress dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: Color(0xFF0A84FF)),
            const SizedBox(height: 20),
            const Text(
              'Extracting ZIP...',
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              zipFile.name,
              style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );

    try {
      final zipPath = zipFile.path;
      
      // Generate output directory name (remove .zip extension)
      String baseOutputDir = zipPath.substring(0, zipPath.length - 4);
      String outputDir = baseOutputDir;
      
      // Check if folder already exists, add suffix if needed
      int counter = 2;
      while (await Directory(outputDir).exists()) {
        outputDir = '$baseOutputDir-$counter';
        counter++;
      }

      print('Starting unzip operation for: $zipPath');
      print('Output directory: $outputDir');
      
      if (outputDir != baseOutputDir) {
        print('Folder already exists, using: $outputDir');
      }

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
        // Success
        if (mounted) {
          final folderName = outputDir.split(Platform.pathSeparator).last;
          ToastUtils.showSuccess(
            context,
            message: outputDir != baseOutputDir 
                ? 'ZIP extracted to: $folderName'
                : 'ZIP extracted successfully!',
          );
          
          // Refresh directory to show the extracted folder
          _refreshDirectory();
        }
      } else {
        throw Exception('Unzip operation returned null');
      }
    } catch (e) {
      print('Error extracting ZIP: $e');
      
      // Close progress dialog
      if (mounted) {
        Navigator.pop(context);
      }
      
      // Show error
      if (mounted) {
        ToastUtils.showError(
          context,
          message: 'Failed to extract ZIP: ${e.toString()}',
        );
      }
    }
  }

  void _pasteIntoFolder(String targetFolderPath) async {
    if (_clipboardFiles.isEmpty) {
      ToastUtils.showWarning(context, message: 'Clipboard is empty');
      return;
    }

    // Show progress dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: Color(0xFF0A84FF)),
            const SizedBox(height: 16),
            Text(
              _isCutOperation 
                  ? 'Moving ${_clipboardFiles.length} file(s)...'
                  : 'Copying ${_clipboardFiles.length} file(s)...',
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
      ),
    );

    int successCount = 0;
    int failCount = 0;
    
    for (final filePath in _clipboardFiles.toList()) {
      try {
        final file = File(filePath);
        final directory = Directory(filePath);
        
        if (await file.exists()) {
          final fileName = filePath.split(Platform.pathSeparator).last;
          final targetPath = '$targetFolderPath${Platform.pathSeparator}$fileName';
          
          if (_isCutOperation) {
            // Move file
            await file.rename(targetPath);
          } else {
            // Copy file
            await file.copy(targetPath);
          }
          successCount++;
        } else if (await directory.exists()) {
          // Handle directory copy/move
          final dirName = filePath.split(Platform.pathSeparator).last;
          final targetPath = '$targetFolderPath${Platform.pathSeparator}$dirName';
          
          if (_isCutOperation) {
            await directory.rename(targetPath);
            successCount++;
          } else {
            // Recursive copy would be needed here
            failCount++;
          }
        } else {
          failCount++;
        }
      } catch (e) {
        failCount++;
      }
    }

    // Close progress dialog
    if (mounted) Navigator.pop(context);

    // Clear clipboard if cut operation
    if (_isCutOperation) {
      setState(() {
        _clipboardFiles.clear();
      });
    }

    // Show result
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            failCount == 0
                ? 'Successfully ${_isCutOperation ? "moved" : "copied"} $successCount file(s)'
                : '${_isCutOperation ? "Moved" : "Copied"} $successCount file(s), failed $failCount',
          ),
          backgroundColor: failCount == 0 ? Colors.green : Colors.orange,
        ),
      );
    }

    // Reload directory
    await _reloadCurrentDirectory();
  }


  void _handleFileDrop(String draggedFilePath, String targetFolderPath) async {
    // Check if dragged file is in selected files
    List<String> filesToMove = [];
    
    if (selectedFiles.contains(draggedFilePath) && selectedFiles.isNotEmpty) {
      // Move all selected files
      filesToMove = selectedFiles.toList();
    } else {
      // Move only the dragged file
      filesToMove = [draggedFilePath];
    }
    
    // Show progress dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: Color(0xFF0A84FF)),
            const SizedBox(height: 16),
            Text(
              'Moving ${filesToMove.length} file(s)...',
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
      ),
    );

    int successCount = 0;
    int failCount = 0;
    
    for (final filePath in filesToMove) {
      try {
        final success = await FileManagerService.moveFile(filePath, targetFolderPath);
        if (success) {
          successCount++;
        } else {
          failCount++;
        }
      } catch (e) {
        failCount++;
      }
    }
    
    // Close progress dialog
    if (mounted) Navigator.pop(context);

    // Clear selection after move
    _clearSelection();

    // Show result
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            failCount == 0
                ? 'Successfully moved $successCount file(s)'
                : 'Moved $successCount file(s), failed $failCount',
          ),
          backgroundColor: failCount == 0 ? Colors.green : Colors.orange,
          duration: const Duration(seconds: 2),
        ),
      );
    }
    
    // Reload directory
    await _reloadCurrentDirectory();
  }

  Widget _buildCurrentScreen() {
    switch (activeScreen) {
      case 'settings':
        return const SettingsScreen();
      case 'user':
        return const UserScreen();
      case 'indexed_files':
        return const DatabaseViewerScreen();
      case 'files':
      default:
        return _buildFileManagerScreen();
    }
  }

  Widget _buildFileManagerScreen() {
    return Column(
      children: [
        // Top Toolbar
        TopToolbar(
          selectedViewIndex: selectedViewIndex,
          currentPath: FileManagerService.currentPath,
          canGoBack: FileManagerService.canGoBack,
          canGoForward: FileManagerService.canGoForward,
          selectedFilesCount: selectedFiles.length,
          onViewChanged: (index) {
            setState(() {
              selectedViewIndex = index;
            });
          },
          onNavigateBack: _navigateBack,
          onNavigateForward: _navigateForward,
          onNavigateToPathIndex: _navigateToPathIndex,
          onReload: _refreshDirectory,
          onNewFolder: _showNewFolderDialog,
          onSelectAll: _selectAllFiles,
          onMoveAll: _moveAllSelectedFiles,
          onSearch: _showSearch,
        ),
        // File Content
        Expanded(
          child: Container(
            color: const Color(0xFF1E1E1E),
            child: Row(
              children: [
                // Main file area
                Expanded(
                  child: isLoading
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF0A84FF),
                          ),
                        )
                      : selectedViewIndex == 0 
                          ? FileGridView(
                              files: files,
                              selectedFiles: selectedFiles,
                              clipboardFiles: _clipboardFiles,
                              isCutOperation: _isCutOperation,
                              onFileDoubleClick: (file) {
                                if (file.type == 'Folder') {
                                  _navigateToDirectory(file.path);
                                }
                              },
                              onFileView: _showFileViewer,
                              onFileRename: _showRenameDialog,
                              onFileMove: _showMoveDialog,
                              onFileProperties: _showPropertiesDialog,
                              onFileToggleSelection: _toggleFileSelection,
                              onFileDelete: _deleteSingleFile,
                              onFileCopy: _copySingleFile,
                              onFileCut: _cutSingleFile,
                              onFileZip: _zipFolder,
                              onFileExtract: _extractZip,
                              onPasteIntoFolder: _pasteIntoFolder,
                              onNewFolder: _showNewFolderDialog,
                              onSelectAll: _selectAllFiles,
                              onPaste: _pasteFiles,
                              onRefresh: _refreshDirectory,
                            )
                          : FileListView(
                              files: files,
                              selectedFiles: selectedFiles,
                              clipboardFiles: _clipboardFiles,
                              isCutOperation: _isCutOperation,
                              onFileDoubleClick: (file) {
                                if (file.type == 'Folder') {
                                  _navigateToDirectory(file.path);
                                }
                              },
                              onFileView: _showFileViewer,
                              onFileRename: _showRenameDialog,
                              onFileMove: _showMoveDialog,
                              onFileProperties: _showPropertiesDialog,
                              onFileToggleSelection: _toggleFileSelection,
                              onFileDelete: _deleteSingleFile,
                              onFileCopy: _copySingleFile,
                              onFileCut: _cutSingleFile,
                              onFileZip: _zipFolder,
                              onFileExtract: _extractZip,
                              onPasteIntoFolder: _pasteIntoFolder,
                              onNewFolder: _showNewFolderDialog,
                              onSelectAll: _selectAllFiles,
                              onPaste: _pasteFiles,
                              onRefresh: _refreshDirectory,
                            ),
                ),
                
                // Description panel
                if (showDescriptionPanel)
                  DescriptionPanel(
                    selectedFiles: selectedFiles,
                    onStartOrganizing: _startRealtimeRefresh,
                    onClose: () {
                      _clearSelection();
                      _stopRealtimeRefresh();
                      // Final refresh after organization
                      _reloadCurrentDirectory();
                    },
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent) {
          // Ctrl+F to open search (only on files screen)
          if (event.logicalKey == LogicalKeyboardKey.keyF && 
              HardwareKeyboard.instance.isControlPressed &&
              activeScreen == 'files') {
            if (!showSearchOverlay) {
              _showSearch();
            }
            return KeyEventResult.handled;
          }
          
          // Escape to close search or clear selection (only on files screen)
          if (event.logicalKey == LogicalKeyboardKey.escape &&
              activeScreen == 'files') {
            if (showSearchOverlay) {
              _hideSearch();
              return KeyEventResult.handled;
            } else if (selectedFiles.isNotEmpty) {
              _clearSelection();
              return KeyEventResult.handled;
            }
          }
          
          // Only handle file-related shortcuts when on files screen
          if (activeScreen != 'files') {
            return KeyEventResult.ignored;
          }
          
          // Don't handle other shortcuts when search overlay is open
          if (showSearchOverlay) {
            return KeyEventResult.ignored;
          }
          
          // Ctrl+A to select all files
          if (event.logicalKey == LogicalKeyboardKey.keyA && 
              HardwareKeyboard.instance.isControlPressed) {
            _selectAllFiles();
            return KeyEventResult.handled;
          }
          
          // Ctrl+Z to undo
          if (event.logicalKey == LogicalKeyboardKey.keyZ && 
              HardwareKeyboard.instance.isControlPressed) {
            _performUndo();
            return KeyEventResult.handled;
          }
          
          // Ctrl+C to copy files
          if (event.logicalKey == LogicalKeyboardKey.keyC && 
              HardwareKeyboard.instance.isControlPressed) {
            _copyFiles();
            return KeyEventResult.handled;
          }
          
          // Ctrl+X to cut files
          if (event.logicalKey == LogicalKeyboardKey.keyX && 
              HardwareKeyboard.instance.isControlPressed) {
            _cutFiles();
            return KeyEventResult.handled;
          }
          
          // Ctrl+V to paste files
          if (event.logicalKey == LogicalKeyboardKey.keyV && 
              HardwareKeyboard.instance.isControlPressed) {
            _pasteFiles();
            return KeyEventResult.handled;
          }
          
          // Delete key to delete files
          if (event.logicalKey == LogicalKeyboardKey.delete) {
            _deleteSelectedFiles();
            return KeyEventResult.handled;
          }
          
          // F2 to rename file
          if (event.logicalKey == LogicalKeyboardKey.f2) {
            _renameSelectedFile();
            return KeyEventResult.handled;
          }
          
          // F5 to refresh directory
          if (event.logicalKey == LogicalKeyboardKey.f5) {
            _refreshDirectory();
            return KeyEventResult.handled;
          }
          
          // Backspace to go back - ONLY disable if TextField is focused
          if (event.logicalKey == LogicalKeyboardKey.backspace) {
            // Check if any TextField is currently focused
            final FocusScopeNode currentFocus = FocusScope.of(context);
            final bool hasTextFieldFocus = currentFocus.focusedChild != null;
            
            // If TextField has focus, ignore backspace (let TextField handle it)
            if (hasTextFieldFocus) {
              return KeyEventResult.ignored;
            }
            
            // Otherwise, navigate back
            if (FileManagerService.canGoBack) {
              _navigateBack();
            }
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
      child: Scaffold(
        body: Stack(
          children: [
            Row(
              children: [
                // Sidebar
                Sidebar(
                  onNavigateToPath: (path) {
                    setState(() {
                      activeScreen = 'files';
                    });
                    _navigateToDirectory(path);
                  },
                  onNavigateToScreen: _navigateToScreen,
                  currentPath: FileManagerService.currentDirectory?.path,
                  activeScreen: activeScreen,
                ),
                // Main Content
                Expanded(
                  child: _buildCurrentScreen(),
                ),
              ],
            ),
            
            // Search overlay - Use Fast Search if enabled, otherwise standard
            if (showSearchOverlay)
              _fastSearchEnabled
                  ? FastSearchWidget(
                      onClose: _hideSearch,
                      onFileSelected: _openFastSearchFile,
                    )
                  : SearchOverlay(
                      onClose: _hideSearch,
                      onNavigateToPath: _navigateToSearchPath,
                      onOpenFile: _openSearchFile,
                    ),
          ],
        ),
      ),
    );
  }
}