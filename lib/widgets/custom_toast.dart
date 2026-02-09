import 'package:flutter/material.dart';
import 'dart:ui';

/// Custom Toast Widget - Reusable component with strong glassmorphism effect
class CustomToast extends StatefulWidget {
  final String message;
  final Color backgroundColor;
  final Color textColor;
  final ToastGravity gravity;
  final VoidCallback onDismiss;
  final IconData? icon;

  const CustomToast({
    super.key,
    required this.message,
    required this.backgroundColor,
    required this.textColor,
    required this.gravity,
    required this.onDismiss,
    this.icon,
  });

  @override
  State<CustomToast> createState() => _CustomToastState();
}

class _CustomToastState extends State<CustomToast>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.5),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final alignment = widget.gravity == ToastGravity.top
        ? Alignment.topCenter
        : widget.gravity == ToastGravity.center
            ? Alignment.center
            : Alignment.bottomCenter;

    final margin = widget.gravity == ToastGravity.top
        ? const EdgeInsets.only(top: 50)
        : widget.gravity == ToastGravity.center
            ? EdgeInsets.zero
            : const EdgeInsets.only(bottom: 50);

    return Positioned.fill(
      child: IgnorePointer(
        ignoring: false,
        child: Align(
          alignment: alignment,
          child: Container(
            margin: margin,
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: Material(
                  color: Colors.transparent,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(100), // Full rounded (pill shape)
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), // Stronger blur
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          // Ultra glassmorphism effect
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              widget.backgroundColor.withOpacity(0.25), // More transparent
                              widget.backgroundColor.withOpacity(0.15), // Even more transparent
                            ],
                          ),
                          borderRadius: BorderRadius.circular(100),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.4), // Stronger border
                            width: 2,
                          ),
                          boxShadow: [
                            // Outer glow
                            BoxShadow(
                              color: widget.backgroundColor.withOpacity(0.4),
                              blurRadius: 30,
                              spreadRadius: 2,
                              offset: const Offset(0, 8),
                            ),
                            // Inner shadow for depth
                            BoxShadow(
                              color: Colors.white.withOpacity(0.1),
                              blurRadius: 10,
                              offset: const Offset(-2, -2),
                            ),
                            // Dark shadow for contrast
                            BoxShadow(
                              color: Colors.black.withOpacity(0.3),
                              blurRadius: 25,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.icon != null) ...[
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Colors.white.withOpacity(0.3),
                                      Colors.white.withOpacity(0.1),
                                    ],
                                  ),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.3),
                                    width: 1,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: widget.backgroundColor.withOpacity(0.3),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  widget.icon,
                                  color: widget.textColor,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                            ],
                            Text(
                              widget.message,
                              style: TextStyle(
                                color: widget.textColor,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withOpacity(0.5),
                                    offset: const Offset(0, 2),
                                    blurRadius: 4,
                                  ),
                                  Shadow(
                                    color: widget.backgroundColor.withOpacity(0.5),
                                    offset: const Offset(0, 0),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum ToastGravity {
  top,
  center,
  bottom,
}
