import 'package:flutter/material.dart';
import '../services/system_service.dart';

class Sidebar extends StatefulWidget {
  final Function(String)? onNavigateToPath;
  final Function(String)? onNavigateToScreen;
  final String? currentPath;
  final String? activeScreen;

  const Sidebar({
    super.key,
    this.onNavigateToPath,
    this.onNavigateToScreen,
    this.currentPath,
    this.activeScreen,
  });

  @override
  State<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> {
  OverlayEntry? _toolsMenuOverlay;
  final LayerLink _toolsLayerLink = LayerLink();

  void _showToolsMenu(BuildContext context) {
    final RenderBox renderBox = context.findRenderObject() as RenderBox;
    final size = renderBox.size;
    
    _toolsMenuOverlay = OverlayEntry(
      builder: (context) => Stack(
        children: [
          // Transparent barrier to close menu
          Positioned.fill(
            child: GestureDetector(
              onTap: _removeToolsMenuOverlay,
              child: Container(color: Colors.transparent),
            ),
          ),
          // Menu
          Positioned(
            width: 220,
            child: CompositedTransformFollower(
              link: _toolsLayerLink,
              targetAnchor: Alignment.centerRight,
              followerAnchor: Alignment.centerLeft,
              offset: const Offset(10, 0),
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(8),
                color: const Color(0xFF2C2C2E),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF38383A)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildToolsMenuItem(
                        icon: Icons.search,
                        title: 'Smart Search',
                        subtitle: 'Fast file search with indexing',
                        onTap: () {
                          _removeToolsMenuOverlay();
                          if (widget.onNavigateToScreen != null) {
                            widget.onNavigateToScreen!('indexed_files');
                          }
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
    
    Overlay.of(context).insert(_toolsMenuOverlay!);
  }

  void _removeToolsMenuOverlay() {
    _toolsMenuOverlay?.remove();
    _toolsMenuOverlay = null;
  }

  Widget _buildToolsMenuItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF0A84FF).withOpacity(0.2),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(
                icon,
                color: const Color(0xFF0A84FF),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Color(0xFF8E8E93),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _removeToolsMenuOverlay();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sidebarItems = SystemService.getSystemItems();
    
    return Container(
      width: 240,
      decoration: const BoxDecoration(
        color: Color(0xFF2C2C2E),
        border: Border(
          right: BorderSide(color: Color(0xFF38383A), width: 1),
        ),
      ),
      child: Column(
        children: [
          // Toolbar
          Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Color(0xFF38383A), width: 1),
              ),
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Image.asset(
                    'assets/komdigi-logo.png',
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      // Fallback jika logo tidak ditemukan
                      return Container(
                        width: 200,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A84FF),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Icon(
                          Icons.folder_special,
                          color: Colors.white,
                          size: 32,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          // Sidebar Content
          Expanded(
            child: Column(
              children: [
                // Main navigation items
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: sidebarItems.length,
                    itemBuilder: (context, index) {
                      return _buildSidebarSection(sidebarItems[index], index);
                    },
                  ),
                ),
                
                // Bottom menu items
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: Color(0xFF38383A), width: 1),
                    ),
                  ),
                  child: Column(
                    children: [
                      CompositedTransformTarget(
                        link: _toolsLayerLink,
                        child: _buildBottomMenuItem(
                          icon: Icons.auto_awesome,
                          title: 'Tools',
                          screenName: 'tools',
                          isActive: widget.activeScreen == 'indexed_files',
                          onTapOverride: () => _showToolsMenu(context),
                        ),
                      ),
                      _buildBottomMenuItem(
                        icon: Icons.person,
                        title: 'User',
                        screenName: 'user',
                        isActive: widget.activeScreen == 'user',
                      ),
                      _buildBottomMenuItem(
                        icon: Icons.settings,
                        title: 'Settings',
                        screenName: 'settings',
                        isActive: widget.activeScreen == 'settings',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarSection(SidebarItem section, int sectionIndex) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (sectionIndex > 0) const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Text(
            section.title,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF8E8E93),
              letterSpacing: 0.5,
            ),
          ),
        ),
        const SizedBox(height: 4),
        ...section.items.map((item) => _buildSidebarItem(item)),
      ],
    );
  }

  Widget _buildSidebarItem(SidebarSubItem item) {
    // Don't show active state for disk drives (they contain "Local Disk" or "Removable Disk")
    final isDiskDrive = item.title.contains('Local Disk') || item.title.contains('Removable Disk');
    
    // Only show active state for file navigation when we're in files screen AND not a disk drive
    final isActive = !isDiskDrive &&
                    widget.activeScreen == 'files' && 
                    widget.currentPath != null && 
                    item.path != null && 
                    widget.currentPath!.startsWith(item.path!);
    
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: Material(
        color: isActive ? const Color(0xFF0A84FF).withOpacity(0.2) : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () {
            if (item.path != null && widget.onNavigateToPath != null) {
              widget.onNavigateToPath!(item.path!);
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                Icon(
                  item.icon,
                  size: 16,
                  color: isActive 
                      ? const Color(0xFF0A84FF)
                      : (item.color ?? const Color(0xFF8E8E93)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFFFFFFFF), // Always white text
                      fontWeight: FontWeight.normal,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomMenuItem({
    required IconData icon,
    required String title,
    required String screenName,
    required bool isActive,
    VoidCallback? onTapOverride,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: Material(
        color: isActive ? const Color(0xFF0A84FF).withOpacity(0.2) : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTapOverride ?? () {
            if (widget.onNavigateToScreen != null) {
              widget.onNavigateToScreen!(screenName);
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isActive 
                      ? const Color(0xFF0A84FF)
                      : const Color(0xFF8E8E93),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFFFFFFFF), // Always white text
                      fontWeight: FontWeight.normal,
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
}