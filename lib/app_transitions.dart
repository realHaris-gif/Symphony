import 'dart:ui';
import 'package:flutter/material.dart';

class AppTransitions {
  /// Creates a smooth iOS-style fade and subtle slide route transition
  static Route<T> smoothRoute<T>(Widget page) {
    return PageRouteBuilder<T>(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        // Subtle upward slide coupled with a smooth opacity fade
        const beginOffset = Offset(0.0, 0.04);
        const endOffset = Offset.zero;
        const curve = Curves.easeOutCubic;

        var slideTween = Tween(begin: beginOffset, end: endOffset)
            .chain(CurveTween(curve: curve));
        var fadeTween = Tween<double>(begin: 0.0, end: 1.0)
            .chain(CurveTween(curve: curve));

        return FadeTransition(
          opacity: animation.drive(fadeTween),
          child: SlideTransition(
            position: animation.drive(slideTween),
            child: child,
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 280),
    );
  }
}