import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/file_item.dart';
import '../utils/file_utils.dart';
import '../services/file_manager_service.dart';

class FileGridView extends StatelessWidget {
  final List<FileItem> files;
  final Function(FileItem)? onFileDoubleClick;
  final Function(FileItem)? onFileRightClick;
  final Function(FileItem)? onFileRename;
  final Function(FileItem)? onFileMove;
  final Function(FileItem)? onFileView;
  final Function(FileItem)? onFileProperties;
  final Function(FileItem)? onFileToggleSelection;
  final Function(FileItem)? onFileDelete;
  final Function(FileItem)? onFileCopy;
  final Function(FileItem)? onFileCut;
  final Function(FileItem)? onFileZip;
  final Function(FileItem)? onFileExtract;
  final Function(String)? onPasteIntoFolder;
  final Set<String> selectedFiles;
  final Set<String> clipboardFiles;
  final bool isCutOperation;
  final VoidCallback? onNewFolder;
  final VoidCallback? onSelectAll;
  final VoidCallback? onPaste;
  final VoidCallback? onRefresh;

  const FileGridView({
    super.key,
    required this.files,
    this.onFileDoubleClick,
    this.onFileRightClick,
    this.onFileRename,
    this.onFileMove,
    this.onFileView,
    this.onFileProperties,
    this.onFileToggleSelection,
    this.onFileDelete,
    this.onFileCopy,
    this.onFileCut,
    this.onFileZip,
    this.onFileExtract,
    this.onPasteIntoFolder,
    this.selectedFiles = const {},
    this.clipboardFiles = const {},
    this.isCutOperation = false,
    this.onNewFolder,
    this.onSelectAll,
    this.onPaste,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onSecondaryTapDown: (details) {
        _showContextMenu(context, details.globalPosition);
      },
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 6,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 0.8,
        ),
        itemCount: files.length,
        itemBuilder: (context, index) {
          final file = files[index];
          return _buildGridItem(file);
        },
      ),
    );
  }

  void _showContextMenu(BuildContext context, Offset position) {
    final RenderBox overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    
    showMenu(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(position.dx, position.dy, 0, 0),
        Rect.fromLTWH(0, 0, overlay.size.width, overlay.size.height),
      ),
      items: <PopupMenuEntry>[
        PopupMenuItem(
          child: Row(
            children: [
              Icon(Icons.create_new_folder, size: 18, color: Color(0xFF8E8E93)),
              SizedBox(width: 12),
              Text('New Folder', style: TextStyle(fontSize: 14)),
            ],
          ),
          onTap: () {
            Future.delayed(Duration.zero, () => onNewFolder?.call());
          },
        ),
        PopupMenuDivider(),
        PopupMenuItem(
          child: Row(
            children: [
              Icon(
                selectedFiles.isEmpty ? Icons.select_all : Icons.deselect,
                size: 18,
                color: Color(0xFF8E8E93),
              ),
              SizedBox(width: 12),
              Text(
                selectedFiles.isEmpty ? 'Select All Files' : 'Deselect All',
                style: TextStyle(fontSize: 14),
              ),
            ],
          ),
          onTap: () {
            Future.delayed(Duration.zero, () => onSelectAll?.call());
          },
        ),
        PopupMenuDivider(),
        PopupMenuItem(
          child: Row(
            children: [
              Icon(Icons.content_paste, size: 18, color: Color(0xFF8E8E93)),
              SizedBox(width: 12),
              Text('Paste', style: TextStyle(fontSize: 14)),
            ],
          ),
          onTap: () {
            Future.delayed(Duration.zero, () => onPaste?.call());
          },
        ),
        PopupMenuDivider(),
        PopupMenuItem(
          child: Row(
            children: [
              Icon(Icons.refresh, size: 18, color: Color(0xFF8E8E93)),
              SizedBox(width: 12),
              Text('Refresh', style: TextStyle(fontSize: 14)),
            ],
          ),
          onTap: () {
            Future.delayed(Duration.zero, () => onRefresh?.call());
          },
        ),
      ],
      color: const Color(0xFF2C2C2E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: Color(0xFF38383A)),
      ),
    );
  }

  Widget _buildGridItem(FileItem file) {
    final isSelected = selectedFiles.contains(file.path);
    final isInClipboard = clipboardFiles.contains(file.path);
    
    return _FileGridItem(
      file: file,
      isSelected: isSelected,
      isInClipboard: isInClipboard,
      isCutOperation: isCutOperation,
      onDoubleClick: () {
        if (file.type == 'Folder') {
          onFileDoubleClick?.call(file);
        } else {
          onFileView?.call(file);
        }
      },
      onRename: () => onFileRename?.call(file),
      onMove: () => onFileMove?.call(file),
      onProperties: () => onFileProperties?.call(file),
      onToggleSelection: () => onFileToggleSelection?.call(file),
      onDelete: () => onFileDelete?.call(file),
      onCopy: () => onFileCopy?.call(file),
      onCut: () => onFileCut?.call(file),
      onZip: file.type == 'Folder' ? () => onFileZip?.call(file) : null,
      onExtract: file.name.toLowerCase().endsWith('.zip') ? () => onFileExtract?.call(file) : null,
      onPasteIntoFolder: file.type == 'Folder' 
          ? () => onPasteIntoFolder?.call(file.path)
          : null,
    );
  }
}

