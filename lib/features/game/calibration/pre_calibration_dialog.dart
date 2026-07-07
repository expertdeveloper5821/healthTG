import 'package:flutter/material.dart';

class PreCalibrationDialog extends StatelessWidget {
  const PreCalibrationDialog({super.key});

  /// Returns true when OK is pressed
  static Future<bool> show(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.7),
      builder: (_) => const PreCalibrationDialog(),
    );

    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        width: 331,
        height: 177,
        decoration: BoxDecoration(
          color: const Color(0xFF080808),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: const Color(0x4DFFFFFF),
            width: 1,
          ),
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                16,
                35,
                16,
                18,
              ),
              child: Column(
                children: [
                const Spacer(),

const Text(
  "Before you play-set up your camera",

  style: TextStyle(
    fontFamily: "Mulish",
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: Colors.white,
  ),
),

const SizedBox(height: 8),

 Text(
  "We need to check your position before starting the game",
  textAlign: TextAlign.center,
  style: TextStyle(
    fontFamily: "Mulish",
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: Colors.white.withValues(alpha: 0.6),
    height: 1.5,
  ),
),

const Spacer(),
                  const Spacer(),

                  SizedBox(
                    width: 98,
                    height: 31,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context, true);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0094DA),
                        elevation: 0,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      child: const Text(
                        "OK",
                        style: TextStyle(
                          fontFamily: "Mulish",
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Positioned(
              top: 10,
              right: 10,
              child: GestureDetector(
                onTap: () {
                  Navigator.pop(context, false);
                },
                child: const Icon(
                  Icons.close,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}