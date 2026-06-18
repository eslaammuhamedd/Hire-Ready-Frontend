import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:ai_interview/pages/camera/interview_preparation_page.dart';

class CameraAccessPage extends StatefulWidget {
  final String sessionLength;
  final int positionId;
  final int? maxQuestions;

  const CameraAccessPage({
    super.key,
    required this.sessionLength,
    required this.positionId,
    this.maxQuestions,
  });

  @override
  State<CameraAccessPage> createState() => _CameraAccessPageState();
}

class _CameraAccessPageState extends State<CameraAccessPage> {
  CameraController? _cameraController;
  bool _cameraAccessGranted = false;
  bool _micAccessGranted = false;
  String _micStatus = 'Checking...';
  bool _isCameraInitialized = false;
  bool _isCameraStopped = false;
  List<CameraDescription>? _cameras;

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _initializeCamera() async {
    try {
      _cameras ??= await availableCameras();
      if (_cameras != null && _cameras!.isNotEmpty) {
        // Use front camera if available, otherwise use the first camera
        final camera = _cameras!.firstWhere(
          (camera) => camera.lensDirection == CameraLensDirection.front,
          orElse: () => _cameras!.first,
        );

        _cameraController = CameraController(
          camera,
          ResolutionPreset.medium,
          enableAudio: true, // Phase 2: record audio together with video
        );

        await _cameraController!.initialize();
        if (mounted) {
          setState(() {
            _isCameraInitialized = true;
            _isCameraStopped = false;
            _cameraAccessGranted = true;
          });
        }
      }
    } catch (e) {
      debugPrint('Error initializing camera: $e');
      if (mounted) {
        setState(() {
          _isCameraInitialized = false;
          _isCameraStopped = true;
        });
      }
    }
  }

  Future<void> _toggleCamera() async {
    if (!_cameraAccessGranted || _cameras == null || _cameras!.isEmpty) {
      return;
    }

    if (_isCameraStopped) {
      // Start camera
      await _initializeCamera();
    } else {
      // Stop camera
      if (_cameraController != null) {
        await _cameraController!.dispose();
        _cameraController = null;
      }
      if (mounted) {
        setState(() {
          _isCameraInitialized = false;
          _isCameraStopped = true;
        });
      }
    }
  }

