import 'dart:io';
import 'package:flutter/material.dart';
import '../models/file_item.dart';

class SystemService {
  // Get available drives (Windows)
  static List<SidebarItem> getSystemItems() {
    List<SidebarItem> items = [];
    
    // Quick Access
    items.add(SidebarItem('Quick access', Icons.star_outline, [
      SidebarSubItem('Desktop', Icons.desktop_windows, null, _getDesktopPath()),
      SidebarSubItem('Downloads', Icons.download, null, _getDownloadsPath()),
      SidebarSubItem('Documents', Icons.description, null, _getDocumentsPath()),
      SidebarSubItem('Pictures', Icons.image, null, _getPicturesPath()),
      SidebarSubItem('Music', Icons.music_note, null, _getMusicPath()),
      SidebarSubItem('Videos', Icons.video_library, null, _getVideosPath()),
    ]));

    // This PC - Drives
    List<SidebarSubItem> drives = [];
    
    // Get available drives
    for (String drive in _getAvailableDrives()) {
      IconData icon = Icons.storage;
      String label = drive;
      
      // Customize drive icons and labels
      if (drive.startsWith('C:')) {
        icon = Icons.computer;
        label = 'Local Disk (C:)';
      } else if (drive.startsWith('D:')) {
        icon = Icons.storage;
        label = 'Local Disk (D:)';
      } else {
        icon = Icons.usb;
        label = 'Removable Disk ($drive)';
      }
      
      drives.add(SidebarSubItem(label, icon, null, drive + Platform.pathSeparator));
    }
    
    items.add(SidebarItem('This PC', Icons.computer, drives));

    return items;
  }

  static List<String> _getAvailableDrives() {
    List<String> drives = [];
    
    // Check common drive letters
    for (int i = 65; i <= 90; i++) { // A to Z
      String drive = String.fromCharCode(i) + ':';
      try {
        Directory dir = Directory(drive + Platform.pathSeparator);
        if (dir.existsSync()) {
          drives.add(drive);
        }
      } catch (e) {
        // Drive not available
      }
    }
    
    return drives;
  }

  static String _getDesktopPath() {
    String username = Platform.environment['USERNAME'] ?? 'User';
    return 'C:\\Users\\$username\\Desktop';
  }

  static String _getDownloadsPath() {
    String username = Platform.environment['USERNAME'] ?? 'User';
    return 'C:\\Users\\$username\\Downloads';
  }

  static String _getDocumentsPath() {
    String username = Platform.environment['USERNAME'] ?? 'User';
    return 'C:\\Users\\$username\\Documents';
  }

  static String _getPicturesPath() {
    String username = Platform.environment['USERNAME'] ?? 'User';
    return 'C:\\Users\\$username\\Pictures';
  }

  static String _getMusicPath() {
    String username = Platform.environment['USERNAME'] ?? 'User';
    return 'C:\\Users\\$username\\Music';
  }

  static String _getVideosPath() {
    String username = Platform.environment['USERNAME'] ?? 'User';
    return 'C:\\Users\\$username\\Videos';
  }
}

class SidebarItem {
  final String title;
  final IconData icon;
  final List<SidebarSubItem> items;

  SidebarItem(this.title, this.icon, this.items);
}

class SidebarSubItem {
  final String title;
  final IconData icon;
  final Color? color;
  final String? path;

  SidebarSubItem(this.title, this.icon, this.color, [this.path]);
}