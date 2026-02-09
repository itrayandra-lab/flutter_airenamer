import 'dart:io';
import '../services/hive_search_service.dart';

/// Utility to clean up database entries with invalid paths
class DatabaseCleaner {
  static Future<void> cleanInvalidPaths() async {
    final searchService = HiveSearchService();
    await searchService.initialize();
    
    final fileBox = searchService.fileBox;
    if (fileBox == null) {
      print('Database not initialized');
      return;
    }
    
    print('Starting database cleanup...');
    int totalFiles = fileBox.length;
    int invalidCount = 0;
    int fixedCount = 0;
    
    final entriesToFix = <String, FileEntry>[];
    final keysToDelete = <String>[];
    
    // Find invalid entries
    for (final entry in fileBox.values) {
      // Check for double extensions or invalid characters
      if (entry.path.contains(RegExp(r'\.\w{3,4}4$'))) {
        // Has double extension like .mp44, .jpg4, etc.
        print('Found invalid path: ${entry.path}');
        invalidCount++;
        
        // Try to fix the path
        final fixedPath = entry.path.replaceAll(RegExp(r'(\.\w{3,4})4$'), r'\$1');
        
        // Check if fixed file exists
        final file = File(fixedPath);
        if (await file.exists()) {
          print('  → Fixed to: $fixedPath');
          
          // Create corrected entry
          final fixedEntry = FileEntry(
            path: fixedPath,
            name: entry.name.replaceAll(RegExp(r'(\.\w{3,4})4$'), r'\$1'),
            extension: entry.extension,
            size: entry.size,
            modified: entry.modified,
            isDirectory: entry.isDirectory,
            parentPath: entry.parentPath,
            parentName: entry.parentName,
            metadata: entry.metadata,
          );
          
          entriesToFix[fixedPath] = fixedEntry;
          keysToDelete.add(entry.path);
          fixedCount++;
        } else {
          print('  → File not found, will delete entry');
          keysToDelete.add(entry.path);
        }
      }
      
      // Check if file still exists
      if (!entry.isDirectory) {
        final file = File(entry.path);
        if (!await file.exists()) {
          print('File no longer exists: ${entry.path}');
          keysToDelete.add(entry.path);
          invalidCount++;
        }
      }
    }
    
    // Apply fixes
    print('\nApplying fixes...');
    for (final key in keysToDelete) {
      await fileBox.delete(key);
    }
    
    for (final entry in entriesToFix.entries) {
      await fileBox.put(entry.key, entry.value);
    }
    
    print('\n=== Cleanup Summary ===');
    print('Total files: $totalFiles');
    print('Invalid entries found: $invalidCount');
    print('Fixed entries: $fixedCount');
    print('Deleted entries: ${keysToDelete.length - fixedCount}');
    print('Final count: ${fileBox.length}');
    print('======================\n');
  }
  
  /// Remove all entries that don't exist on disk
  static Future<void> removeNonExistentFiles() async {
    final searchService = HiveSearchService();
    await searchService.initialize();
    
    final fileBox = searchService.fileBox;
    if (fileBox == null) {
      print('Database not initialized');
      return;
    }
    
    print('Checking for non-existent files...');
    int totalFiles = fileBox.length;
    int removedCount = 0;
    
    final keysToDelete = <String>[];
    
    for (final entry in fileBox.values) {
      if (!entry.isDirectory) {
        final file = File(entry.path);
        if (!await file.exists()) {
          keysToDelete.add(entry.path);
          removedCount++;
        }
      } else {
        final dir = Directory(entry.path);
        if (!await dir.exists()) {
          keysToDelete.add(entry.path);
          removedCount++;
        }
      }
    }
    
    // Delete non-existent entries
    for (final key in keysToDelete) {
      await fileBox.delete(key);
    }
    
    print('\n=== Cleanup Summary ===');
    print('Total files: $totalFiles');
    print('Removed: $removedCount');
    print('Remaining: ${fileBox.length}');
    print('======================\n');
  }
}
