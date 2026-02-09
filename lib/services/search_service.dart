import 'dart:io';
import 'package:flutter/material.dart';
import '../models/file_item.dart';
import 'file_manager_service.dart';

enum SearchType {
  all,      // Search everything
  files,    // Search files only (name + metadata)
  folders,  // Search folders only (name)
}

enum SearchScope {
  currentDirectory,  // Search in current directory only
  allDrives,        // Search in all drives (C:, D:, etc.)
}

class SearchResult {
  final FileItem file;
  final String matchType; // 'filename', 'folder', 'metadata'
  final String matchedText;
  final Map<String, dynamic>? metadata;

  SearchResult({
    required this.file,
    required this.matchType,
    required this.matchedText,
    this.metadata,
  });
}

class SearchService {
  // Get limited files and folders in current directory (for initial display)
  static Future<List<SearchResult>> getInitialFiles({int limit = 20}) async {
    final results = <SearchResult>[];
    
    // Get current directory
    Directory? currentDir = FileManagerService.currentDirectory;
    if (currentDir == null) {
      currentDir = Directory.current;
    }
    
    print('SearchService: Loading initial ${limit} files from ${currentDir.path}');
    final startTime = DateTime.now();
    
    try {
      final entities = await currentDir.list().toList();
      
      // Separate folders and files
      final folders = <FileSystemEntity>[];
      final files = <FileSystemEntity>[];
      
      for (var entity in entities) {
        final name = entity.path.split(Platform.pathSeparator).last;
        if (name.startsWith('.')) continue; // Skip hidden
        
        if (entity is Directory) {
          folders.add(entity);
        } else {
          files.add(entity);
        }
      }
      
      // Add folders first (all folders)
      for (var entity in folders) {
        if (results.length >= limit) break;
        
        try {
          final name = entity.path.split(Platform.pathSeparator).last;
          final stat = await entity.stat();
          
          final fileItem = FileItem(
            name: name,
            icon: Icons.folder,
            type: 'Folder',
            size: 'Folder',
            dateModified: stat.modified,
            path: entity.path,
          );
          
          results.add(SearchResult(
            file: fileItem,
            matchType: 'folder',
            matchedText: name,
          ));
        } catch (e) {
          continue;
        }
      }
      
      // Add files (limited)
      final remainingSlots = limit - results.length;
      for (var i = 0; i < files.length && i < remainingSlots; i++) {
        try {
          final entity = files[i];
          final name = entity.path.split(Platform.pathSeparator).last;
          final stat = await entity.stat();
          final extension = name.split('.').last.toLowerCase();
          
          final fileItem = FileItem(
            name: name,
            icon: _getFileIcon(extension),
            type: _getFileType(extension),
            size: _formatFileSize(stat.size),
            dateModified: stat.modified,
            path: entity.path,
          );
          
          results.add(SearchResult(
            file: fileItem,
            matchType: 'filename',
            matchedText: name,
          ));
        } catch (e) {
          continue;
        }
      }
      
      final duration = DateTime.now().difference(startTime);
      final totalFiles = folders.length + files.length;
      print('SearchService: Loaded ${results.length} of ${totalFiles} items in ${duration.inMilliseconds}ms');
    } catch (e) {
      print('SearchService: Error loading files: $e');
    }
    
    return results;
  }

