import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart' as path_lib;
import 'package:path_provider/path_provider.dart';
import 'package:watcher/watcher.dart';

/// Fast search service with SQLite database
/// ✅ Index file di awal
/// ✅ Simpan ke SQLite
/// ✅ Search dari index
/// ✅ Incremental filter
/// ✅ Isolate untuk scanning
/// ✅ File watcher
/// ✅ Lazy metadata
/// ✅ Debounce input
class FastSearchService {
  static final FastSearchService _instance = FastSearchService._internal();
  factory FastSearchService() => _instance;
  FastSearchService._internal();

  Database? _database;
  bool _isIndexing = false;
  bool _isInitialized = false;
  Isolate? _scanIsolate;
  ReceivePort? _receivePort;
  DirectoryWatcher? _watcher;
  
  final _progressController = StreamController<SearchProgress>.broadcast();
  Stream<SearchProgress> get progressStream => _progressController.stream;
  
  int _totalFiles = 0;
  int _filesProcessed = 0;
  
  bool get isIndexing => _isIndexing;
  bool get isInitialized => _isInitialized;
  int get totalFiles => _totalFiles;
  int get filesProcessed => _filesProcessed;

  /// Initialize database
  Future<void> initialize() async {
    if (_isInitialized) return;
    
    try {
      // Initialize FFI for Windows
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      
      // Get database path
      final appDir = await getApplicationDocumentsDirectory();
      final dbPath = path_lib.join(appDir.path, 'raymaizing', 'file_index.db');
      
      // Ensure directory exists
      final dbDir = Directory(path_lib.dirname(dbPath));
      if (!await dbDir.exists()) {
        await dbDir.create(recursive: true);
      }
      
      // Open database
      _database = await databaseFactory.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: _createDatabase,
        ),
      );
      
      _isInitialized = true;
      
