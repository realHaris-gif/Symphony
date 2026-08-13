import 'package:flutter/material.dart';

class SymphonyTypography {
  static const String pixelify = 'PixelifySans';
  static const String pressStart = 'PressStart2P';
  static const String vt323 = 'VT323';

  // 1. Display / Retro Titles (Press Start 2P)
  static TextStyle displayTitle({double fontSize = 22, Color color = Colors.white}) {
    return TextStyle(
      fontFamily: pressStart,
      fontSize: fontSize,
      color: color,
      letterSpacing: 1.2,
      fontWeight: FontWeight.bold,
    );
  }

  // 2. Section Titles (Press Start 2P)
  static TextStyle sectionTitle({double fontSize = 13, Color color = Colors.white}) {
    return TextStyle(
      fontFamily: pressStart,
      fontSize: fontSize,
      color: color,
      letterSpacing: 1.0,
    );
  }

  // 3. Body Text (Pixelify Sans)
  static TextStyle body({double fontSize = 15, Color color = Colors.white, FontWeight fontWeight = FontWeight.normal}) {
    return TextStyle(
      fontFamily: pixelify,
      fontSize: fontSize,
      color: color,
      fontWeight: fontWeight,
      height: 1.3,
    );
  }

  // 4. User Names & Resonance States (Pixelify Sans)
  static TextStyle userName({double fontSize = 16, Color color = Colors.white}) {
    return TextStyle(
      fontFamily: pixelify,
      fontSize: fontSize,
      color: color,
      fontWeight: FontWeight.w600,
    );
  }

  static TextStyle resonanceState({double fontSize = 13, Color color = const Color(0xFF10B981)}) {
    return TextStyle(
      fontFamily: pixelify,
      fontSize: fontSize,
      color: color,
      fontWeight: FontWeight.w500,
    );
  }

  // 5. Button Text
  static TextStyle buttonPixel({double fontSize = 12, Color color = Colors.white}) {
    return TextStyle(
      fontFamily: pressStart,
      fontSize: fontSize,
      color: color,
      letterSpacing: 1.0,
    );
  }

  static TextStyle buttonBody({double fontSize = 14, Color color = Colors.white}) {
    return TextStyle(
      fontFamily: pixelify,
      fontSize: fontSize,
      color: color,
      fontWeight: FontWeight.bold,
    );
  }

  // 6. Technical / Numeric / Timers / IDs (VT323)
  static TextStyle technical({double fontSize = 18, Color color = const Color(0xFF10B981)}) {
    return TextStyle(
      fontFamily: vt323,
      fontSize: fontSize,
      color: color,
      letterSpacing: 1.5,
    );
  }

  static TextStyle timestamp({double fontSize = 13, Color color = Colors.grey}) {
    return TextStyle(
      fontFamily: vt323,
      fontSize: fontSize,
      color: color,
      letterSpacing: 1.0,
    );
  }

  static TextStyle symphonyId({double fontSize = 14, Color color = const Color(0xFF10B981)}) {
    return TextStyle(
      fontFamily: vt323,
      fontSize: fontSize,
      color: color,
      letterSpacing: 2.0,
      fontWeight: FontWeight.bold,
    );
  }
}