  // Search all files when user types query
  static Future<List<SearchResult>> searchInCurrentDirectory(String query) async {
    final results = <SearchResult>[];
    final searchQuery = query.toLowerCase().trim();
    
    if (searchQuery.isEmpty) return results;
    
    // Get current directory
    Directory? currentDir = FileManagerService.currentDirectory;
    if (currentDir == null) {
      currentDir = Directory.current;
    }
    
    print('SearchService: Searching for "$searchQuery" in ${currentDir.path}');
    final startTime = DateTime.now();
    
    try {
      final entities = await currentDir.list().toList();
      
      for (var entity in entities) {
        try {
          final name = entity.path.split(Platform.pathSeparator).last;
          
          // Skip hidden files
          if (name.startsWith('.')) continue;
          
          if (entity is Directory) {
            // Check folder name
            if (name.toLowerCase().contains(searchQuery)) {
              final stat = await entity.stat();
              final fileItem = FileItem(
                name: name,
                icon: Icons.folder,
                type: 'Folder',
                size: 'Folder',
                dateModified: stat.modified,
                path: entity.path,
              );
              
              results.add(SearchResult(
                file: fileItem,
                matchType: 'folder',
                matchedText: name,
              ));
            }
          } else if (entity is File) {
            bool matched = false;
            String matchType = '';
            String matchedText = '';
            Map<String, dynamic>? metadata;
            
            // Check filename
            if (name.toLowerCase().contains(searchQuery)) {
              matched = true;
              matchType = 'filename';
              matchedText = name;
            }
            
            // Check metadata if not matched by filename
            if (!matched) {
              try {
                metadata = await FileManagerService.readFileMetadata(entity.path);
                if (metadata != null) {
                  final searchableFields = [
                    metadata['eventName'],
                    metadata['division'],
                    metadata['description'],
                    ...(metadata['people'] as List? ?? []),
                    ...(metadata['tags'] as List? ?? []),
                  ];
                  
                  for (var field in searchableFields) {
                    if (field != null && field.toString().toLowerCase().contains(searchQuery)) {
                      matched = true;
                      matchType = 'metadata';
                      matchedText = field.toString();
                      break;
                    }
                  }
                }
              } catch (e) {
                // Skip metadata errors
              }
            }
            
            if (matched) {
              final stat = await entity.stat();
              final extension = name.split('.').last.toLowerCase();
              
              final fileItem = FileItem(
                name: name,
                icon: _getFileIcon(extension),
                type: _getFileType(extension),
                size: _formatFileSize(stat.size),
                dateModified: stat.modified,
                path: entity.path,
              );
              
              results.add(SearchResult(
                file: fileItem,
                matchType: matchType,
                matchedText: matchedText,
                metadata: metadata,
              ));
            }
          }
        } catch (e) {
          continue;
        }
      }
      
      final duration = DateTime.now().difference(startTime);
      print('SearchService: Found ${results.length} results in ${duration.inMilliseconds}ms');
    } catch (e) {
      print('SearchService: Error searching: $e');
    }
    
    // Sort: folders first, then files alphabetically
    results.sort((a, b) {
      if (a.matchType == 'folder' && b.matchType != 'folder') return -1;
      if (a.matchType != 'folder' && b.matchType == 'folder') return 1;
      return a.file.name.toLowerCase().compareTo(b.file.name.toLowerCase());
    });
    
    return results;
  }

  // Get all files and folders in current directory (with metadata) - DEPRECATED
  static Future<List<SearchResult>> getAllFilesInDirectory() async {
    final results = <SearchResult>[];
    
    // Get current directory
    Directory? currentDir = FileManagerService.currentDirectory;
    if (currentDir == null) {
      currentDir = Directory.current;
    }
    
    print('SearchService: Loading all files from ${currentDir.path}');
    final startTime = DateTime.now();
    
    try {
      final entities = await currentDir.list().toList();
      
      for (var entity in entities) {
        try {
          final name = entity.path.split(Platform.pathSeparator).last;
          
          // Skip hidden files
          if (name.startsWith('.')) continue;
          
          if (entity is Directory) {
            final stat = await entity.stat();
            final fileItem = FileItem(
              name: name,
              icon: Icons.folder,
              type: 'Folder',
              size: 'Folder',
              dateModified: stat.modified,
              path: entity.path,
            );
            
            results.add(SearchResult(
              file: fileItem,
              matchType: 'folder',
              matchedText: name,
            ));
          } else if (entity is File) {
            final stat = await entity.stat();
            final extension = name.split('.').last.toLowerCase();
            
            // Try to read metadata
            Map<String, dynamic>? metadata;
            try {
              metadata = await FileManagerService.readFileMetadata(entity.path);
            } catch (e) {
              // Skip metadata errors
            }
            
            final fileItem = FileItem(
              name: name,
              icon: _getFileIcon(extension),
              type: _getFileType(extension),
              size: _formatFileSize(stat.size),
              dateModified: stat.modified,
              path: entity.path,
            );
            
            results.add(SearchResult(
              file: fileItem,
              matchType: 'filename',
              matchedText: name,
              metadata: metadata,
            ));
          }
        } catch (e) {
          // Skip files that can't be accessed
          continue;
        }
      }
      
      final duration = DateTime.now().difference(startTime);
      print('SearchService: Loaded ${results.length} items in ${duration.inMilliseconds}ms');
    } catch (e) {
      print('SearchService: Error loading files: $e');
    }
    
    // Sort: folders first, then files alphabetically
    results.sort((a, b) {
      if (a.matchType == 'folder' && b.matchType != 'folder') return -1;
      if (a.matchType != 'folder' && b.matchType == 'folder') return 1;
      return a.file.name.toLowerCase().compareTo(b.file.name.toLowerCase());
    });
    
    return results;
  }

