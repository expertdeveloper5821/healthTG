import 'package:flutter/material.dart';

class HomeTextStyles {
  HomeTextStyles._();

  static const TextStyle greetingSmall = TextStyle(
    fontFamily: 'Inter',
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: Color(0xB3FFFFFF),
    height: 1.3,
  );

  static const TextStyle userName = TextStyle(
    fontFamily: 'Inter',
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: Colors.white,
    height: 1.2,
  );

  static const TextStyle badgeLabel = TextStyle(
    fontFamily: 'Inter',
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: Colors.white,
    letterSpacing: 0.5,
    height: 1,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontFamily: 'Inter',
    fontSize: 15.5,
    fontWeight: FontWeight.w400,
    color: Colors.white,
    letterSpacing: 0.5,
    height: 1,
  );

  static const TextStyle seeAll = TextStyle(
    fontFamily: 'Inter',
    fontSize: 14.5,
    fontWeight: FontWeight.w600,
    color: Color(0xFF7CA9D8),
    height: 1,
  );

  static const TextStyle gameTileTitle = TextStyle(
    fontFamily: 'Inter',
    color: Colors.white,
    fontSize: 18,
    fontWeight: FontWeight.bold,
  );

  static const TextStyle gameTilePlay = TextStyle(
    fontFamily: 'Inter',
    color: Color(0xB3FFFFFF),
    fontWeight: FontWeight.w600,
    fontSize: 13,
  );
}