class _FileGridItem extends StatefulWidget {
  final FileItem file;
  final bool isSelected;
  final bool isInClipboard;
  final bool isCutOperation;
  final VoidCallback? onDoubleClick;
  final VoidCallback? onRename;
  final VoidCallback? onMove;
  final VoidCallback? onProperties;
  final VoidCallback? onToggleSelection;
  final VoidCallback? onDelete;
  final VoidCallback? onCopy;
  final VoidCallback? onCut;
  final VoidCallback? onZip;
  final VoidCallback? onExtract;
  final VoidCallback? onPasteIntoFolder;

  const _FileGridItem({
    required this.file,
    this.isSelected = false,
    this.isInClipboard = false,
    this.isCutOperation = false,
    this.onDoubleClick,
    this.onRename,
    this.onMove,
    this.onProperties,
    this.onToggleSelection,
    this.onDelete,
    this.onCopy,
    this.onCut,
    this.onZip,
    this.onExtract,
    this.onPasteIntoFolder,
  });

  @override
  State<_FileGridItem> createState() => _FileGridItemState();
}

class _FileGridItemState extends State<_FileGridItem> {
  bool _isHovered = false;
  OverlayEntry? _overlayEntry;
  final LayerLink _layerLink = LayerLink();
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _removeOverlay();
    _focusNode.dispose();
    super.dispose();
  }

  Widget _buildItemContent() {
    return Focus(
      focusNode: _focusNode,
      onKeyEvent: (node, event) {
        if (_isHovered && event is KeyDownEvent) {
          // Auto-copy on Ctrl+C when hovered
          if (event.logicalKey == LogicalKeyboardKey.keyC && 
              HardwareKeyboard.instance.isControlPressed) {
            widget.onCopy?.call();
            return KeyEventResult.handled;
          }
          
          // Auto-cut on Ctrl+X when hovered
          if (event.logicalKey == LogicalKeyboardKey.keyX && 
              HardwareKeyboard.instance.isControlPressed) {
            widget.onCut?.call();
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        onSecondaryTapDown: (details) {
          _showFileContextMenu(context, details.globalPosition);
        },
        child: MouseRegion(
          onEnter: (_) {
            setState(() => _isHovered = true);
            _focusNode.requestFocus();
          },
          onExit: (_) {
            Future.delayed(const Duration(milliseconds: 100), () {
              if (mounted && _overlayEntry == null) {
                setState(() => _isHovered = false);
              }
            });
          },
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(5),
            child: InkWell(
              borderRadius: BorderRadius.circular(5),
              onTap: widget.onDoubleClick,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  border: widget.isSelected 
                      ? Border.all(color: const Color(0xFF0A84FF), width: 2)
                      : widget.isInClipboard && widget.isCutOperation
                          ? Border.all(color: const Color(0xFFFF9500), width: 2, style: BorderStyle.solid)
                          : widget.isInClipboard
                              ? Border.all(color: const Color(0xFF30D158), width: 2)
                              : null,
                  color: widget.isSelected 
                      ? const Color(0xFF0A84FF).withOpacity(0.1)
                      : null,
                ),
                child: Opacity(
                  opacity: widget.isInClipboard && widget.isCutOperation ? 0.5 : 1.0,
                  child: Stack(
                    children: [
                      Column(
                        children: [
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF2C2C2E),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Center(
                                child: Icon(
                                  widget.file.icon,
                                  size: 32,
                                  color: FileUtils.getFileIconColor(widget.file.type),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.file.name,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFFFFFFF),
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                      
                      // Clipboard indicator badge
                      if (widget.isInClipboard)
                        Positioned(
                          top: 4,
                          left: 4,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: widget.isCutOperation 
                                  ? const Color(0xFFFF9500)
                                  : const Color(0xFF30D158),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Icon(
                              widget.isCutOperation ? Icons.content_cut : Icons.content_copy,
                              size: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      
                      // Checkbox for files only (not folders)
                      if (widget.file.type != 'Folder' && !widget.isInClipboard && (_isHovered || widget.isSelected))
                        Positioned(
                          top: 4,
                          left: 4,
                          child: GestureDetector(
                            onTap: widget.onToggleSelection,
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: widget.isSelected 
                                    ? const Color(0xFF0A84FF)
                                    : const Color(0xFF2C2C2E).withOpacity(0.9),
                                borderRadius: BorderRadius.circular(3),
                                border: Border.all(
                                  color: widget.isSelected 
                                      ? const Color(0xFF0A84FF)
                                      : const Color(0xFF8E8E93),
                                  width: 1,
                                ),
                              ),
                              child: widget.isSelected
                                  ? const Icon(
                                      Icons.check,
                                      size: 14,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      
                      // Metadata indicator
                      Positioned(
                        top: 4,
                        right: widget.file.type != 'Folder' && !widget.isInClipboard && (_isHovered || widget.isSelected) ? 28 : 4,
                        child: FutureBuilder<bool>(
                          future: widget.file.type != 'Folder' 
                              ? FileManagerService.hasFileMetadata(widget.file.path)
                              : Future.value(false),
                          builder: (context, snapshot) {
                            if (snapshot.data == true) {
                              return Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0A84FF).withOpacity(0.9),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: const Icon(
                                  Icons.auto_fix_high,
                                  size: 12,
                                  color: Colors.white,
                                ),
                              );
                            }
                            return const SizedBox.shrink();
                          },
                        ),
                      ),
                      
                      // Three dots menu
                      if (_isHovered)
                        Positioned(
                          top: 4,
                          right: 4,
                          child: CompositedTransformTarget(
                            link: _layerLink,
                            child: MouseRegion(
                              onEnter: (_) => setState(() => _isHovered = true),
                              child: Material(
                                color: const Color(0xFF2C2C2E).withOpacity(0.9),
                                borderRadius: BorderRadius.circular(5),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(5),
                                  onTap: _showContextMenu,
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    child: const Icon(
                                      Icons.more_horiz,
                                      size: 16,
                                      color: Color(0xFFFFFFFF),
                                    ),
                                  ),
                                ),
                              ),
                            ),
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

  @override
  Widget build(BuildContext context) {
    return _buildItemContent();
  }

  void _showFileContextMenu(BuildContext context, Offset position) {
    final RenderBox overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    
    showMenu(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(position.dx, position.dy, 0, 0),
        Rect.fromLTWH(0, 0, overlay.size.width, overlay.size.height),
      ),
      items: <PopupMenuEntry>[
        if (widget.file.type != 'Folder')
          PopupMenuItem(
            child: Row(
              children: [
                Icon(Icons.check_circle, size: 18, color: Color(0xFF8E8E93)),
                SizedBox(width: 12),
                Text('Select', style: TextStyle(fontSize: 14)),
              ],
            ),
            onTap: () {
              Future.delayed(Duration.zero, () => widget.onToggleSelection?.call());
            },
          ),
        if (widget.file.type != 'Folder')
          PopupMenuDivider(),
        PopupMenuItem(
          child: Row(
            children: [
              Icon(Icons.content_copy, size: 18, color: Color(0xFF8E8E93)),
              SizedBox(width: 12),
              Text('Copy', style: TextStyle(fontSize: 14)),
            ],
          ),
          onTap: () {
            Future.delayed(Duration.zero, () => widget.onCopy?.call());
          },
        ),
        PopupMenuDivider(),
        PopupMenuItem(
          child: Row(
            children: [
              Icon(Icons.content_cut, size: 18, color: Color(0xFF8E8E93)),
              SizedBox(width: 12),
              Text('Cut', style: TextStyle(fontSize: 14)),
            ],
          ),
          onTap: () {
            Future.delayed(Duration.zero, () => widget.onCut?.call());
          },
        ),
        PopupMenuDivider(),
        PopupMenuItem(
          child: Row(
            children: [
              Icon(Icons.edit, size: 18, color: Color(0xFF8E8E93)),
              SizedBox(width: 12),
              Text('Rename', style: TextStyle(fontSize: 14)),
            ],
          ),
          onTap: () {
            Future.delayed(Duration.zero, () => widget.onRename?.call());
          },
        ),
        PopupMenuDivider(),
        PopupMenuItem(
          child: Row(
            children: [
              Icon(Icons.drive_file_move, size: 18, color: Color(0xFF8E8E93)),
              SizedBox(width: 12),
              Text('Move', style: TextStyle(fontSize: 14)),
            ],
          ),
          onTap: () {
            Future.delayed(Duration.zero, () => widget.onMove?.call());
          },
        ),
        PopupMenuDivider(),
        // Zip Folder (only for folders)
        if (widget.file.type == 'Folder')
          PopupMenuItem(
            child: Row(
              children: [
                Icon(Icons.folder_zip, size: 18, color: Color(0xFFFF9500)),
                SizedBox(width: 12),
                Text('Zip Folder', style: TextStyle(fontSize: 14)),
              ],
            ),
            onTap: () {
              Future.delayed(Duration.zero, () => widget.onZip?.call());
            },
          ),
        if (widget.file.type == 'Folder')
          PopupMenuDivider(),
        // Extract ZIP (only for .zip files)
        if (widget.file.name.toLowerCase().endsWith('.zip'))
          PopupMenuItem(
            child: Row(
              children: [
                Icon(Icons.folder_open, size: 18, color: Color(0xFF34C759)),
                SizedBox(width: 12),
                Text('Extract ZIP', style: TextStyle(fontSize: 14)),
              ],
            ),
            onTap: () {
              Future.delayed(Duration.zero, () => widget.onExtract?.call());
            },
          ),
        if (widget.file.name.toLowerCase().endsWith('.zip'))
          PopupMenuDivider(),
        PopupMenuItem(
          child: Row(
            children: [
              Icon(Icons.delete, size: 18, color: Colors.red),
              SizedBox(width: 12),
              Text('Delete', style: TextStyle(fontSize: 14, color: Colors.red)),
            ],
          ),
          onTap: () {
            Future.delayed(Duration.zero, () => widget.onDelete?.call());
          },
        ),
        PopupMenuDivider(),
        PopupMenuItem(
          child: Row(
            children: [
              Icon(Icons.info_outline, size: 18, color: Color(0xFF8E8E93)),
              SizedBox(width: 12),
              Text('Properties', style: TextStyle(fontSize: 14)),
            ],
          ),
          onTap: () {
            Future.delayed(Duration.zero, () => widget.onProperties?.call());
          },
        ),
      ],
      color: const Color(0xFF2C2C2E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: Color(0xFF38383A)),
      ),
    );
  }

  void _showContextMenu() {
    setState(() => _isHovered = true); // Keep hover state when menu is open
    
    _overlayEntry = OverlayEntry(
      builder: (context) => Stack(
        children: [
          // Invisible barrier to detect clicks outside
          Positioned.fill(
            child: GestureDetector(
              onTap: _removeOverlay,
              child: Container(
                color: Colors.transparent,
              ),
            ),
          ),
          // Context menu
          CompositedTransformFollower(
            link: _layerLink,
            showWhenUnlinked: false,
            offset: const Offset(-135, 20),
            child: MouseRegion(
              onEnter: (_) => setState(() => _isHovered = true),
              onExit: (_) {}, // Don't hide on menu exit
              child: Material(
                color: const Color(0xFF2C2C2E),
                borderRadius: BorderRadius.circular(5),
                elevation: 8,
                child: Container(
                  width: 140,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2C2C2E),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: const Color(0xFF38383A)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.file.type != 'Folder')
                        _buildMenuItem(
                          icon: Icons.check_circle,
                          text: 'Select',
                          onTap: () {
                            _removeOverlay();
                            widget.onToggleSelection?.call();
                          },
                        ),
                      if (widget.file.type != 'Folder')
                        const Divider(height: 1, color: Color(0xFF38383A)),
                      _buildMenuItem(
                        icon: Icons.content_copy,
                        text: 'Copy',
                        onTap: () {
                          _removeOverlay();
                          widget.onCopy?.call();
                        },
                      ),
                      const Divider(height: 1, color: Color(0xFF38383A)),
                      _buildMenuItem(
                        icon: Icons.content_cut,
                        text: 'Cut',
                        onTap: () {
                          _removeOverlay();
                          widget.onCut?.call();
                        },
                      ),
                      if (widget.file.type == 'Folder' && widget.onPasteIntoFolder != null)
                        const Divider(height: 1, color: Color(0xFF38383A)),
                      if (widget.file.type == 'Folder' && widget.onPasteIntoFolder != null)
                        _buildMenuItem(
                          icon: Icons.content_paste,
                          text: 'Paste',
                          onTap: () {
                            _removeOverlay();
                            widget.onPasteIntoFolder?.call();
                          },
                        ),
                      const Divider(height: 1, color: Color(0xFF38383A)),
                      _buildMenuItem(
                        icon: Icons.edit,
                        text: 'Rename',
                        onTap: () {
                          _removeOverlay();
                          widget.onRename?.call();
                        },
                      ),
                      const Divider(height: 1, color: Color(0xFF38383A)),
                      _buildMenuItem(
                        icon: Icons.drive_file_move,
                        text: 'Move',
                        onTap: () {
                          _removeOverlay();
                          widget.onMove?.call();
                        },
                      ),
                      // Zip Folder (only for folders)
                      if (widget.file.type == 'Folder' && widget.onZip != null)
                        const Divider(height: 1, color: Color(0xFF38383A)),
                      if (widget.file.type == 'Folder' && widget.onZip != null)
                        _buildMenuItem(
                          icon: Icons.folder_zip,
                          text: 'Zip Folder',
                          onTap: () {
                            _removeOverlay();
                            widget.onZip?.call();
                          },
                        ),
                      // Extract ZIP (only for .zip files)
                      if (widget.file.name.toLowerCase().endsWith('.zip') && widget.onExtract != null)
                        const Divider(height: 1, color: Color(0xFF38383A)),
                      if (widget.file.name.toLowerCase().endsWith('.zip') && widget.onExtract != null)
                        _buildMenuItem(
                          icon: Icons.folder_open,
                          text: 'Extract ZIP',
                          onTap: () {
                            _removeOverlay();
                            widget.onExtract?.call();
                          },
                        ),
                      const Divider(height: 1, color: Color(0xFF38383A)),
                      _buildMenuItem(
                        icon: Icons.delete,
                        text: 'Delete',
                        onTap: () {
                          _removeOverlay();
                          widget.onDelete?.call();
                        },
                      ),
                      const Divider(height: 1, color: Color(0xFF38383A)),
                      _buildMenuItem(
                        icon: Icons.info_outline,
                        text: 'Properties',
                        onTap: () {
                          _removeOverlay();
                          widget.onProperties?.call();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    Overlay.of(context).insert(_overlayEntry!);
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String text,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: const Color(0xFF8E8E93),
            ),
            const SizedBox(width: 8),
            Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFFFFFFFF),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _removeOverlay() {
    if (_overlayEntry != null) {
      _overlayEntry?.remove();
      _overlayEntry = null;
    }
  }
}
