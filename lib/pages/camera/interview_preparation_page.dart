import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ai_interview/pages/interview_session_page.dart';
import 'package:ai_interview/services/interview_service.dart';

class InterviewPreparationPage extends StatefulWidget {
  final String sessionLength;
  final int positionId;
  final int? maxQuestions;

  const InterviewPreparationPage({
    super.key,
    required this.sessionLength,
    required this.positionId,
    this.maxQuestions,
  });

  @override
  State<InterviewPreparationPage> createState() =>
      _InterviewPreparationPageState();
}

class _InterviewPreparationPageState extends State<InterviewPreparationPage>
    with SingleTickerProviderStateMixin {
  int _currentStep = 0; // 0 to 3
  bool _isSessionReady = false;
  Map<String, dynamic>? _sessionData;
  Timer? _animationTimer;
  late final AnimationController _spinnerController;

  final List<Map<String, String>> _steps = [
    {
      'title': 'Preparing Your Interview',
      'subtitle': 'This should only take a moment',
      'button': 'Start',
    },
    {
      'title': 'Preparing Your Interview',
      'subtitle': 'Setting up your questions',
      'button': 'Start',
    },
    {
      'title': 'Preparing Your Interview',
      'subtitle': 'Optimizing camera & voice analysis',
      'button': 'Start',
    },
    {
      'title': 'Your interview is ready!',
      'subtitle': 'Everything is set',
      'button': 'Start',
    },
  ];

  @override
  void initState() {
    super.initState();
    _spinnerController = AnimationController(vsync: this)
      ..repeat(period: const Duration(milliseconds: 1400));
    _startAnimationSequence();
    _startSessionCreation();
  }

  @override
  void dispose() {
    _animationTimer?.cancel();
    _spinnerController.dispose();
    super.dispose();
  }

  void _startAnimationSequence() {
    // Animate through first 3 steps (0, 1, 2) every 2 seconds
    _animationTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (_currentStep < 2) {
        if (mounted) {
          setState(() => _currentStep++);
        }
      } else {
        timer
            .cancel(); // Stop at step 2. We only move to step 3 when API finishes
        _checkCompletion();
      }
    });
  }

  int _maxQuestionsForSession(String sessionLength) {
    if (widget.maxQuestions != null) {
      return widget.maxQuestions!;
    }

    switch (sessionLength) {
      case 'quick':
        return 5;
      case 'full':
        return 15;
      case 'testing':
        return 3;
      case 'standard':
      default:
        return 10;
    }
  }

  Future<void> _startSessionCreation() async {
    try {
      final res = await InterviewService.startSession(
        positionId: widget.positionId,
        sessionType: widget.sessionLength,
        maxQuestions: _maxQuestionsForSession(widget.sessionLength),
      );

      if (mounted) {
        if (res['success'] == true) {
          _sessionData = res;
          _isSessionReady = true;
          _checkCompletion();
        } else {
          // If it fails, show error and pop back
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res['message'] ?? 'Failed to start session'),
              backgroundColor: Colors.red,
            ),
          );
          Navigator.pop(context);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
        Navigator.pop(context);
      }
    }
  }

  void _checkCompletion() {
    // If we've animated up to step 2 AND session is ready, move to final step 3 (Checkmark)
    if (_currentStep == 2 && _isSessionReady && mounted) {
      setState(() {
        _currentStep = 3;
      });
    }
  }

  void _onStartPressed() {
    if (_currentStep == 3 && _sessionData != null) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => InterviewSessionPage(
            sessionId: _sessionData!['session_id'],
            maxQuestions: _sessionData!['max_questions'] ?? 0,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final stepConfig = _steps[_currentStep];
    final isFinalStep = _currentStep == 3;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      body: SafeArea(
        child: Stack(
          children: [
            if (!isFinalStep)
              Positioned(
                left: 20,
                top: 16,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Color(0xFF4B5563)),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            Center(
              child: Container(
                width: 310,
                padding:
                    const EdgeInsets.symmetric(horizontal: 44, vertical: 76),
                decoration: ShapeDecoration(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      child: isFinalStep
                          ? const _ReadyCheckmark(key: ValueKey('ready'))
                          : _PreparationSpinner(
                              key: const ValueKey('loading'),
                              animation: _spinnerController,
                            ),
                    ),
                    const SizedBox(height: 24),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: Column(
                        key: ValueKey<int>(_currentStep),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 222,
                            child: Text(
                              stepConfig['title']!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFF4B5563),
                                fontSize: 16,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w700,
                                height: 1.13,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            width: 222,
                            child: Text(
                              stepConfig['subtitle']!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFF9CA3AF),
                                fontSize: 12,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w500,
                                height: 1,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    _PreparationButton(
                      enabled: isFinalStep,
                      label: stepConfig['button']!,
                      onPressed: _onStartPressed,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreparationSpinner extends StatelessWidget {
  final Animation<double> animation;

  const _PreparationSpinner({
    super.key,
    required this.animation,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 99,
      height: 99,
      child: CustomPaint(
        painter: _PreparationSpinnerPainter(animation: animation),
      ),
    );
  }
}

class _PreparationSpinnerPainter extends CustomPainter {
  final Animation<double> animation;

  _PreparationSpinnerPainter({required this.animation})
      : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final strokeWidth = 15.0;
    final circleRect = rect.deflate(strokeWidth / 2);

    final backgroundPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFD6EAFF).withValues(alpha: 0.6);

    canvas.drawArc(circleRect, 0, math.pi * 2, false, backgroundPaint);

    final startAngle = -math.pi / 2 + (animation.value * math.pi * 2);
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: startAngle,
        endAngle: startAngle + math.pi * 1.55,
        colors: const [
          Color(0xFFD6EAFF),
          Color(0xFF83C8FF),
          Color(0xFF1E83FF),
        ],
      ).createShader(circleRect);

    canvas.drawArc(circleRect, startAngle, math.pi * 1.55, false, arcPaint);
  }

  @override
  bool shouldRepaint(covariant _PreparationSpinnerPainter oldDelegate) {
    return oldDelegate.animation != animation;
  }
}

class _ReadyCheckmark extends StatelessWidget {
  const _ReadyCheckmark({super.key});

  @override
  Widget build(BuildContext context) {
    return _InnerShadow(
      borderRadius: BorderRadius.circular(100),
      child: Container(
        width: 99,
        height: 99,
        decoration: const ShapeDecoration(
          color: Color(0xFF0661FF),
          shape: OvalBorder(),
        ),
        child: const Icon(
          Icons.check_rounded,
          color: Colors.white,
          size: 59,
        ),
      ),
    );
  }
}

class _PreparationButton extends StatelessWidget {
  final bool enabled;
  final String label;
  final VoidCallback onPressed;

  const _PreparationButton({
    required this.enabled,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(100);

    return _InnerShadow(
      borderRadius: borderRadius,
      child: SizedBox(
        width: 163,
        height: 46,
        child: ElevatedButton(
          onPressed: enabled ? onPressed : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF1E83FF),
            disabledBackgroundColor: const Color(0xFF9CA3AF),
            foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white,
            shadowColor: Colors.transparent,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: borderRadius),
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w500,
              height: 1.13,
            ),
          ),
        ),
      ),
    );
  }
}

class _InnerShadow extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;

  const _InnerShadow({
    required this.child,
    required this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: CustomPaint(
        foregroundPainter: _InnerShadowPainter(borderRadius: borderRadius),
        child: child,
      ),
    );
  }
}

class _InnerShadowPainter extends CustomPainter {
  final BorderRadius borderRadius;

  const _InnerShadowPainter({required this.borderRadius});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect);
    final outerRect = rect.inflate(18.4);
    final shadowRRect = rrect.shift(const Offset(0, 1));
    final shadowPath = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(outerRect)
      ..addRRect(shadowRRect);

    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawPath(
      shadowPath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.30)
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          Shadow.convertRadiusToSigma(17.4),
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _InnerShadowPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius;
  }
}
