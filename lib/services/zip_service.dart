import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as path;

class ZipService {
  /// Zip a folder or file
  static Future<String?> zipFolder({
    required String sourcePath,
    String? outputPath,
    Function(double)? onProgress,
  }) async {
    try {
      final source = Directory(sourcePath);
      
      // Check if source exists
      if (!await source.exists()) {
        final file = File(sourcePath);
        if (!await file.exists()) {
          throw Exception('Source not found: $sourcePath');
        }
        // If it's a file, zip the file
        return await _zipFile(sourcePath, outputPath, onProgress);
      }

      // Generate output path if not provided
      final output = outputPath ?? '${sourcePath}.zip';
      
      print('Starting zip operation...');
      print('Source: $sourcePath');
      print('Output: $output');

      // Create archive
      final archive = Archive();
      
      // Get all files in directory
      final files = await _getAllFiles(source);
      final totalFiles = files.length;
      var processedFiles = 0;

      print('Found $totalFiles files to compress');

      // Add files to archive
      for (final file in files) {
        final relativePath = path.relative(file.path, from: sourcePath);
        final bytes = await file.readAsBytes();
        
        final archiveFile = ArchiveFile(
          relativePath,
          bytes.length,
          bytes,
        );
        
        archive.addFile(archiveFile);
        
        processedFiles++;
        if (onProgress != null) {
          onProgress(processedFiles / totalFiles);
        }
        
        if (processedFiles % 10 == 0) {
          print('Compressed $processedFiles/$totalFiles files');
        }
      }

      // Encode to zip
      print('Encoding archive...');
      final zipEncoder = ZipEncoder();
      final zipData = zipEncoder.encode(archive);
      
      if (zipData == null) {
        throw Exception('Failed to encode archive');
      }

      // Write to file
      print('Writing zip file...');
      final outputFile = File(output);
      await outputFile.writeAsBytes(zipData);

      print('✓ Zip created successfully: $output');
      print('  Size: ${_formatBytes(zipData.length)}');
      
      return output;
    } catch (e) {
      print('Error zipping folder: $e');
      rethrow;
    }
  }

  /// Zip a single file
  static Future<String?> _zipFile(
    String filePath,
    String? outputPath,
    Function(double)? onProgress,
  ) async {
    try {
      final file = File(filePath);
      final fileName = path.basename(filePath);
      final output = outputPath ?? '${filePath}.zip';

      print('Zipping file: $fileName');

      // Read file
      final bytes = await file.readAsBytes();
      
      // Create archive with single file
      final archive = Archive();
      archive.addFile(ArchiveFile(fileName, bytes.length, bytes));

      // Encode
      final zipEncoder = ZipEncoder();
      final zipData = zipEncoder.encode(archive);
      
      if (zipData == null) {
        throw Exception('Failed to encode archive');
      }

      // Write
      final outputFile = File(output);
      await outputFile.writeAsBytes(zipData);

      if (onProgress != null) {
        onProgress(1.0);
      }

      print('✓ File zipped: $output');
      return output;
    } catch (e) {
      print('Error zipping file: $e');
      rethrow;
    }
  }

  /// Get all files in directory recursively
  static Future<List<File>> _getAllFiles(Directory dir) async {
    final files = <File>[];
    
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        files.add(entity);
      }
    }
    
    return files;
  }

  /// Unzip a file
  static Future<String?> unzipFile({
    required String zipPath,
    String? outputDir,
    Function(double)? onProgress,
  }) async {
    try {
      final zipFile = File(zipPath);
      
      if (!await zipFile.exists()) {
        throw Exception('Zip file not found: $zipPath');
      }

      // Generate output directory if not provided
      final output = outputDir ?? 
          path.join(
            path.dirname(zipPath),
            path.basenameWithoutExtension(zipPath),
          );

      print('Unzipping...');
      print('Source: $zipPath');
      print('Output: $output');

      // Read zip file
      final bytes = await zipFile.readAsBytes();
      
      // Decode archive
      final archive = ZipDecoder().decodeBytes(bytes);
      final totalFiles = archive.length;
      var processedFiles = 0;

      print('Found $totalFiles files in archive');

      // Extract files
      final outputDirectory = Directory(output);
      if (!await outputDirectory.exists()) {
        await outputDirectory.create(recursive: true);
      }

      for (final file in archive) {
        final filename = file.name;
        final filePath = path.join(output, filename);
        
        if (file.isFile) {
          final outFile = File(filePath);
          await outFile.create(recursive: true);
          await outFile.writeAsBytes(file.content as List<int>);
        } else {
          final dir = Directory(filePath);
          await dir.create(recursive: true);
        }

        processedFiles++;
        if (onProgress != null) {
          onProgress(processedFiles / totalFiles);
        }

        if (processedFiles % 10 == 0) {
          print('Extracted $processedFiles/$totalFiles files');
        }
      }

      print('✓ Unzip completed: $output');
      return output;
    } catch (e) {
      print('Error unzipping file: $e');
      rethrow;
    }
  }

  /// Format bytes to human readable string
  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(2)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}
