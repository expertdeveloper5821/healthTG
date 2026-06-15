import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../calibration/game_calibration_service.dart';
import '../services/camera_services.dart';
import '../widgets/camera_preview_box.dart';
import 'memory_card_widget.dart';

class MemoryGameScreen extends StatefulWidget {
  final bool isPaused;
  final GameCalibrationService? safetyMonitor;
  const MemoryGameScreen({super.key, this.isPaused = false, this.safetyMonitor});

  @override
  State<MemoryGameScreen> createState() => _MemoryGameScreenState();
}

class _MemoryGameScreenState extends State<MemoryGameScreen> {
  final CameraServices _cameraServices = CameraServices();

  Offset _leftCursor = Offset.zero;
  Offset _rightCursor = Offset.zero;
  bool _isCameraExpanded = false;
  int? _hoveredIndex;
  double _hoverProgress = 0;
  Timer? _hoverProgressTimer;

  int? _lastHoveredIndex;
  Timer? _hoverCooldown;

  static const List<String> _emojis = ['🍎', '🍇', '🍒'];

  late List<String> _gameItems;
  late List<bool> _revealed;
  late List<bool> _matched;

  int? _firstIndex;
  int? _secondIndex;
  bool _isBusy = false;

  int _moves = 0;
  int _score = 0;
  int _elapsedSeconds = 0;
  Timer? _gameTimer;

  Timer? _pinchCooldown;
  static const int _columnCount = 2;
  static const double _hPad = 16.0;
  static const double _hoverDurationSec = 3.0;
  static const int _hoverTickMs = 50;

  // Measures the grid's actual screen position for accurate cursor-to-card mapping.
  final GlobalKey _gridKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _initializeGame();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    _cameraServices.safetyMonitor = widget.safetyMonitor;
    await _cameraServices.initialize();

    // Widget may have been disposed while the camera was initializing.
    if (!mounted) return;

    _cameraServices.onPinch = _handlePinch;

