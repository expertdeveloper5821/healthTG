import 'package:flutter/material.dart';

class HomeColors {
  HomeColors._();

  static const Color headerGradientTop = Color(0xFF027CB6);
  static const Color headerGradientBottom = Color(0xFF0098E0);

  static const LinearGradient headerGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.424, 1.0],
    colors: [headerGradientTop, headerGradientBottom],
  );

  static const Color background = Color(0xFF161819);
  static const Color sectionTitle = Colors.white;
  static const Color seeAll = Color(0xFF7CA9D8);
  static const Color badgeBg = Color(0x33FFFFFF);
  static const Color badgeBorder = Color(0x61FFFFFF);
  static const Color avatarBorder = Color(0x87FFFFFF);
  static const Color avatarBg = Color(0x3DFFFFFF);
  static const Color navIconActive = Colors.white;
  static const Color navIconInactive = Color(0x87FFFFFF);
}