  // Search files and folders with metadata
  static Future<List<SearchResult>> search(
    String query, {
    String? searchPath,
    SearchType searchType = SearchType.all,
    SearchScope searchScope = SearchScope.currentDirectory,
    int maxResults = 50,
  }) async {
    if (query.trim().isEmpty) return [];
    
    final results = <SearchResult>[];
    final searchQuery = query.toLowerCase().trim();
    
    print('SearchService: Searching for "$searchQuery" (type: $searchType, scope: $searchScope, max: $maxResults)');
    final startTime = DateTime.now();
    
    try {
      if (searchScope == SearchScope.allDrives) {
        // Search in all drives
        await _searchAllDrives(searchQuery, results, searchType, maxResults);
      } else {
        // Search in current directory only
        Directory? searchDir;
        if (searchPath != null) {
          searchDir = Directory(searchPath);
        } else if (FileManagerService.currentDirectory != null) {
          searchDir = FileManagerService.currentDirectory!;
        } else {
          searchDir = Directory.current;
        }
        
        if (await searchDir.exists()) {
          await _searchDirectory(
            searchDir, 
            searchQuery, 
            results, 
            searchType: searchType,
            maxResults: maxResults,
            maxDepth: 2,
          );
        }
      }
      
      final duration = DateTime.now().difference(startTime);
      print('SearchService: Found ${results.length} results in ${duration.inMilliseconds}ms');
    } catch (e) {
      print('SearchService: Search error: $e');
    }
    
    // Sort results by relevance
    results.sort((a, b) {
      // Prioritize exact matches
      if (a.matchedText.toLowerCase() == searchQuery && 
          b.matchedText.toLowerCase() != searchQuery) return -1;
      if (b.matchedText.toLowerCase() == searchQuery && 
          a.matchedText.toLowerCase() != searchQuery) return 1;
      
      // Then by match type (filename > folder > metadata)
      final typeOrder = {'filename': 0, 'folder': 1, 'metadata': 2};
      final aOrder = typeOrder[a.matchType] ?? 3;
      final bOrder = typeOrder[b.matchType] ?? 3;
      if (aOrder != bOrder) return aOrder.compareTo(bOrder);
      
      // Finally alphabetically
      return a.file.name.toLowerCase().compareTo(b.file.name.toLowerCase());
    });
    
    return results;
  }
  
  static Future<void> _searchAllDrives(
    String query,
    List<SearchResult> results,
    SearchType searchType,
    int maxResults,
  ) async {
    // Get all available drives on Windows
    final drives = ['C:', 'D:', 'E:', 'F:', 'G:', 'H:'];
    
    for (var drive in drives) {
      if (results.length >= maxResults) break;
      
      final driveDir = Directory('$drive\\');
      if (await driveDir.exists()) {
        print('SearchService: Searching in $drive');
        
        // Search common user directories first for speed
        final commonPaths = [
          '$drive\\Users',
          '$drive\\Documents',
          '$drive\\Desktop',
          '$drive\\Downloads',
          '$drive\\Pictures',
          '$drive\\Videos',
        ];
        
        for (var path in commonPaths) {
          if (results.length >= maxResults) break;
          
          final dir = Directory(path);
          if (await dir.exists()) {
            await _searchDirectory(
              dir,
              query,
              results,
              searchType: searchType,
              maxResults: maxResults,
              maxDepth: 3, // Deeper search for all drives
            );
          }
        }
      }
    }
  }
  