  Future<void> _checkPermissions() async {
    if (kIsWeb) {
      // On web, permission_handler doesn't work.
      // Directly initialize camera — the browser will show its own
      // "Allow camera?" dialog when the camera plugin calls getUserMedia.
      await _initializeCamera();
      if (mounted) {
        setState(() {
          _micAccessGranted = _isCameraInitialized;
          _micStatus = _isCameraInitialized ? 'Granted' : 'Denied';
        });
      }
      // If first attempt failed (user might have been slow to click Allow),
      // retry once after a short delay
      if (!_isCameraInitialized) {
        await Future.delayed(const Duration(seconds: 2));
        await _initializeCamera();
        if (mounted) {
          setState(() {
            _micAccessGranted = _isCameraInitialized;
            _micStatus = _isCameraInitialized ? 'Granted' : 'Denied';
          });
        }
      }
      return;
    }

    // Native (Android/iOS) — use permission_handler
    final cameraStatus = await Permission.camera.request();
    if (mounted) {
      setState(() {
        _cameraAccessGranted = cameraStatus.isGranted;
      });
    }
    if (cameraStatus.isGranted) {
      await _initializeCamera();
    }
    final micStatus = await Permission.microphone.request();
    if (mounted) {
      setState(() {
        _micAccessGranted = micStatus.isGranted;
        _micStatus = micStatus.isGranted ? 'Granted' : 'Denied';
      });
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: _buildAppBar(context),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 9, 24, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 342),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildProgressBar(),
                        const SizedBox(height: 20),
                        _buildTitleSection(),
                        const SizedBox(height: 20),
                        _buildVideoPreview(),
                        const SizedBox(height: 20),
                        _buildMicrophoneTest(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    return SizedBox(
      height: 36,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: _buildRoundIconButton(
              icon: Icons.arrow_back_ios_new,
              onPressed: () => Navigator.pop(context),
            ),
          ),
          const Text(
            'Tech Check',
            style: TextStyle(
              color: Color(0xFF374151),
              fontSize: 16,
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w600,
              height: 1.13,
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: _buildRoundIconButton(
              icon: Icons.settings_outlined,
              onPressed: () => Navigator.pushNamed(context, '/settings'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoundIconButton({
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return Container(
      width: 36,
      height: 36,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: IconButton(
        icon: Icon(icon, size: 16, color: const Color(0xFF4B5563)),
        padding: EdgeInsets.zero,
        onPressed: onPressed,
      ),
    );
  }

  Widget _buildProgressBar() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(100),
      child: SizedBox(
        width: double.infinity,
        height: 13,
        child: Stack(
          children: [
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFD9D9D9),
                borderRadius: BorderRadius.circular(100),
              ),
            ),
            FractionallySizedBox(
              widthFactor: 174 / 342,
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFFD6EAFF),
                      Color(0xFF83C8FF),
                      Color(0xFF1E83FF),
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTitleSection() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Before You Start',
            style: TextStyle(
              color: Color(0xFF4B5563),
              fontSize: 20,
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Let\'s make sure everything is working properly',
            style: TextStyle(
              color: Color(0xFF9CA3AF),
              fontSize: 12,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w500,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoPreview() {
    return Container(
      width: double.infinity,
      height: 456,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1C000000),
            blurRadius: 14.9,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildCameraPreviewContent(),
            Positioned(
              top: 18,
              right: 18,
              child: _buildCameraToggleButton(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraPreviewContent() {
    final controller = _cameraController;

    if (_isCameraInitialized && controller != null && !_isCameraStopped) {
      final previewSize = controller.value.previewSize;
      if (previewSize != null) {
        return FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: previewSize.height,
            height: previewSize.width,
            child: CameraPreview(controller),
          ),
        );
      }

      return CameraPreview(controller);
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE5E7EB), Color(0xFFD1D5DB)],
        ),
      ),
      child: Center(
        child: Text(
          _cameraAccessGranted ? 'Initializing camera...' : 'Camera unavailable',
          style: const TextStyle(
            color: Color(0xFF6B7280),
            fontSize: 14,
            fontFamily: 'Inter',
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildCameraToggleButton() {
    return GestureDetector(
      onTap: _cameraAccessGranted ? _toggleCamera : null,
      child: _InnerShadow(
        borderRadius: BorderRadius.circular(100),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFFE05359),
            borderRadius: BorderRadius.circular(100),
          ),
          child: const Icon(
            Icons.videocam_off_outlined,
            color: Colors.white,
            size: 24,
          ),
        ),
      ),
    );
  }

  Widget _buildMicrophoneTest() {
    final micStatus = _micAccessGranted
        ? 'Granted'
        : (_micStatus == 'Checking...' ? 'Checking…' : _micStatus);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            'Microphone Test',
            style: TextStyle(
              color: Color(0xFF4B5563),
              fontSize: 14,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD6EAFF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.mic_none_outlined,
                        color: Color(0xFF48AAFF),
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Microphone access',
                            style: TextStyle(
                              color: Color(0xFF48AAFF),
                              fontSize: 20,
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              height: 1,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            micStatus,
                            style: const TextStyle(
                              color: Color(0xFF48AAFF),
                              fontSize: 14,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w700,
                              height: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 15),
              _buildNextButton(),
            ],
          ),
        ),
      ],
    );
  }

  void _navigateToPreparation() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => InterviewPreparationPage(
          sessionLength: widget.sessionLength,
          positionId: widget.positionId,
          maxQuestions: widget.maxQuestions,
        ),
      ),
    );
  }

  Widget _buildNextButton() {
    return _InnerShadow(
      borderRadius: BorderRadius.circular(100),
      child: SizedBox(
        width: double.infinity,
        height: 46,
        child: ElevatedButton(
          onPressed: _navigateToPreparation,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF9CA3AF),
            foregroundColor: Colors.white,
            shadowColor: Colors.transparent,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(100),
            ),
          ),
          child: const Text(
            'Next',
            style: TextStyle(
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
