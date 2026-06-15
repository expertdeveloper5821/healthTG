import 'package:demo_p/core/constants/app_colors.dart';

import 'package:demo_p/features/auth/view/login_page.dart';
import 'package:flutter/material.dart';

class PermissionScreen extends StatefulWidget {
  const PermissionScreen({super.key});

  @override
  State<PermissionScreen> createState() => _PermissionScreenState();
}

class _PermissionScreenState extends State<PermissionScreen> {
  int currentIndex = 0;


  final List<Map<String, dynamic>> screens = [
    {
      "header": "Audio Permission",
      "icon": Icons.mic_rounded,
      "title": "Enable Camera Access",
      "subtitle":
          "Allow camera access to calibrate your\nposture and track movements during\ngameplay.",
    },
    {
      "header": "Microphone Permission",
      "icon": Icons.camera_alt_rounded,
      "title": "Enable Microphone Access",
      "subtitle":
          "Allow microphone access for voice\ninteractions and audio-based game\nactivities.",
    },
    {
      "header": "Location Permission",
      "icon": Icons.location_on_rounded,
      "title": "Enable Location Access",
      "subtitle":
          "Allow location access to provide a\npersonalized experience and\nregion-specific content.",
    },
    {
      "header": "Notification Permission",
      "icon": Icons.notifications_rounded,
      "title": "Enable Notifications",
      "subtitle":
          "Stay informed with activity reminders,\nachievements, and important updates.",
    },
  ];

  void _goNext() {
  if (currentIndex < screens.length - 1) {
    setState(() => currentIndex++);
  } else {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => const LoginPage(),
      ),
    );
  }
}

  // ── Colors ─────────────────────────────────────────────────────────────────
  static const _teal        = Color(0xFF38BBE1);
  static const _trackGrey   = Color(0xFFBEEDDF);
  

  @override
  Widget build(BuildContext context) {
    final data  = screens[currentIndex];
    final total = screens.length;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 34),

              // ── Step title ────────────────────────────────────────────────
              Text(
                data['header'] as String,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                  letterSpacing: 0.1,
                ),
              ),

              const SizedBox(height: 10),

              // ── Linear progress bar + "X/4" counter ───────────────────────
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (currentIndex + 1) / total,
                        backgroundColor: _trackGrey,
                        valueColor: const AlwaysStoppedAnimation<Color>(_teal),
                        minHeight: 5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${currentIndex + 1}/$total',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),

const SizedBox(height: 68),
           Center(
  child: Container(
    width: 194,
    height: 195,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: const Color(0x1A38BBE1), // #38BBE11A
    ),
    child: Center(
      child: Container(
        width: 154,
        height: 154,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: _teal,
        ),
        child: Center(
          child: Icon(
            data['icon'] as IconData,
            size: 58,
            color: Colors.white,
          ),
        ),
      ),
    ),
  ),
),

              const SizedBox(height: 52),

           
              Center(
                child: Text(
                  data['title'] as String,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 24,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                    height: 1.25,
                  ),
                ),
              ),

              const SizedBox(height: 16),

        
              Center(
                child: Text(
                  data['subtitle'] as String,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                    color:Color(0XFFA2A3A3),
                    height: 1.50,
                  ),
                ),
              ),

             
             const SizedBox(height: 60),

         
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _goNext,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _teal,
                    foregroundColor: Colors.white,
                    elevation: 0,
                   shape: const StadiumBorder(
        side: BorderSide(
          color: Color(0xFF5CD1AE),
          width: 1,
        ),
      ),
    ),
                  child: const Text(
                    'Allow',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 18),

   
             Center(
  child: GestureDetector(
    onTap: _goNext,
    child: const Text(
      'Skip',
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 16,
        fontWeight: FontWeight.w500,
        color: Colors.white,
        height: 1.5, // 150% line-height
        decoration: TextDecoration.underline,
        decorationColor: Colors.white,
      ),
    ),
  ),
),

              const SizedBox(height: 49),
            ],
          ),
        ),
      ),
    );
  }
}
