import 'package:flutter/material.dart';

class TopToolbar extends StatefulWidget {
  final int selectedViewIndex;
  final Function(int) onViewChanged;
  final List<String> currentPath;
  final VoidCallback? onNavigateBack;
  final VoidCallback? onNavigateForward;
  final Function(int)? onNavigateToPathIndex;
  final VoidCallback? onReload;
  final VoidCallback? onNewFolder;
  final VoidCallback? onSelectAll;
  final VoidCallback? onMoveAll;
  final VoidCallback? onSearch;
  final int selectedFilesCount;
  final bool canGoBack;
  final bool canGoForward;

  const TopToolbar({
    super.key,
    required this.selectedViewIndex,
    required this.onViewChanged,
    this.currentPath = const ['This PC', 'Documents'],
    this.onNavigateBack,
    this.onNavigateForward,
    this.onNavigateToPathIndex,
    this.onReload,
    this.onNewFolder,
    this.onSelectAll,
    this.onMoveAll,
    this.onSearch,
    this.selectedFilesCount = 0,
    this.canGoBack = false,
    this.canGoForward = false,
  });

  @override
  State<TopToolbar> createState() => _TopToolbarState();
}

class _TopToolbarState extends State<TopToolbar>
    with SingleTickerProviderStateMixin {
  late AnimationController _reloadAnimationController;
  late Animation<double> _reloadAnimation;
  OverlayEntry? _moreMenuOverlay;
  final LayerLink _moreMenuLayerLink = LayerLink();

  @override
  void initState() {
    super.initState();
    _reloadAnimationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _reloadAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _reloadAnimationController,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _reloadAnimationController.dispose();
    _removeMoreMenuOverlay();
    super.dispose();
  }

  void _handleReload() {
    _reloadAnimationController.forward().then((_) {
      _reloadAnimationController.reset();
    });
    widget.onReload?.call();
  }

  void _showMoreMenu() {
    _moreMenuOverlay = OverlayEntry(
      builder: (context) => Stack(
        children: [
          // Invisible barrier to detect clicks outside
          Positioned.fill(
            child: GestureDetector(
              onTap: _removeMoreMenuOverlay,
              child: Container(
                color: Colors.transparent,
              ),
            ),
          ),
          // More menu
          CompositedTransformFollower(
            link: _moreMenuLayerLink,
            showWhenUnlinked: false,
            offset: const Offset(-120, 30),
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
                    _buildMoreMenuItem(
                      icon: Icons.create_new_folder,
                      text: 'New Folder',
                      onTap: () {
                        _removeMoreMenuOverlay();
                        widget.onNewFolder?.call();
                      },
                    ),
                    const Divider(
                      height: 1,
                      color: Color(0xFF38383A),
                    ),
                    _buildMoreMenuItem(
                      icon: widget.selectedFilesCount > 0 
                          ? Icons.deselect 
                          : Icons.select_all,
                      text: widget.selectedFilesCount > 0 
                          ? 'Deselect All' 
                          : 'Select All Files',
                      onTap: () {
                        _removeMoreMenuOverlay();
                        widget.onSelectAll?.call();
                      },
                    ),
                    if (widget.selectedFilesCount > 0) ...[
                      const Divider(
                        height: 1,
                        color: Color(0xFF38383A),
                      ),
                      _buildMoreMenuItem(
                        icon: Icons.drive_file_move,
                        text: 'Move All (${widget.selectedFilesCount})',
                        onTap: () {
                          _removeMoreMenuOverlay();
                          widget.onMoveAll?.call();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    Overlay.of(context).insert(_moreMenuOverlay!);
  }

  void _removeMoreMenuOverlay() {
    _moreMenuOverlay?.remove();
    _moreMenuOverlay = null;
  }

  Widget _buildMoreMenuItem({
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

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: Color(0xFF2C2C2E),
        border: Border(
          bottom: BorderSide(color: Color(0xFF38383A), width: 1),
        ),
      ),
      child: Row(
        children: [
          // Navigation buttons
          IconButton(
            icon: const Icon(Icons.arrow_back, size: 18),
            onPressed: widget.canGoBack ? widget.onNavigateBack : null,
            color: widget.canGoBack ? const Color(0xFF8E8E93) : const Color(0xFF48484A),
            tooltip: 'Back',
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward, size: 18),
            onPressed: widget.canGoForward ? widget.onNavigateForward : null,
            color: widget.canGoForward ? const Color(0xFF8E8E93) : const Color(0xFF48484A),
            tooltip: 'Forward',
          ),
          const SizedBox(width: 8),
          
          // Path breadcrumb
          Expanded(
            child: Container(
              height: 32,
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFF38383A)),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.computer,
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
                  const SizedBox(width: 8),
                ],
              ),
            ),
          ),
          
          const SizedBox(width: 16),
          
          // View Options
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E1E),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: const Color(0xFF38383A)),
            ),
            child: Row(
              children: [
                _buildViewButton(Icons.view_module, 0, 'Grid view'),
                _buildViewButton(Icons.view_list, 1, 'List view'),
              ],
            ),
          ),
          
          const SizedBox(width: 8),
          
          // Search and reload buttons
          IconButton(
            icon: const Icon(Icons.search, size: 18),
            onPressed: widget.onSearch,
            color: const Color(0xFF8E8E93),
            tooltip: 'Search (Ctrl+F)',
          ),
          AnimatedBuilder(
            animation: _reloadAnimation,
            builder: (context, child) {
              return Transform.rotate(
                angle: _reloadAnimation.value * 2 * 3.14159, // Full rotation
                child: IconButton(
                  icon: const Icon(Icons.refresh, size: 18),
                  onPressed: _handleReload,
                  color: const Color(0xFF8E8E93),
                  tooltip: 'Refresh',
                ),
              );
            },
          ),
          CompositedTransformTarget(
            link: _moreMenuLayerLink,
            child: IconButton(
              icon: const Icon(Icons.more_vert, size: 18),
              onPressed: _showMoreMenu,
              color: const Color(0xFF8E8E93),
              tooltip: 'More options',
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildPathBreadcrumbs() {
    List<Widget> breadcrumbs = [];
    
    for (int i = 0; i < widget.currentPath.length; i++) {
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
            onTap: () {
              if (widget.onNavigateToPathIndex != null) {
                widget.onNavigateToPathIndex!(i);
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                widget.currentPath[i],
                style: TextStyle(
                  fontSize: 13,
                  color: i == widget.currentPath.length - 1 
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

  Widget _buildViewButton(IconData icon, int index, String tooltip) {
    final isSelected = widget.selectedViewIndex == index;
    return Material(
      color: isSelected ? const Color(0xFF0A84FF).withOpacity(0.2) : Colors.transparent,
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: () => widget.onViewChanged(index),
        child: Container(
          padding: const EdgeInsets.all(8),
          child: Icon(
            icon,
            size: 16,
            color: isSelected ? const Color(0xFF0A84FF) : const Color(0xFF8E8E93),
          ),
        ),
      ),
    );
  }
}