  static Future<void> _searchDirectory(
    Directory dir,
    String query,
    List<SearchResult> results,
    {
      int currentDepth = 0, 
      int maxDepth = 2,
      SearchType searchType = SearchType.all,
      int maxResults = 50,
    }
  ) async {
    if (currentDepth >= maxDepth) return;
    if (results.length >= maxResults) return; // Stop if max results reached
    
    try {
      final entities = await dir.list().toList();
      
      for (var entity in entities) {
        if (results.length >= maxResults) break; // Stop if max results reached
        
        try {
          final name = entity.path.split(Platform.pathSeparator).last;
          final nameLower = name.toLowerCase();
          
          // Skip hidden files and system folders
          if (name.startsWith('.') || name == 'node_modules' || name == 'build' || 
              name == 'windows' || name == 'linux' || name == 'macos' || 
              name == 'android' || name == 'ios' || name == 'web') {
            continue;
          }
          
          if (entity is Directory) {
            // Only search folders if searchType allows
            if (searchType == SearchType.files) {
              // Still recurse but don't add folder to results
              await _searchDirectory(
                entity, 
                query, 
                results, 
                currentDepth: currentDepth + 1, 
                maxDepth: maxDepth,
                searchType: searchType,
                maxResults: maxResults,
              );
              continue;
            }
            
            // Check folder name
            if (nameLower.contains(query)) {
              final stat = await entity.stat();
              final fileItem = FileItem(
                name: name,
                icon: Icons.folder,
                type: 'Folder',
                size: 'Folder',
                dateModified: stat.modified,
                path: entity.path,
              );
              
              results.add(SearchResult(
                file: fileItem,
                matchType: 'folder',
                matchedText: name,
              ));
            }
            
            // Search subdirectories only if not at max depth
            if (currentDepth < maxDepth - 1) {
              await _searchDirectory(
                entity, 
                query, 
                results, 
                currentDepth: currentDepth + 1, 
                maxDepth: maxDepth,
                searchType: searchType,
                maxResults: maxResults,
              );
            }
                
          } else if (entity is File) {
            // Only search files if searchType allows
            if (searchType == SearchType.folders) {
              continue;
            }
            
            bool matched = false;
            String matchType = '';
            String matchedText = '';
            Map<String, dynamic>? metadata;
            
            // Check filename
            if (nameLower.contains(query)) {
              matched = true;
              matchType = 'filename';
              matchedText = name;
            }
            
            // Check metadata only if searching files and not already matched by filename
            // Skip metadata check for speed unless specifically searching for metadata
            if (!matched && searchType == SearchType.files) {
              try {
                metadata = await FileManagerService.readFileMetadata(entity.path);
                if (metadata != null) {
                  // Search in metadata fields
                  final searchableFields = [
                    metadata['eventName'],
                    metadata['division'],
                    metadata['description'],
                    ...(metadata['people'] as List? ?? []),
                    ...(metadata['tags'] as List? ?? []),
                  ];
                  
                  for (var field in searchableFields) {
                    if (field != null && field.toString().toLowerCase().contains(query)) {
                      matched = true;
                      matchType = 'metadata';
                      matchedText = field.toString();
                      break;
                    }
                  }
                }
              } catch (e) {
                // Skip metadata read errors
              }
            }
            
            if (matched) {
              final stat = await entity.stat();
              final extension = name.split('.').last.toLowerCase();
              final fileItem = FileItem(
                name: name,
                icon: _getFileIcon(extension),
                type: _getFileType(extension),
                size: _formatFileSize(stat.size),
                dateModified: stat.modified,
                path: entity.path,
              );
              
              results.add(SearchResult(
                file: fileItem,
                matchType: matchType,
                matchedText: matchedText,
                metadata: metadata,
              ));
            }
          }
        } catch (e) {
          // Skip files/folders that can't be accessed
          continue;
        }
      }
    } catch (e) {
      // Skip directories that can't be accessed
    }
  }
  
  static IconData _getFileIcon(String extension) {
    switch (extension) {
      case 'pdf':
        return Icons.picture_as_pdf;
      case 'doc':
      case 'docx':
        return Icons.description;
      case 'xls':
      case 'xlsx':
        return Icons.table_chart;
      case 'ppt':
      case 'pptx':
        return Icons.slideshow;
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'gif':
      case 'bmp':
        return Icons.image;
      case 'mp4':
      case 'avi':
      case 'mov':
      case 'wmv':
        return Icons.video_file;
      case 'mp3':
      case 'wav':
      case 'flac':
        return Icons.audio_file;
      case 'zip':
      case 'rar':
      case '7z':
        return Icons.archive;
      case 'txt':
        return Icons.text_snippet;
      case 'exe':
        return Icons.apps;
      default:
        return Icons.insert_drive_file;
    }
  }
  
  static String _getFileType(String extension) {
    switch (extension) {
      case 'pdf':
        return 'PDF Document';
      case 'doc':
      case 'docx':
        return 'Word Document';
      case 'xls':
      case 'xlsx':
        return 'Excel Spreadsheet';
      case 'jpg':
      case 'jpeg':
        return 'JPEG Image';
      case 'png':
        return 'PNG Image';
      case 'mp4':
        return 'MP4 Video';
      case 'txt':
        return 'Text Document';
      default:
        return '${extension.toUpperCase()} File';
    }
  }
  
  static String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}