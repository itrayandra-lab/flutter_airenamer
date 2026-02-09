import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'package:flutter/foundation.dart';
import '../models/file_item.dart';

/// Fast file search service using in-memory index
/// Supports 10,000+ files with instant search
class FileIndexService {
  // Singleton pattern
  static final FileIndexService _instance = FileIndexService._internal();
  factory FileIndexService() => _instance;
  FileIndexService._internal();

  // In-memory index: path -> FileIndexEntry
  final Map<String, FileIndexEntry> _fileIndex = {};
  
  // Search index: lowercase terms -> Set of file paths
  final Map<String, Set<String>> _searchIndex = {};
  
  // Metadata cache: path -> metadata
  final Map<String, Map<String, dynamic>> _metadataCache = {};
  
  // Indexing state
  bool _isIndexing = false;
  bool _isIndexed = false;
  DateTime? _lastIndexTime;
  int _totalFilesIndexed = 0;
  
  // Isolate for background scanning
  Isolate? _scanIsolate;
  ReceivePort? _receivePort;
  
  // Stream controllers for progress
  final _indexProgressController = StreamController<IndexProgress>.broadcast();
  Stream<IndexProgress> get indexProgress => _indexProgressController.stream;
  
  // Getters
  bool get isIndexing => _isIndexing;
  bool get isIndexed => _isIndexed;
  int get totalFiles => _totalFilesIndexed;
  DateTime? get lastIndexTime => _lastIndexTime;

  /// Start indexing in background
  Future<void> startIndexing(String rootPath, {bool forceReindex = false}) async {
    if (_isIndexing) {
      print('FileIndexService: Already indexing...');
      return;
    }
    
    if (_isIndexed && !forceReindex) {
      print('FileIndexService: Already indexed. Use forceReindex=true to reindex.');
      return;
    }
    
    _isIndexing = true;
    _indexProgressController.add(IndexProgress(
      status: IndexStatus.started,
      filesProcessed: 0,
      totalFiles: 0,
    ));
    
    try {
      print('FileIndexService: Starting background indexing for: $rootPath');
      
      // Create receive port for isolate communication
      _receivePort = ReceivePort();
      
      // Spawn isolate for scanning
      _scanIsolate = await Isolate.spawn(
        _scanFilesInIsolate,
        _IsolateParams(
          rootPath: rootPath,
          sendPort: _receivePort!.sendPort,
        ),
      );
      
      // Listen to isolate messages
      await for (final message in _receivePort!) {
        if (message is _IsolateProgress) {
          _indexProgressController.add(IndexProgress(
            status: IndexStatus.scanning,
            filesProcessed: message.filesProcessed,
            totalFiles: message.totalFiles,
            currentPath: message.currentPath,
          ));
        } else if (message is List<FileIndexEntry>) {
          // Received batch of files
          _addFilesToIndex(message);
        } else if (message is _IsolateComplete) {
          // Indexing complete
          _totalFilesIndexed = message.totalFiles;
          _lastIndexTime = DateTime.now();
          _isIndexed = true;
          _isIndexing = false;
          
          _indexProgressController.add(IndexProgress(
            status: IndexStatus.completed,
            filesProcessed: _totalFilesIndexed,
            totalFiles: _totalFilesIndexed,
          ));
          
          print('FileIndexService: Indexing completed. Total files: $_totalFilesIndexed');
          break;
        } else if (message is _IsolateError) {
          _isIndexing = false;
          _indexProgressController.add(IndexProgress(
            status: IndexStatus.error,
            error: message.error,
          ));
          print('FileIndexService: Indexing error: ${message.error}');
          break;
        }
      }
      
      // Cleanup
      _receivePort?.close();
      _scanIsolate?.kill();
      
    } catch (e) {
      _isIndexing = false;
      _indexProgressController.add(IndexProgress(
        status: IndexStatus.error,
        error: e.toString(),
      ));
      print('FileIndexService: Error during indexing: $e');
    }
  }

  /// Add files to index
  void _addFilesToIndex(List<FileIndexEntry> entries) {
    for (final entry in entries) {
      // Add to file index
      _fileIndex[entry.path] = entry;
      
      // Add to search index
      _addToSearchIndex(entry);
    }
  }

