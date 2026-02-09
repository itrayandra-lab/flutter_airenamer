import 'package:flutter/material.dart';
import '../widgets/custom_toast.dart';

/// Toast Utility - Helper untuk menampilkan toast
class ToastUtils {
  static OverlayEntry? _currentToast;

  /// Show toast notification
  static void showToast(
    BuildContext context, {
    required String message,
    Color backgroundColor = Colors.black87,
    Color textColor = Colors.white,
    Duration duration = const Duration(seconds: 2),
    ToastGravity gravity = ToastGravity.bottom,
    IconData? icon,
  }) {
    // Remove existing toast if any
    _currentToast?.remove();
    _currentToast = null;

    final overlay = Overlay.of(context);
    
    _currentToast = OverlayEntry(
      builder: (context) => CustomToast(
        message: message,
        backgroundColor: backgroundColor,
        textColor: textColor,
        gravity: gravity,
        icon: icon,
        onDismiss: () {
          _currentToast?.remove();
          _currentToast = null;
        },
      ),
    );

    overlay.insert(_currentToast!);

    // Auto dismiss after duration
    Future.delayed(duration, () {
      _currentToast?.remove();
      _currentToast = null;
    });
  }

  /// Show success toast (green)
  static void showSuccess(
    BuildContext context, {
    required String message,
    Duration duration = const Duration(seconds: 2),
    ToastGravity gravity = ToastGravity.bottom,
  }) {
    showToast(
      context,
      message: message,
      backgroundColor: const Color(0xFF34C759),
      textColor: Colors.white,
      duration: duration,
      gravity: gravity,
      icon: Icons.check_circle,
    );
  }

  /// Show error toast (red)
  static void showError(
    BuildContext context, {
    required String message,
    Duration duration = const Duration(seconds: 3),
    ToastGravity gravity = ToastGravity.bottom,
  }) {
    showToast(
      context,
      message: message,
      backgroundColor: const Color(0xFFFF453A),
      textColor: Colors.white,
      duration: duration,
      gravity: gravity,
      icon: Icons.error,
    );
  }

  /// Show warning toast (orange)
  static void showWarning(
    BuildContext context, {
    required String message,
    Duration duration = const Duration(seconds: 2),
    ToastGravity gravity = ToastGravity.bottom,
  }) {
    showToast(
      context,
      message: message,
      backgroundColor: const Color(0xFFFF9F0A),
      textColor: Colors.white,
      duration: duration,
      gravity: gravity,
      icon: Icons.warning,
    );
  }

  /// Show info toast (blue)
  static void showInfo(
    BuildContext context, {
    required String message,
    Duration duration = const Duration(seconds: 2),
    ToastGravity gravity = ToastGravity.bottom,
  }) {
    showToast(
      context,
      message: message,
      backgroundColor: const Color(0xFF0A84FF),
      textColor: Colors.white,
      duration: duration,
      gravity: gravity,
      icon: Icons.info,
    );
  }

  /// Cancel current toast
  static void cancel() {
    _currentToast?.remove();
    _currentToast = null;
  }
}
