import 'package:flutter/material.dart';

class MemoryCardWidget extends StatelessWidget {
  final bool showFront;
  final bool isMatched;
  final String emoji;
  final double hoverProgress;
  final VoidCallback onTap;

  const MemoryCardWidget({
    super.key,
    required this.showFront,
    required this.isMatched,
    required this.emoji,
    required this.onTap,
    required this.hoverProgress,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 123,
        height: 123,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (!showFront)
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x73000000),
                      blurRadius: 6,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/Images/png/memory_card.png',
                    fit: BoxFit.cover,
                   width: 123,
    height: 123,
                  ),
                ),
              ),

          if (showFront)
  SizedBox(
    width: 123,
    height: 123,
    child: Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isMatched
              ? Colors.greenAccent
              : Colors.transparent,
          width: 2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x73000000),
            blurRadius: 6,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Center(
        child: Text(
          emoji,
          style: const TextStyle(
            fontSize: 48,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  ),

            if (hoverProgress > 0 && hoverProgress < 1)
              SizedBox(
                width: 56,
                height: 56,
                child: CircularProgressIndicator(
                  value: hoverProgress,
                  strokeWidth: 5,
                  color: Colors.red,
                  backgroundColor: Colors.white24,
                ),
              ),
          ],
        ),
      ),
    );
  }
}