  /// Add entry to search index for fast lookup
  void _addToSearchIndex(FileIndexEntry entry) {
    // Index filename
    final nameLower = entry.name.toLowerCase();
    final nameTerms = _tokenize(nameLower);
    
    for (final term in nameTerms) {
      _searchIndex.putIfAbsent(term, () => {}).add(entry.path);
    }
    
    // Index file extension
    final ext = entry.extension.toLowerCase();
    if (ext.isNotEmpty) {
      _searchIndex.putIfAbsent(ext, () => {}).add(entry.path);
    }
    
    // Index parent folder name
    final parentName = entry.parentFolder.toLowerCase();
    final parentTerms = _tokenize(parentName);
    for (final term in parentTerms) {
      _searchIndex.putIfAbsent(term, () => {}).add(entry.path);
    }
  }

  /// Tokenize string into search terms
  Set<String> _tokenize(String text) {
    final terms = <String>{};
    
    // Split by common delimiters
    final words = text.split(RegExp(r'[\s\-_.,;:!?()[\]{}]+'));
    
    for (final word in words) {
      if (word.isEmpty) continue;
      
      // Add full word
      terms.add(word);
      
      // Add prefixes for autocomplete (min 2 chars)
      for (int i = 2; i <= word.length; i++) {
        terms.add(word.substring(0, i));
      }
    }
    
    return terms;
  }

