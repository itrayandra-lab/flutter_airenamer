import 'dart:io';
import 'package:flutter/material.dart';
import 'package:webview_windows/webview_windows.dart';
import 'package:path/path.dart' as path;

class VideoPlayerWidget extends StatefulWidget {
  final String videoPath;
  final String videoName;

  const VideoPlayerWidget({
    super.key,
    required this.videoPath,
    required this.videoName,
  });

  @override
  State<VideoPlayerWidget> createState() => _VideoPlayerWidgetState();
}

class _VideoPlayerWidgetState extends State<VideoPlayerWidget> {
  final _controller = WebviewController();
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initWebView();
  }

  Future<void> _initWebView() async {
    try {
      // Check if video file exists
      final file = File(widget.videoPath);
      if (!await file.exists()) {
        setState(() {
          _error = 'Video file not found';
          _isLoading = false;
        });
        return;
      }

      // Initialize webview
      await _controller.initialize();
      
      // Set background color
      await _controller.setBackgroundColor(Colors.black);
      
      // Load HTML with video player
      final html = _generateVideoPlayerHtml();
      await _controller.loadStringContent(html);

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      print('Error initializing video player: $e');
      setState(() {
        _error = 'Failed to initialize video player: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  String _generateVideoPlayerHtml() {
    // Convert Windows path to file:/// URL
    final videoUrl = 'file:///${widget.videoPath.replaceAll('\\', '/')}';
    final extension = path.extension(widget.videoPath).toLowerCase();
    
    // Determine MIME type
    String mimeType = 'video/mp4';
    if (extension == '.webm') {
      mimeType = 'video/webm';
    } else if (extension == '.ogg' || extension == '.ogv') {
      mimeType = 'video/ogg';
    } else if (extension == '.avi') {
      mimeType = 'video/x-msvideo';
    } else if (extension == '.mov') {
      mimeType = 'video/quicktime';
    } else if (extension == '.mkv') {
      mimeType = 'video/x-matroska';
    }

    return '''
<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Video Player</title>
    <style>
        * {
            margin: 0;
            padding: 0;
            box-sizing: border-box;
        }
        
        body {
            background-color: #000;
            display: flex;
            justify-content: center;
            align-items: center;
            min-height: 100vh;
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
        }
        
        .video-container {
            width: 100%;
            max-width: 1200px;
            padding: 20px;
        }
        
        .video-header {
            color: #fff;
            margin-bottom: 16px;
            padding: 12px;
            background: rgba(255, 255, 255, 0.1);
            border-radius: 8px;
        }
        
        .video-title {
            font-size: 18px;
            font-weight: 600;
            margin-bottom: 4px;
        }
        
        .video-path {
            font-size: 12px;
            color: rgba(255, 255, 255, 0.6);
            word-break: break-all;
        }
        
        video {
            width: 100%;
            max-height: 80vh;
            border-radius: 8px;
            box-shadow: 0 8px 32px rgba(0, 0, 0, 0.5);
            background: #000;
        }
        
        .error-message {
            color: #ff4444;
            padding: 20px;
            text-align: center;
            background: rgba(255, 68, 68, 0.1);
            border-radius: 8px;
            border: 1px solid rgba(255, 68, 68, 0.3);
        }
        
        .controls-info {
            color: rgba(255, 255, 255, 0.6);
            font-size: 12px;
            margin-top: 12px;
            text-align: center;
        }
    </style>
</head>
<body>
    <div class="video-container">
        <div class="video-header">
            <div class="video-title">${widget.videoName}</div>
            <div class="video-path">${widget.videoPath}</div>
        </div>
        
        <video id="videoPlayer" controls autoplay>
            <source src="$videoUrl" type="$mimeType">
            Your browser does not support the video tag.
        </video>
        
        <div class="controls-info">
            Use video controls to play, pause, adjust volume, and seek through the video
        </div>
    </div>
    
    <script>
        const video = document.getElementById('videoPlayer');
        
        // Handle video errors
        video.addEventListener('error', function(e) {
            console.error('Video error:', e);
            const container = document.querySelector('.video-container');
            container.innerHTML = '<div class="error-message">Failed to load video. The file format may not be supported.</div>';
        });
        
        // Log when video is ready
        video.addEventListener('loadedmetadata', function() {
            console.log('Video loaded:', {
                duration: video.duration,
                width: video.videoWidth,
                height: video.videoHeight
            });
        });
        
        // Keyboard shortcuts
        document.addEventListener('keydown', function(e) {
            switch(e.key) {
                case ' ':
                    e.preventDefault();
                    if (video.paused) {
                        video.play();
                    } else {
                        video.pause();
                    }
                    break;
                case 'ArrowLeft':
                    e.preventDefault();
                    video.currentTime = Math.max(0, video.currentTime - 5);
                    break;
                case 'ArrowRight':
                    e.preventDefault();
                    video.currentTime = Math.min(video.duration, video.currentTime + 5);
                    break;
                case 'ArrowUp':
                    e.preventDefault();
                    video.volume = Math.min(1, video.volume + 0.1);
                    break;
                case 'ArrowDown':
                    e.preventDefault();
                    video.volume = Math.max(0, video.volume - 0.1);
                    break;
                case 'f':
                    e.preventDefault();
                    if (video.requestFullscreen) {
                        video.requestFullscreen();
                    }
                    break;
            }
        });
    </script>
</body>
</html>
    ''';
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Container(
        color: Colors.black,
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(
                color: Color(0xFF0A84FF),
              ),
              SizedBox(height: 16),
              Text(
                'Loading video player...',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return Container(
        color: Colors.black,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                color: Colors.red,
                size: 64,
              ),
              const SizedBox(height: 16),
              Text(
                _error!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      color: Colors.black,
      child: Webview(_controller),
    );
  }
}
