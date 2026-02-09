import 'package:flutter/material.dart';

class FileItem {
  final String name;
  final IconData icon;
  final String type;
  final String size;
  final DateTime dateModified;
  final String path;

  FileItem({
    required this.name,
    required this.icon,
    required this.type,
    required this.size,
    required this.dateModified,
    required this.path,
  });
}