  /// Fast search using index
  List<FileIndexEntry> search(String query, {
    int limit = 100,
    FileType? fileType,
    bool searchMetadata = false,
  }) {
    if (query.isEmpty) return [];
    if (!_isIndexed) return [];
    
    final queryLower = query.toLowerCase();
    final queryTerms = queryLower.split(RegExp(r'\s+'));
    
    // Find matching file paths
    Set<String>? matchingPaths;
    
    for (final term in queryTerms) {
      if (term.isEmpty) continue;
      
      // Get paths that match this term
      final pathsForTerm = _searchIndex[term] ?? {};
      
      if (matchingPaths == null) {
        matchingPaths = Set.from(pathsForTerm);
      } else {
        // Intersection: all terms must match
        matchingPaths = matchingPaths.intersection(pathsForTerm);
      }
      
      if (matchingPaths.isEmpty) break;
    }
    
    if (matchingPaths == null || matchingPaths.isEmpty) {
      return [];
    }
    
    // Get file entries
    final results = <FileIndexEntry>[];
    for (final path in matchingPaths) {
      final entry = _fileIndex[path];
      if (entry == null) continue;
      
      // Filter by file type
      if (fileType != null && entry.type != fileType) continue;
      
      // Search in metadata if requested
      if (searchMetadata) {
        final metadata = _metadataCache[path];
        if (metadata != null) {
          final metadataStr = metadata.values.join(' ').toLowerCase();
          if (!metadataStr.contains(queryLower)) continue;
        }
      }
      
      results.add(entry);
      
      if (results.length >= limit) break;
    }
    
    // Sort by relevance (exact matches first)
    results.sort((a, b) {
      final aExact = a.name.toLowerCase().contains(queryLower) ? 0 : 1;
      final bExact = b.name.toLowerCase().contains(queryLower) ? 0 : 1;
      if (aExact != bExact) return aExact.compareTo(bExact);
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    
    return results;
  }

  /// Get files by directory
  List<FileIndexEntry> getFilesByDirectory(String directoryPath) {
    return _fileIndex.values
        .where((entry) => entry.parentPath == directoryPath)
        .toList()
      ..sort((a, b) {
        // Folders first
        if (a.isDirectory && !b.isDirectory) return -1;
        if (!a.isDirectory && b.isDirectory) return 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
  }

  /// Cache metadata for a file
  void cacheMetadata(String path, Map<String, dynamic> metadata) {
    _metadataCache[path] = metadata;
    
    // Update search index with metadata
    final entry = _fileIndex[path];
    if (entry != null) {
      final metadataStr = metadata.values.join(' ').toLowerCase();
      final terms = _tokenize(metadataStr);
      for (final term in terms) {
        _searchIndex.putIfAbsent(term, () => {}).add(path);
      }
    }
  }

  /// Get cached metadata
  Map<String, dynamic>? getMetadata(String path) {
    return _metadataCache[path];
  }

  /// Clear index
  void clearIndex() {
    _fileIndex.clear();
    _searchIndex.clear();
    _metadataCache.clear();
    _isIndexed = false;
    _totalFilesIndexed = 0;
    _lastIndexTime = null;
    print('FileIndexService: Index cleared');
  }

  /// Dispose
  void dispose() {
    _scanIsolate?.kill();
    _receivePort?.close();
    _indexProgressController.close();
  }
}

/// Isolate entry point for file scanning
void _scanFilesInIsolate(_IsolateParams params) async {
  final sendPort = params.sendPort;
  int filesProcessed = 0;
  final List<FileIndexEntry> batch = [];
  const batchSize = 100; // Send in batches
  
  try {
    final dir = Directory(params.rootPath);
    
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      try {
        final stat = await entity.stat();
        final path = entity.path;
        final name = path.split(Platform.pathSeparator).last;
        
        // Skip hidden files
        if (name.startsWith('.')) continue;
        
        final isDirectory = entity is Directory;
        final parentPath = Directory(path).parent.path;
        final parentFolder = parentPath.split(Platform.pathSeparator).last;
        
        final entry = FileIndexEntry(
          path: path,
          name: name,
          extension: isDirectory ? '' : name.split('.').last,
          size: isDirectory ? 0 : stat.size,
          modified: stat.modified,
          isDirectory: isDirectory,
          parentPath: parentPath,
          parentFolder: parentFolder,
          type: isDirectory ? FileType.folder : _getFileType(name),
        );
        
        batch.add(entry);
        filesProcessed++;
        
        // Send batch
        if (batch.length >= batchSize) {
          sendPort.send(List<FileIndexEntry>.from(batch));
          batch.clear();
        }
        
        // Send progress every 100 files
        if (filesProcessed % 100 == 0) {
          sendPort.send(_IsolateProgress(
            filesProcessed: filesProcessed,
            totalFiles: filesProcessed,
            currentPath: path,
          ));
        }
      } catch (e) {
        // Skip files that can't be accessed
        continue;
      }
    }
    
    // Send remaining batch
    if (batch.isNotEmpty) {
      sendPort.send(List<FileIndexEntry>.from(batch));
    }
    
    // Send completion
    sendPort.send(_IsolateComplete(totalFiles: filesProcessed));
    
  } catch (e) {
    sendPort.send(_IsolateError(error: e.toString()));
  }
}

/// File type enum
enum FileType {
  folder,
  image,
  video,
  document,
  pdf,
  excel,
  audio,
  archive,
  code,
  other,
}

FileType _getFileType(String filename) {
  final ext = filename.split('.').last.toLowerCase();
  
  if (['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp', 'svg'].contains(ext)) {
    return FileType.image;
  } else if (['mp4', 'avi', 'mov', 'wmv', 'flv', 'webm', 'mkv'].contains(ext)) {
    return FileType.video;
  } else if (['doc', 'docx', 'txt', 'rtf', 'odt'].contains(ext)) {
    return FileType.document;
  } else if (ext == 'pdf') {
    return FileType.pdf;
  } else if (['xls', 'xlsx', 'csv'].contains(ext)) {
    return FileType.excel;
  } else if (['mp3', 'wav', 'flac', 'aac', 'ogg'].contains(ext)) {
    return FileType.audio;
  } else if (['zip', 'rar', '7z', 'tar', 'gz'].contains(ext)) {
    return FileType.archive;
  } else if (['js', 'ts', 'dart', 'py', 'java', 'cpp', 'c', 'h', 'cs'].contains(ext)) {
    return FileType.code;
  }
  
  return FileType.other;
}

/// File index entry
class FileIndexEntry {
  final String path;
  final String name;
  final String extension;
  final int size;
  final DateTime modified;
  final bool isDirectory;
  final String parentPath;
  final String parentFolder;
  final FileType type;

  FileIndexEntry({
    required this.path,
    required this.name,
    required this.extension,
    required this.size,
    required this.modified,
    required this.isDirectory,
    required this.parentPath,
    required this.parentFolder,
    required this.type,
  });
}

/// Index progress
class IndexProgress {
  final IndexStatus status;
  final int filesProcessed;
  final int totalFiles;
  final String? currentPath;
  final String? error;

  IndexProgress({
    required this.status,
    this.filesProcessed = 0,
    this.totalFiles = 0,
    this.currentPath,
    this.error,
  });
}

enum IndexStatus {
  started,
  scanning,
  completed,
  error,
}

/// Isolate communication classes
class _IsolateParams {
  final String rootPath;
  final SendPort sendPort;

  _IsolateParams({
    required this.rootPath,
    required this.sendPort,
  });
}

class _IsolateProgress {
  final int filesProcessed;
  final int totalFiles;
  final String currentPath;

  _IsolateProgress({
    required this.filesProcessed,
    required this.totalFiles,
    required this.currentPath,
  });
}

class _IsolateComplete {
  final int totalFiles;

  _IsolateComplete({required this.totalFiles});
}

class _IsolateError {
  final String error;

  _IsolateError({required this.error});
}