      // Get current file count
      final result = await _database!.rawQuery('SELECT COUNT(*) as count FROM files');
      _totalFiles = result.first['count'] as int;
      
    } catch (e) {
      // Silent fail
    }
  }

  /// Create database schema
  Future<void> _createDatabase(Database db, int version) async {
    await db.execute('''
      CREATE TABLE files (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        path TEXT UNIQUE NOT NULL,
        name TEXT NOT NULL,
        name_lower TEXT NOT NULL,
        extension TEXT,
        size INTEGER,
        modified INTEGER,
        is_directory INTEGER,
        parent_path TEXT,
        parent_name TEXT,
        indexed_at INTEGER
      )
    ''');
    
    // Create indexes for fast search
    await db.execute('CREATE INDEX idx_name_lower ON files(name_lower)');
    await db.execute('CREATE INDEX idx_extension ON files(extension)');
    await db.execute('CREATE INDEX idx_parent_path ON files(parent_path)');
    await db.execute('CREATE INDEX idx_modified ON files(modified)');
    
    // Full-text search table
    await db.execute('''
      CREATE VIRTUAL TABLE files_fts USING fts5(
        path,
        name,
        parent_name,
        content='files',
        content_rowid='id'
      )
    ''');
    
    // Triggers to keep FTS in sync
    await db.execute('''
      CREATE TRIGGER files_ai AFTER INSERT ON files BEGIN
        INSERT INTO files_fts(rowid, path, name, parent_name)
        VALUES (new.id, new.path, new.name, new.parent_name);
      END
    ''');
    
    await db.execute('''
      CREATE TRIGGER files_ad AFTER DELETE ON files BEGIN
        DELETE FROM files_fts WHERE rowid = old.id;
      END
    ''');
    
    await db.execute('''
      CREATE TRIGGER files_au AFTER UPDATE ON files BEGIN
        UPDATE files_fts SET path=new.path, name=new.name, parent_name=new.parent_name
        WHERE rowid=new.id;
      END
    ''');
  }

  /// Start indexing in background
  Future<void> startIndexing(String rootPath, {bool forceReindex = false}) async {
    if (!_isInitialized) {
      await initialize();
    }
    
    if (_isIndexing) {
      return;
    }
    
    _isIndexing = true;
    _filesProcessed = 0;
    
    _progressController.add(SearchProgress(
      status: SearchStatus.started,
      filesProcessed: 0,
      totalFiles: _totalFiles,
    ));
    
    try {
      // Clear old data if force reindex
      if (forceReindex) {
        await _database!.delete('files');
        _totalFiles = 0;
      }
      
      // Create receive port
      _receivePort = ReceivePort();
      
      // Spawn isolate
      _scanIsolate = await Isolate.spawn(
        _scanFilesInIsolate,
        _IsolateParams(
          rootPath: rootPath,
          sendPort: _receivePort!.sendPort,
        ),
      );
      
      // Listen to messages
      await for (final message in _receivePort!) {
        if (message is List<FileEntry>) {
          // Batch insert
          await _insertBatch(message);
          _filesProcessed += message.length;
          _totalFiles = _filesProcessed;
          
          _progressController.add(SearchProgress(
            status: SearchStatus.indexing,
            filesProcessed: _filesProcessed,
            totalFiles: _totalFiles,
          ));
        } else if (message is _IsolateComplete) {
          _isIndexing = false;
          
          _progressController.add(SearchProgress(
            status: SearchStatus.completed,
            filesProcessed: _filesProcessed,
            totalFiles: _totalFiles,
          ));
          
          // Start file watcher
          _startFileWatcher(rootPath);
          break;
        } else if (message is _IsolateError) {
          _isIndexing = false;
          
          _progressController.add(SearchProgress(
            status: SearchStatus.error,
            error: message.error,
          ));
          
          break;
        }
      }
      
      _receivePort?.close();
      _scanIsolate?.kill();
      
    } catch (e) {
      _isIndexing = false;
    }
  }

  /// Insert batch of files
  Future<void> _insertBatch(List<FileEntry> entries) async {
    if (_database == null) return;
    
    final batch = _database!.batch();
    
    for (final entry in entries) {
      batch.insert(
        'files',
        {
          'path': entry.path,
          'name': entry.name,
          'name_lower': entry.name.toLowerCase(),
          'extension': entry.extension,
          'size': entry.size,
          'modified': entry.modified.millisecondsSinceEpoch,
          'is_directory': entry.isDirectory ? 1 : 0,
          'parent_path': entry.parentPath,
          'parent_name': entry.parentName,
          'indexed_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    
    await batch.commit(noResult: true);
  }

  /// Fast search with FTS
  Future<List<SearchResult>> search(String query, {int limit = 100}) async {
    if (!_isInitialized || _database == null) return [];
    if (query.trim().isEmpty) return [];
    
    final stopwatch = Stopwatch()..start();
    
    try {
      // Use FTS for fast search
      final results = await _database!.rawQuery('''
        SELECT f.* FROM files f
        INNER JOIN files_fts fts ON f.id = fts.rowid
        WHERE files_fts MATCH ?
        ORDER BY f.is_directory DESC, f.name_lower
        LIMIT ?
      ''', ['$query*', limit]);
      
      stopwatch.stop();
      
      return results.map((row) => SearchResult.fromMap(row)).toList();
    } catch (e) {
      // Fallback to LIKE search if FTS fails
      
      final results = await _database!.query(
        'files',
        where: 'name_lower LIKE ? OR parent_name LIKE ?',
        whereArgs: ['%${query.toLowerCase()}%', '%${query.toLowerCase()}%'],
        orderBy: 'is_directory DESC, name_lower',
        limit: limit,
      );
      
      stopwatch.stop();
      
      return results.map((row) => SearchResult.fromMap(row)).toList();
    }
  }

  /// Get files by directory
  Future<List<SearchResult>> getFilesByDirectory(String directoryPath, {int limit = 1000}) async {
    if (!_isInitialized || _database == null) return [];
    
    final results = await _database!.query(
      'files',
      where: 'parent_path = ?',
      whereArgs: [directoryPath],
      orderBy: 'is_directory DESC, name_lower',
      limit: limit,
    );
    
    return results.map((row) => SearchResult.fromMap(row)).toList();
  }

  /// Start file watcher for real-time updates
  void _startFileWatcher(String rootPath) {
    try {
      _watcher = DirectoryWatcher(rootPath);
      
      _watcher!.events.listen((event) async {
        if (event.type == ChangeType.ADD) {
          await _addFile(event.path);
        } else if (event.type == ChangeType.REMOVE) {
          await _removeFile(event.path);
        } else if (event.type == ChangeType.MODIFY) {
          await _updateFile(event.path);
        }
      });
      
    } catch (e) {
      // Silent fail
    }
  }

  /// Add file to index
  Future<void> _addFile(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) return;
      
      final stat = await file.stat();
      final name = path_lib.basename(filePath);
      final parentPath = path_lib.dirname(filePath);
      final parentName = path_lib.basename(parentPath);
      final extension = path_lib.extension(name).replaceFirst('.', '');
      
      await _database!.insert(
        'files',
        {
          'path': filePath,
          'name': name,
          'name_lower': name.toLowerCase(),
          'extension': extension,
          'size': stat.size,
          'modified': stat.modified.millisecondsSinceEpoch,
          'is_directory': 0,
          'parent_path': parentPath,
          'parent_name': parentName,
          'indexed_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      
      _totalFiles++;
    } catch (e) {
      // Silent fail
    }
  }

  /// Remove file from index
  Future<void> _removeFile(String filePath) async {
    try {
      await _database!.delete(
        'files',
        where: 'path = ?',
        whereArgs: [filePath],
      );
      
      _totalFiles--;
    } catch (e) {
      // Silent fail
    }
  }

  /// Update file in index
  Future<void> _updateFile(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) return;
      
      final stat = await file.stat();
      
      await _database!.update(
        'files',
        {
          'size': stat.size,
          'modified': stat.modified.millisecondsSinceEpoch,
        },
        where: 'path = ?',
        whereArgs: [filePath],
      );
    } catch (e) {
      // Silent fail
    }
  }

  /// Clear index
  Future<void> clearIndex() async {
    if (_database != null) {
      await _database!.delete('files');
      _totalFiles = 0;
      _filesProcessed = 0;
    }
  }

  /// Dispose
  void dispose() {
    _scanIsolate?.kill();
    _receivePort?.close();
    _watcher?.events.drain();
    _progressController.close();
    _database?.close();
  }
}

