import 'dart:io';
import 'package:flutter/material.dart';
import '../models/file_item.dart';
import '../utils/file_utils.dart';
import '../services/file_manager_service.dart';

class FilePropertiesDialog extends StatefulWidget {
  final FileItem file;

  const FilePropertiesDialog({
    super.key,
    required this.file,
  });

  @override
  State<FilePropertiesDialog> createState() => _FilePropertiesDialogState();
}

class _FilePropertiesDialogState extends State<FilePropertiesDialog> {
  Map<String, dynamic> _properties = {};
  Map<String, dynamic>? _metadata;
  bool _isLoading = true;
  int _selectedTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadProperties();
  }

  Future<void> _loadProperties() async {
    try {
      final file = File(widget.file.path);
      final stat = await file.stat();
      
      _properties = {
        'Name': widget.file.name,
        'Type': widget.file.type,
        'Location': file.parent.path,
        'Size': widget.file.size,
        'Size (bytes)': stat.size.toString(),
        'Created': _formatDateTime(stat.changed),
        'Modified': _formatDateTime(stat.modified),
        'Accessed': _formatDateTime(stat.accessed),
        'Permissions': _getPermissionsString(stat.mode),
        'Is Directory': widget.file.type == 'Folder' ? 'Yes' : 'No',
      };

      // Load custom metadata if available
      if (widget.file.type != 'Folder') {
        _metadata = await FileManagerService.readFileMetadata(widget.file.path);
      }

      // Additional properties for specific file types
      final extension = widget.file.name.split('.').last.toLowerCase();
      
      if (_isImageFile(extension)) {
        // For images, we could add more metadata here
        _properties['File Format'] = extension.toUpperCase();
      } else if (_isTextFile(extension)) {
        try {
          final content = await file.readAsString();
          final lines = content.split('\n').length;
          final words = content.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
          final chars = content.length;
          
          _properties['Lines'] = lines.toString();
          _properties['Words'] = words.toString();
          _properties['Characters'] = chars.toString();
        } catch (e) {
          // Ignore if can't read file
        }
      }

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _properties = {'Error': 'Could not load file properties'};
        _isLoading = false;
      });
    }
  }

  bool _isImageFile(String extension) {
    const imageExtensions = ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp', 'svg'];
    return imageExtensions.contains(extension);
  }

  bool _isTextFile(String extension) {
    const textExtensions = [
      'txt', 'md', 'json', 'xml', 'html', 'css', 'js', 'ts', 'dart',
      'py', 'java', 'cpp', 'c', 'h', 'cs', 'php', 'rb', 'go', 'rs',
      'yaml', 'yml', 'ini', 'cfg', 'conf', 'log', 'csv'
    ];
    return textExtensions.contains(extension);
  }

  String _formatDateTime(DateTime dateTime) {
    return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}:${dateTime.second.toString().padLeft(2, '0')}';
  }

  String _getPermissionsString(int mode) {
    String permissions = '';
    
    // Owner permissions
    permissions += (mode & 0x100) != 0 ? 'r' : '-';
    permissions += (mode & 0x080) != 0 ? 'w' : '-';
    permissions += (mode & 0x040) != 0 ? 'x' : '-';
    
    // Group permissions
    permissions += (mode & 0x020) != 0 ? 'r' : '-';
    permissions += (mode & 0x010) != 0 ? 'w' : '-';
    permissions += (mode & 0x008) != 0 ? 'x' : '-';
    
    // Other permissions
    permissions += (mode & 0x004) != 0 ? 'r' : '-';
    permissions += (mode & 0x002) != 0 ? 'w' : '-';
    permissions += (mode & 0x001) != 0 ? 'x' : '-';
    
    return permissions;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF2C2C2E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(5),
      ),
      child: Container(
        width: 500,
        height: 600,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Icon(
                  widget.file.icon,
                  color: FileUtils.getFileIconColor(widget.file.type),
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.file.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Properties',
                        style: const TextStyle(
                          color: Color(0xFF8E8E93),
                          fontSize: 14,
                        ),
                      ),
                    ],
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
            
            // File preview (for images)
            if (_isImageFile(widget.file.name.split('.').last.toLowerCase()))
              Container(
                height: 120,
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E1E),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: const Color(0xFF38383A)),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: Image.file(
                    File(widget.file.path),
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return const Center(
                        child: Icon(
                          Icons.broken_image,
                          color: Color(0xFF8E8E93),
                          size: 32,
                        ),
                      );
                    },
                  ),
                ),
              ),
            
            // Tabs (only show if metadata exists)
            if (_metadata != null && widget.file.type != 'Folder') ...[
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E1E),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: const Color(0xFF38383A)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedTabIndex = 0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: _selectedTabIndex == 0 
                                ? const Color(0xFF0A84FF) 
                                : Colors.transparent,
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(5),
                              bottomLeft: Radius.circular(5),
                            ),
                          ),
                          child: Text(
                            'Properties',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _selectedTabIndex == 0 
                                  ? Colors.white 
                                  : const Color(0xFF8E8E93),
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedTabIndex = 1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: _selectedTabIndex == 1 
                                ? const Color(0xFF0A84FF) 
                                : Colors.transparent,
                            borderRadius: const BorderRadius.only(
                              topRight: Radius.circular(5),
                              bottomRight: Radius.circular(5),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.auto_fix_high,
                                size: 16,
                                color: _selectedTabIndex == 1 
                                    ? Colors.white 
                                    : const Color(0xFF8E8E93),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Metadata',
                                style: TextStyle(
                                  color: _selectedTabIndex == 1 
                                      ? Colors.white 
                                      : const Color(0xFF8E8E93),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            
            // Content based on selected tab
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
                    : _selectedTabIndex == 0 
                        ? _buildPropertiesView()
                        : _buildMetadataView(),
              ),
            ),
            const SizedBox(height: 16),
            
            // Actions
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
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
          ],
        ),
      ),
    );
  }

  Widget _buildPropertiesView() {
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: _properties.length,
      itemBuilder: (context, index) {
        final key = _properties.keys.elementAt(index);
        final value = _properties[key];
        
        return Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: const Color(0xFF38383A).withOpacity(0.5),
                width: 0.5,
              ),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 120,
                child: Text(
                  key,
                  style: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: SelectableText(
                  value.toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMetadataView() {
    if (_metadata == null) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.info_outline,
              color: Color(0xFF8E8E93),
              size: 48,
            ),
            SizedBox(height: 16),
            Text(
              'No organization metadata found',
              style: TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 16,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'This file was not processed by the File Organizer',
              style: TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 12,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              const Icon(
                Icons.auto_fix_high,
                color: Color(0xFF0A84FF),
                size: 20,
              ),
              const SizedBox(width: 8),
              const Text(
                'File Organization Metadata',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          
          // Event Information
          _buildMetadataSection(
            title: 'Event Information',
            icon: Icons.event,
            items: [
              if (_metadata!['eventName'] != null)
                _buildMetadataItem('Event Name', _metadata!['eventName']),
              if (_metadata!['division'] != null)
                _buildMetadataItem('Division', _metadata!['division']),
              if (_metadata!['date'] != null)
                _buildMetadataItem('Event Date', _formatMetadataDate(_metadata!['date'])),
            ],
          ),
          
          const SizedBox(height: 16),
          
          // People Involved
          if (_metadata!['people'] != null && (_metadata!['people'] as List).isNotEmpty)
            _buildMetadataSection(
              title: 'People Involved',
              icon: Icons.people,
              items: [
                _buildMetadataList('People', _metadata!['people'] as List),
              ],
            ),
          
          const SizedBox(height: 16),
          
          // Tags
          if (_metadata!['tags'] != null && (_metadata!['tags'] as List).isNotEmpty)
            _buildMetadataSection(
              title: 'Tags & Labels',
              icon: Icons.label,
              items: [
                _buildMetadataList('Tags', _metadata!['tags'] as List),
              ],
            ),
          
          const SizedBox(height: 16),
          
          // Description
          if (_metadata!['description'] != null && _metadata!['description'].toString().isNotEmpty)
            _buildMetadataSection(
              title: 'Description',
              icon: Icons.description,
              items: [
                _buildMetadataItem('Description', _metadata!['description']),
              ],
            ),
          
          const SizedBox(height: 16),
          
          // Processing Information
          _buildMetadataSection(
            title: 'Processing Information',
            icon: Icons.info,
            items: [
              if (_metadata!['processedDate'] != null)
                _buildMetadataItem('Processed Date', _formatMetadataDate(_metadata!['processedDate'])),
              if (_metadata!['version'] != null)
                _buildMetadataItem('Metadata Version', _metadata!['version']),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetadataSection({
    required String title,
    required IconData icon,
    required List<Widget> items,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF2C2C2E),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF38383A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color: const Color(0xFF0A84FF),
                size: 16,
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF0A84FF),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...items,
        ],
      ),
    );
  }

  Widget _buildMetadataItem(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: const TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SelectableText(
              value.toString(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetadataList(String label, List<dynamic> items) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label:',
            style: const TextStyle(
              color: Color(0xFF8E8E93),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: items.map((item) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF0A84FF).withOpacity(0.1),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: const Color(0xFF0A84FF).withOpacity(0.3),
                ),
              ),
              child: Text(
                item.toString(),
                style: const TextStyle(
                  color: Color(0xFF0A84FF),
                  fontSize: 11,
                ),
              ),
            )).toList(),
          ),
        ],
      ),
    );
  }

  String _formatMetadataDate(String? dateString) {
    if (dateString == null) return 'N/A';
    try {
      final date = DateTime.parse(dateString);
      return _formatDateTime(date);
    } catch (e) {
      return dateString;
    }
  }
}