    _cameraServices.onCursorsMove = (leftPos, rightPos) {
      if (!mounted) return;
      setState(() {
        _leftCursor = leftPos;
        _rightCursor = rightPos;
      });
      if (widget.isPaused) return;
      _evaluateHover();
    };

    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant MemoryGameScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isPaused && widget.isPaused) {
      _resetHover();
    }
    if (oldWidget.safetyMonitor != widget.safetyMonitor) {
      _cameraServices.safetyMonitor = widget.safetyMonitor;
    }
  }

  void _initializeGame() {
    _gameItems = [..._emojis, ..._emojis]..shuffle(Random());
    _revealed = List.filled(_gameItems.length, false);
    _matched = List.filled(_gameItems.length, false);
    _firstIndex = null;
    _secondIndex = null;
    _isBusy = false;
    _elapsedSeconds = 0;
    _startTimer();
  }

  void _startTimer() {
    _gameTimer?.cancel();
    _gameTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || widget.isPaused) return;
      setState(() => _elapsedSeconds++);
    });
  }

  String _formatTime() {
    final m = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  int? _indexFromPosition(Offset pos) {
    if (pos == Offset.zero) return null;

    final RenderBox? box =
        _gridKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;

    final Offset origin = box.localToGlobal(Offset.zero);
    final Size size = box.size;

    // Match the GridView's crossAxisSpacing:14 and mainAxisSpacing:8.
    const double crossSpacing = 14.0;
    const double mainSpacing = 8.0;
    final double cardWidth =
        (size.width - crossSpacing * (_columnCount - 1)) / _columnCount;
    final double cardHeight = cardWidth; // childAspectRatio: 1

    final double relX = pos.dx - origin.dx;
    final double relY = pos.dy - origin.dy;

    if (relX < 0 || relY < 0 || relX > size.width || relY > size.height) {
      return null;
    }

    final int col = (relX / (cardWidth + crossSpacing)).floor();
    final int row = (relY / (cardHeight + mainSpacing)).floor();

    if (col < 0 || col >= _columnCount) return null;

    final int index = row * _columnCount + col;
    if (index < 0 || index >= _gameItems.length) return null;

    return index;
  }

  void _evaluateHover() {
    if (!mounted || widget.isPaused) return;
    final leftIdx = _indexFromPosition(_leftCursor);
    final rightIdx = _indexFromPosition(_rightCursor);
    int? candidateIndex;
    for (final idx in [leftIdx, rightIdx]) {
      if (idx != null &&
          !_revealed[idx] &&
          !_matched[idx] &&
          idx != _lastHoveredIndex) {
        candidateIndex = idx;
        break;
      }
    }

    if (candidateIndex == null) {
      _resetHover();
      return;
    }

    if (_hoveredIndex == candidateIndex) return;

    _resetHover();

    _hoveredIndex = candidateIndex;
    _hoverProgress = 0.0;

    final ticksNeeded = (_hoverDurationSec * 1000 / _hoverTickMs).ceil();
    final increment = 1.0 / ticksNeeded;

    _hoverProgressTimer = Timer.periodic(
      Duration(milliseconds: _hoverTickMs),
      (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        final nowLeft = _indexFromPosition(_leftCursor);
        final nowRight = _indexFromPosition(_rightCursor);
        if (nowLeft != _hoveredIndex && nowRight != _hoveredIndex) {
          timer.cancel();
          _resetHover();
          return;
        }

        setState(() {
          _hoverProgress = (_hoverProgress + increment).clamp(0.0, 1.0);
        });

        if (_hoverProgress >= 1.0) {
          timer.cancel();
          final activatedIndex = _hoveredIndex!;
          _resetHover();
          _lastHoveredIndex = activatedIndex;
          _onCardTap(activatedIndex);

          _hoverCooldown = Timer(const Duration(milliseconds: 1500), () {
            _lastHoveredIndex = null;
            _hoverCooldown = null;
          });
        }
      },
    );
  }

  void _resetHover() {
    _hoverProgressTimer?.cancel();
    _hoverProgressTimer = null;
    if (mounted) {
      setState(() {
        _hoveredIndex = null;
        _hoverProgress = 0.0;
      });
    } else {
      _hoveredIndex = null;
      _hoverProgress = 0.0;
    }
  }

  void _handlePinch(Offset position) {
    if (_pinchCooldown != null || !mounted || widget.isPaused) return;

    final idx =
        _indexFromPosition(_leftCursor) ?? _indexFromPosition(_rightCursor);
    if (idx == null) return;

    _onCardTap(idx);

    _pinchCooldown = Timer(const Duration(milliseconds: 1200), () {
      _pinchCooldown = null;
    });
  }

  Future<void> _onCardTap(int index) async {
    if (_isBusy || !mounted || widget.isPaused) return;
    if (_revealed[index] || _matched[index]) return;

    setState(() => _revealed[index] = true);

    if (_firstIndex == null) {
      _firstIndex = index;
      return;
    }

    _secondIndex = index;
    _moves++;

    if (_gameItems[_firstIndex!] == _gameItems[_secondIndex!]) {
      setState(() {
        _matched[_firstIndex!] = true;
        _matched[_secondIndex!] = true;
        _score += 1;
        _firstIndex = null;
        _secondIndex = null;
      });
      _checkGameCompleted();
    } else {
      _isBusy = true;
      await Future.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
      setState(() {
        _revealed[_firstIndex!] = false;
        _revealed[_secondIndex!] = false;
        _firstIndex = null;
        _secondIndex = null;
        _isBusy = false;
      });
    }
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        GestureDetector(
          onTap: () => Navigator.pop(context),
          child: const Row(
            children: [
              Icon(Icons.arrow_back_ios, color: Colors.white, size: 18),
              SizedBox(width: 4),
              Text('Back', style: TextStyle(color: Colors.white, fontSize: 16)),
            ],
          ),
        ),
        if (!_isCameraExpanded)
          GestureDetector(
            onTap: () => setState(() => _isCameraExpanded = true),
            child: Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(shape: BoxShape.circle),
              child: ClipOval(
                child: CameraPreviewBox(cameraServices: _cameraServices),
              ),
            ),
          ),
      ],
    );
  }

  void _checkGameCompleted() {
    if (!_matched.every((m) => m)) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          ' You Won!',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        content: Text(
          'Score : $_score\nMoves : $_moves',
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 18,
            height: 1.6,
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF6C63FF),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
            ),
            onPressed: () {
              Navigator.pop(context);
              _restartGame();
            },
            child: const Text(
              'Play Again',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _restartGame() {
    _resetHover();
    setState(() {
      _moves = 0;
      _score = 0;
      _initializeGame();
    });
  }

  @override
  void dispose() {
    _hoverProgressTimer?.cancel();
    _hoverCooldown?.cancel();
    _pinchCooldown?.cancel();
    _gameTimer?.cancel();
    // Null callbacks immediately so no in-flight camera frame can reach
    // this widget's state after dispose begins.
    _cameraServices.onCursorsMove = null;
    _cameraServices.onPinch = null;
    // Flip isInitialized so _processCameraImage returns early on any pending
    // frames, stopping ML inference before the async camera teardown runs.
    _cameraServices.isInitialized = false;
    _cameraServices.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _cameraServices.updateGameScreenWidth(MediaQuery.of(context).size.width);

    return Scaffold(
      backgroundColor: const Color(0xFF0D0D1A),
      body: SafeArea(
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _hPad),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  _buildHeader(),
                  if (_isCameraExpanded)
                    GestureDetector(
                      onTap: () => setState(() => _isCameraExpanded = false),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOut,
                        width: double.infinity,
                        height: 160,
                        margin: const EdgeInsets.only(left: 80),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: CameraPreviewBox(cameraServices: _cameraServices),
                      ),
                    ),
                  const SizedBox(height: 8),
                  const Padding(
                    padding: EdgeInsets.only(left: 10, bottom: 4),
                    child: Row(
                      children: [
                        Text(
                          'Rush',
                          style: TextStyle(
                            fontFamily: 'Mulish',
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            height: 1.0,
                            letterSpacing: 0.1,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(width: 4),
                        Text(
                          '- Gesture racing game',
                          style: TextStyle(
                            fontFamily: 'Mulish',
                            fontSize: 20,
                            fontWeight: FontWeight.w300,
                            height: 1.0,
                            letterSpacing: 0.1,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Center(
                    child: Container(
                      key: _gridKey,
                      width: 410,
                      height: 430,
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0x4D0094DA),
                          width: 1,
                        ),
                        image: const DecorationImage(
                          image: AssetImage(
                            'assets/Images/png/background_memory_game.png',
                          ),
                          fit: BoxFit.cover,
                        ),
                      ),
                      child: GridView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _gameItems.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 8,
                          childAspectRatio: 1,
                        ),
                        itemBuilder: (context, index) {
                          return MemoryCardWidget(
                            emoji: _gameItems[index],
                            showFront: _revealed[index] || _matched[index],
                            isMatched: _matched[index],
                            hoverProgress:
                                _hoveredIndex == index ? _hoverProgress : 0.0,
                            onTap: widget.isPaused
                                ? () {}
                                : () => _onCardTap(index),
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 0),
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF111A20),
                      border: Border.all(
                        color: const Color(0x4D0094DA),
                        width: 1,
                      ),
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(12),
                        bottomRight: Radius.circular(12),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: _BottomStatItem(
                              title: 'Game',
                              value: '$_score/${_emojis.length}',
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 32,
                            color: Colors.white.withAlpha((0.5 * 255).toInt()),
                          ),
                          Expanded(
                            child: _BottomStatItem(
                              title: 'Time',
                              value: _formatTime(),
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 32,
                            color: Colors.white.withAlpha((0.5 * 255).toInt()),
                          ),
                          Expanded(
                            child: _BottomStatItem(
                              title: 'Moves',
                              value: '$_moves',
                            ),
                          ),
                          Expanded(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              child: ElevatedButton(
                                onPressed: _restartGame,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF00486A),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 2,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(30),
                                  ),
                                  elevation: 0,
                                ),
                                child: const Text(
                                  'Reset',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w400,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            if (_leftCursor != Offset.zero)
              _CursorWidget(
                position: _leftCursor,
                color: Colors.blueAccent,
                flipped: false,
              ),
            if (_rightCursor != Offset.zero)
              _CursorWidget(
                position: _rightCursor,
                color: Colors.greenAccent,
                flipped: true,
              ),
          ],
        ),
      ),
    );
  }
}

class _CursorWidget extends StatelessWidget {
  final Offset position;
  final Color color;
  final bool flipped;

  const _CursorWidget({
    required this.position,
    required this.color,
    required this.flipped,
  });

  @override
  Widget build(BuildContext context) {
    const size = 52.0;
    const half = size / 2;

    return Positioned(
      left: position.dx - half,
      top: position.dy - half,
      child: IgnorePointer(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 40),
          curve: Curves.linear,
          width: size,
          height: size,
          child: Transform(
            alignment: Alignment.center,
            transform: flipped
                ? (Matrix4.identity()..scaleByDouble(-1.0, 1.0, 1.0, 1.0))
                : Matrix4.identity(),
            child: Image.asset(
              'assets/Images/plam.png',
              fit: BoxFit.contain,
              color: color.withValues(alpha: 0.85),
              colorBlendMode: BlendMode.modulate,
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomStatItem extends StatelessWidget {
  final String title;
  final String value;

  const _BottomStatItem({
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            height: 1.0,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }
}
