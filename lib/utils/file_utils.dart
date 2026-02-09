import 'package:flutter/material.dart';

class FileUtils {
  static Color getFileIconColor(String type) {
    switch (type.toLowerCase()) {
      case 'folder':
        return const Color(0xFF0A84FF);
      case 'pdf document':
        return const Color(0xFFFF453A);
      case 'powerpoint':
        return const Color(0xFFFF9F0A);
      case 'excel':
        return const Color(0xFF32D74B);
      case 'jpeg image':
        return const Color(0xFF5E5CE6);
      case 'zip archive':
        return const Color(0xFF8E8E93);
      default:
        return const Color(0xFF8E8E93);
    }
  }

  static String formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    
    if (difference.inDays == 0) {
      return 'Today';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }
}