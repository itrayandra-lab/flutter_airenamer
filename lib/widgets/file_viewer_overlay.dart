import 'dart:io';
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/file_item.dart';
import '../utils/file_utils.dart';
import 'video_player_widget.dart';

class FileViewerOverlay extends StatefulWidget {
  final FileItem file;

  const FileViewerOverlay({
    super.key,
    required this.file,
  });

  @override
  State<FileViewerOverlay> createState() => _FileViewerOverlayState();
}

class _FileViewerOverlayState extends State<FileViewerOverlay> {
  String? _fileContent;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    
    // Check if file exists first
    _checkFileAndOpen();
  }

  Future<void> _checkFileAndOpen() async {
    try {
      String filePath = widget.file.path;
      
      print('Checking file...');
      print('  Original: ${widget.file.path}');
      
      final file = File(filePath);
      final fileExists = await file.exists();
      
      if (!fileExists) {
        print('  ✗ File not found');
        setState(() {
          _error = 'File not found.\nThe file may have been moved or deleted.';
          _isLoading = false;
        });
        return;
      }
      
      print('  ✓ File exists');
      
      // Check if file should be opened directly with system app
      final extension = widget.file.name.split('.').last.toLowerCase();
      
      // Open videos with system app (don't preview in app)
      if (_isVideoFile(extension)) {
        await _openWithSystemApp();
      }
      // Preview these file types in app
      else if (_isImageFile(extension) || _isPdfFile(extension) || _isTextFile(extension)) {
        // Preview in app
        _loadFileContent();
      } else {
        // Open all other files with system app (office, etc)
        await _openWithSystemApp();
      }
    } catch (e) {
      print('Error checking file: $e');
      setState(() {
        _error = 'Error checking file: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadFileContent() async {
    try {
      final file = File(widget.file.path);
      if (!await file.exists()) {
        setState(() {
          _error = 'File not found';
          _isLoading = false;
        });
        return;
      }

      final extension = widget.file.name.split('.').last.toLowerCase();
      
      // For text-based files, read content
      if (_isTextFile(extension)) {
        final content = await file.readAsString();
        setState(() {
          _fileContent = content;
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Unable to open this file.\nPlease open it in File Explorer.';
        _isLoading = false;
      });
    }
  }

  Future<void> _openWithSystemApp() async {
    try {
      String filePath = widget.file.path;
      
      print('Opening with system app: $filePath');
      
      final file = File(filePath);
      
      // Double check file exists
      if (!await file.exists()) {
        print('File not found: $filePath');
        if (mounted) {
          setState(() {
            _error = 'File not found.\nThe file may have been moved or deleted.';
            _isLoading = false;
          });
        }
        return;
      }
      
      if (Platform.isWindows) {
        print('Using PowerShell to open file...');
        
        // Use PowerShell Invoke-Item with properly quoted path
        final psCommand = 'Invoke-Item -LiteralPath "$filePath"';
        
        final result = await Process.run(
          'powershell',
          ['-NoProfile', '-Command', psCommand],
          runInShell: false,
        );
        
        print('Exit code: ${result.exitCode}');
        if (result.stderr.toString().isNotEmpty) {
          print('Stderr: ${result.stderr}');
        }
        
        if (result.exitCode == 0) {
          print('✓ File opened successfully');
          // Wait a bit to ensure the command executed
          await Future.delayed(const Duration(milliseconds: 300));
          
          // Close the viewer after opening
          if (mounted) {
            Navigator.pop(context);
          }
        } else {
          throw Exception('Failed to open file: ${result.stderr}');
        }
      } else {
        // Fallback for other platforms
        final uri = Uri.file(filePath);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri);
          if (mounted) {
            Navigator.pop(context);
          }
        } else {
          throw Exception('Cannot launch file');
        }
      }
    } catch (e) {
      print('Error opening file: $e');
      print('File path: ${widget.file.path}');
      if (mounted) {
        setState(() {
          _error = 'Unable to open this file.\nTry opening it from File Explorer.';
          _isLoading = false;
        });
      }
    }
  }

  bool _isTextFile(String extension) {
    const textExtensions = [
      'txt', 'md', 'json', 'xml', 'html', 'css', 'js', 'ts', 'dart',
      'py', 'java', 'cpp', 'c', 'h', 'cs', 'php', 'rb', 'go', 'rs',
      'yaml', 'yml', 'ini', 'cfg', 'conf', 'log', 'csv'
    ];
    return textExtensions.contains(extension);
  }

  bool _isImageFile(String extension) {
    const imageExtensions = ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp', 'svg'];
    return imageExtensions.contains(extension);
  }

  bool _isVideoFile(String extension) {
    const videoExtensions = ['mp4', 'avi', 'mov', 'wmv', 'flv', 'webm', 'mkv'];
    return videoExtensions.contains(extension);
  }

  bool _isPdfFile(String extension) {
    return extension == 'pdf';
  }

  bool _isOfficeFile(String extension) {
    const officeExtensions = ['doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx'];
    return officeExtensions.contains(extension);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black.withOpacity(0.9),
      body: Stack(
        children: [
          // Close button
          Positioned(
            top: 40,
            right: 40,
            child: Material(
              color: Colors.black.withOpacity(0.5),
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => Navigator.pop(context),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  child: const Icon(
                    Icons.close,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
            ),
          ),
          
          // File info header
          Positioned(
            top: 40,
            left: 40,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.7),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    widget.file.icon,
                    color: FileUtils.getFileIconColor(widget.file.type),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.file.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${widget.file.type} • ${widget.file.size}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          
          // Content
          Center(
            child: _buildContent(),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const CircularProgressIndicator(
        color: Colors.white,
      );
    }

    if (_error != null) {
      return Container(
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.8),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.red.withOpacity(0.3)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              color: Colors.red,
              size: 64,
            ),
            const SizedBox(height: 20),
            Text(
              _error!,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _openWithSystemApp,
              icon: const Icon(Icons.folder_open, size: 20),
              label: const Text('Open in File Explorer'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0A84FF),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final extension = widget.file.name.split('.').last.toLowerCase();

    // Show preview for supported types
    if (_isImageFile(extension)) {
      return _buildImageViewer();
    } else if (_isPdfFile(extension)) {
      return _buildPdfViewer();
    } else if (_isVideoFile(extension)) {
      return _buildVideoViewer();
    } else if (_isTextFile(extension)) {
      return _buildTextViewer();
    } else {
      // This should not be reached as other files open directly
      return _buildUnsupportedViewer();
    }
  }

  Widget _buildImageViewer() {
    return Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.9,
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: Image.file(
          File(widget.file.path),
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.8),
                borderRadius: BorderRadius.circular(5),
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.broken_image,
                    color: Colors.white70,
                    size: 48,
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Cannot display image',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildVideoViewer() {
    // Use the new video player widget
    return Container(
      width: MediaQuery.of(context).size.width * 0.9,
      height: MediaQuery.of(context).size.height * 0.8,
      child: VideoPlayerWidget(
        videoPath: widget.file.path,
        videoName: widget.file.name,
      ),
    );
  }

  Widget _buildPdfViewer() {
    return Container(
      width: MediaQuery.of(context).size.width * 0.9,
      height: MediaQuery.of(context).size.height * 0.8,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(5),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: SfPdfViewer.file(
          File(widget.file.path),
          canShowScrollHead: false,
          canShowScrollStatus: false,
        ),
      ),
    );
  }

  Widget _buildOfficeViewer() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.8),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            widget.file.icon,
            color: FileUtils.getFileIconColor(widget.file.type),
            size: 64,
          ),
          const SizedBox(height: 16),
          Text(
            widget.file.name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            widget.file.type,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Office documents require external application to view',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 14,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _openWithSystemApp,
            icon: const Icon(Icons.open_in_new),
            label: const Text('Open with System App'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0A84FF),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextViewer() {
    return Container(
      width: MediaQuery.of(context).size.width * 0.8,
      height: MediaQuery.of(context).size.height * 0.7,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: const Color(0xFF38383A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF2C2C2E),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Row(
              children: [
                Icon(
                  _getLanguageIcon(widget.file.name.split('.').last.toLowerCase()),
                  size: 16,
                  color: const Color(0xFF8E8E93),
                ),
                const SizedBox(width: 8),
                Text(
                  widget.file.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Text(
                  '${_fileContent?.split('\n').length ?? 0} lines',
                  style: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Content
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0D1117),
                borderRadius: BorderRadius.circular(5),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  _fileContent ?? '',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontFamily: 'monospace',
                    height: 1.4,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnsupportedViewer() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.8),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            widget.file.icon,
            color: FileUtils.getFileIconColor(widget.file.type),
            size: 64,
          ),
          const SizedBox(height: 16),
          Text(
            widget.file.name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            widget.file.type,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Preview not available for this file type',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 14,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  IconData _getLanguageIcon(String extension) {
    switch (extension) {
      case 'dart':
        return Icons.code;
      case 'js':
      case 'ts':
        return Icons.javascript;
      case 'html':
        return Icons.web;
      case 'css':
        return Icons.style;
      case 'json':
        return Icons.data_object;
      case 'xml':
        return Icons.code;
      case 'py':
        return Icons.code;
      case 'java':
        return Icons.code;
      case 'cpp':
      case 'c':
        return Icons.code;
      case 'csv':
        return Icons.table_chart;
      case 'md':
        return Icons.article;
      case 'txt':
        return Icons.text_snippet;
      case 'log':
        return Icons.bug_report;
      default:
        return Icons.description;
    }
  }
}