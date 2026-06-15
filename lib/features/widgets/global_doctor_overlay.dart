import 'package:flutter/material.dart';

class GlobalDoctorOverlay extends StatefulWidget {
  const GlobalDoctorOverlay({super.key});

  @override
  State<GlobalDoctorOverlay> createState() => _GlobalDoctorOverlayState();
}

class _GlobalDoctorOverlayState extends State<GlobalDoctorOverlay> {
  bool _isExpanded = false;
  bool _isOnLeft = false; // false = right edge (default)
  bool _isDragging = false;
  double _top = 530.0;
  double _left = 0.0;
  bool _initialized = false;

  static const double _collapsedW = 90.0;
  static const double _collapsedH = 70.0;
  static const double _expandedW = 130.0;
  static const double _expandedH = 130.0;

  double get _w => _isExpanded ? _expandedW : _collapsedW;
  double get _h => _isExpanded ? _expandedH : _collapsedH;

  double _calcLeft(double screenW,
      {required bool expanded, required bool onLeft}) {
    final overhang = expanded ? 7.0 : 12.0;
    final w = expanded ? _expandedW : _collapsedW;
    return onLeft ? -overhang : screenW - w + overhang;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    // Set initial position once: right edge, collapsed.
    if (!_initialized) {
      _left = _calcLeft(size.width, expanded: false, onLeft: false);
      _initialized = true;
    }

    // Instant updates while dragging; smooth 300 ms snap on release.
    final dur =
        _isDragging ? Duration.zero : const Duration(milliseconds: 300);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedPositioned(
          duration: dur,
          curve: Curves.easeOut,
          left: _left,
          top: _top,
          width: _w,
          height: _h,
          child: GestureDetector(
            // ── drag ──────────────────────────────────────────────────────
            onPanStart: (_) => setState(() => _isDragging = true),
            onPanUpdate: (d) => setState(() {
              _left += d.delta.dx;
              _top += d.delta.dy;
            }),
            onPanEnd: (_) {
              final center = _left + _w / 2;
              final goLeft = center < size.width / 2;
              setState(() {
                _isDragging = false;
                _isOnLeft = goLeft;
                _left = _calcLeft(size.width,
                    expanded: _isExpanded, onLeft: goLeft);
                _top = _top.clamp(20.0, size.height - _h - 110.0);
              });
            },
            // ── tap: toggle expand / collapse ─────────────────────────────
            onTap: () {
              final newExpanded = !_isExpanded;
              setState(() {
                _isExpanded = newExpanded;
                _left = _calcLeft(size.width,
                    expanded: newExpanded, onLeft: _isOnLeft);
              });
            },
            // ── UI ────────────────────────────────────────────────────────
            child: TweenAnimationBuilder<double>(
              // Animates scaleX: 1.0 (normal) ↔ -1.0 (flipped)
              tween: Tween(begin: 1.0, end: _isOnLeft ? -1.0 : 1.0),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
              builder: (_, scaleX, __) => Transform.scale(
                scaleX: scaleX,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Side capsule — visible only when collapsed
                    if (!_isExpanded)
                      Image.asset(
                        'assets/Images/png/side_overlap.png',
                        width: _collapsedW,
                        height: _collapsedH,
                      ),

                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                      width: _isExpanded ? 110.0 : 55.0,
                      height: _isExpanded ? 110.0 : 55.0,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(
                            _isExpanded ? 12.0 : 55.0),
                        border: Border.all(color: Colors.white, width: 2),
                        image: const DecorationImage(
                          image: AssetImage('assets/Images/png/doctor.png'),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