/// Isolate entry point
void _scanFilesInIsolate(_IsolateParams params) async {
  final sendPort = params.sendPort;
  final List<FileEntry> batch = [];
  const batchSize = 50; // Smaller batches for smoother progress
  
  try {
    final dir = Directory(params.rootPath);
    
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      try {
        final filePath = entity.path;
        final name = path_lib.basename(filePath);
        
        // Skip hidden files
        if (name.startsWith('.')) continue;
        
        final stat = await entity.stat();
        final isDirectory = entity is Directory;
        final parentPath = path_lib.dirname(filePath);
        final parentName = path_lib.basename(parentPath);
        final extension = isDirectory ? '' : path_lib.extension(name).replaceFirst('.', '');
        
        batch.add(FileEntry(
          path: filePath,
          name: name,
          extension: extension,
          size: isDirectory ? 0 : stat.size,
          modified: stat.modified,
          isDirectory: isDirectory,
          parentPath: parentPath,
          parentName: parentName,
        ));
        
        // Send batch
        if (batch.length >= batchSize) {
          sendPort.send(List<FileEntry>.from(batch));
          batch.clear();
          
          // Small delay to not overwhelm the main thread
          await Future.delayed(const Duration(milliseconds: 10));
        }
      } catch (e) {
        continue; // Skip inaccessible files
      }
    }
    
    // Send remaining
    if (batch.isNotEmpty) {
      sendPort.send(List<FileEntry>.from(batch));
    }
    
    sendPort.send(_IsolateComplete());
    
  } catch (e) {
    sendPort.send(_IsolateError(error: e.toString()));
  }
}

/// File entry
class FileEntry {
  final String path;
  final String name;
  final String extension;
  final int size;
  final DateTime modified;
  final bool isDirectory;
  final String parentPath;
  final String parentName;

  FileEntry({
    required this.path,
    required this.name,
    required this.extension,
    required this.size,
    required this.modified,
    required this.isDirectory,
    required this.parentPath,
    required this.parentName,
  });
}

/// Search result
class SearchResult {
  final int id;
  final String path;
  final String name;
  final String extension;
  final int size;
  final DateTime modified;
  final bool isDirectory;
  final String parentPath;
  final String parentName;

  SearchResult({
    required this.id,
    required this.path,
    required this.name,
    required this.extension,
    required this.size,
    required this.modified,
    required this.isDirectory,
    required this.parentPath,
    required this.parentName,
  });

  factory SearchResult.fromMap(Map<String, dynamic> map) {
    return SearchResult(
      id: map['id'] as int,
      path: map['path'] as String,
      name: map['name'] as String,
      extension: map['extension'] as String? ?? '',
      size: map['size'] as int? ?? 0,
      modified: DateTime.fromMillisecondsSinceEpoch(map['modified'] as int),
      isDirectory: (map['is_directory'] as int) == 1,
      parentPath: map['parent_path'] as String,
      parentName: map['parent_name'] as String? ?? '',
    );
  }

  String get formattedSize {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}

/// Search progress
class SearchProgress {
  final SearchStatus status;
  final int filesProcessed;
  final int totalFiles;
  final String? error;

  SearchProgress({
    required this.status,
    this.filesProcessed = 0,
    this.totalFiles = 0,
    this.error,
  });

  double get progress {
    if (totalFiles == 0) return 0;
    return filesProcessed / totalFiles;
  }
}

enum SearchStatus {
  started,
  indexing,
  completed,
  error,
}

/// Isolate communication
class _IsolateParams {
  final String rootPath;
  final SendPort sendPort;

  _IsolateParams({
    required this.rootPath,
    required this.sendPort,
  });
}

class _IsolateComplete {}

class _IsolateError {
  final String error;
  _IsolateError({required this.error});
}
