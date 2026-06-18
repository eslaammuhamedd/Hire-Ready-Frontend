import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:ai_interview/pages/feedback_page.dart';
import 'package:ai_interview/config/app_routes.dart';
import 'package:ai_interview/services/interview_service.dart';

/// Interview screen. The candidate answers each question by **typing** or by
/// **recording a video** (with audio). Video answers are uploaded per question;
/// the backend transcribes them and extracts facial/behavioral metrics.
class InterviewSessionPage extends StatefulWidget {
  final int sessionId;

  /// Total questions, for the progress display. 0 = unknown.
  final int maxQuestions;

  const InterviewSessionPage({
    super.key,
    required this.sessionId,
    this.maxQuestions = 0,
  });

  @override
  State<InterviewSessionPage> createState() => _InterviewSessionPageState();
}

class _InterviewSessionPageState extends State<InterviewSessionPage>
    with SingleTickerProviderStateMixin {
  // Per-question recording cap (auto-stop). Keeps uploads small + analysis fast.
  static const int _maxRecordSeconds = 75;

  final TextEditingController _answerController = TextEditingController();

  // Question state
  int _questionNumber = 0;
  int? _questionId;
  String _questionText = '';
  bool _isLoadingQuestion = true;
  bool _isSubmitting = false;
  String? _loadError;

  // Answer mode: false = type, true = record video
  bool _videoMode = true;

  // Camera / recording
  CameraController? _cameraController;
  bool _isCameraReady = false;
  bool _isRecording = false;
  int _recordSeconds = _maxRecordSeconds;
  Timer? _recordTimer;
  Timer? _analyzeTimer;
  int _analyzeElapsed = 0;
  late final AnimationController _analysisSpinnerController;

  @override
  void initState() {
    super.initState();
    _analysisSpinnerController = AnimationController(vsync: this)
      ..repeat(period: const Duration(milliseconds: 1400));
    _loadNextQuestion();
    _initCamera();
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _analyzeTimer?.cancel();
    _analysisSpinnerController.dispose();
    _cameraController?.dispose();
    _answerController.dispose();
    super.dispose();
  }

  // ── Camera ──────────────────────────────────────────────────────────
  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) setState(() => _videoMode = false);
        return;
      }
      final cam = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        cam,
        ResolutionPreset.medium,
        enableAudio: true,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _cameraController = controller;
        _isCameraReady = true;
      });
    } catch (e) {
      debugPrint('Camera init failed: $e');
      if (mounted) {
        setState(() {
          _isCameraReady = false;
          _videoMode = false;
        });
      }
    }
  }

  // ── Question flow ───────────────────────────────────────────────────
  Future<void> _loadNextQuestion() async {
    setState(() {
      _isLoadingQuestion = true;
      _loadError = null;
    });
    final res = await InterviewService.getNextQuestion(widget.sessionId);
    if (!mounted) return;
    if (res['success'] != true) {
      setState(() {
        _isLoadingQuestion = false;
        _loadError = res['message'] ?? 'Could not load the next question';
      });
      return;
    }
    if (res['is_finished'] == true) {
      await _completeAndGoToFeedback();
      return;
    }
    setState(() {
      _questionId = res['question_id'];
      _questionText = res['question_text'] ?? '';
      _questionNumber = res['question_count'] ?? (_questionNumber + 1);
      _answerController.clear();
      _recordSeconds = _maxRecordSeconds;
      _isLoadingQuestion = false;
    });
  }

  // ── Text answer ─────────────────────────────────────────────────────
  Future<void> _submitText() async {
    final text = _answerController.text.trim();
    if (text.isEmpty) {
      _snack('Please type your answer first.');
      return;
    }
    if (_questionId == null) return;
    FocusScope.of(context).unfocus();
    _beginSubmitting();
    final res = await InterviewService.submitAnswer(
      sessionId: widget.sessionId,
      questionId: _questionId!,
      answerText: text,
      // Feedback is generated in one batch at Complete, not per question,
      // so the wait between questions stays short.
      generateFeedback: false,
    );
    if (!mounted) return;
    _endSubmitting();
    if (res['success'] == true) {
      await _loadNextQuestion();
    } else {
      _snack(res['message'] ?? 'Could not submit answer');
    }
  }

  // ── Video answer ────────────────────────────────────────────────────
  Future<void> _startRecording() async {
    if (!_isCameraReady || _cameraController == null) {
      _snack('Camera unavailable — switch to typing.');
      setState(() => _videoMode = false);
      return;
    }
    try {
      await _cameraController!.startVideoRecording();
      if (!mounted) return;
      setState(() {
        _isRecording = true;
        _recordSeconds = _maxRecordSeconds;
      });
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        if (_recordSeconds <= 1) {
          t.cancel();
          _stopRecordingAndSubmit(); // auto-stop at the cap
        } else {
          setState(() => _recordSeconds--);
        }
      });
    } catch (e) {
      debugPrint('startVideoRecording failed: $e');
      _snack('Could not start recording.');
    }
  }

  Future<void> _stopRecordingAndSubmit() async {
    _recordTimer?.cancel();
    final controller = _cameraController;
    if (controller == null || !controller.value.isRecordingVideo) return;
    XFile file;
    try {
      file = await controller.stopVideoRecording();
    } catch (e) {
      debugPrint('stopVideoRecording failed: $e');
      if (mounted) setState(() => _isRecording = false);
      _snack('Could not stop recording.');
      return;
    }
    if (!mounted) return;
    setState(() => _isRecording = false);
    await _submitVideo(file);
  }

  Future<void> _submitVideo(XFile file) async {
    if (_questionId == null) return;
    _beginSubmitting();

    final created = await InterviewService.createAnswer(
      sessionId: widget.sessionId,
      questionId: _questionId!,
    );
    if (!mounted) return;
    if (created['success'] != true) {
      _endSubmitting();
      _snack(created['message'] ?? 'Could not create answer');
      return;
    }
    final answerId = created['answer_id'] as int;

    final uploaded = await InterviewService.uploadAnswerMedia(
      sessionId: widget.sessionId,
      answerId: answerId,
      mediaFile: file,
    );
    if (!mounted) return;
    if (uploaded['success'] != true) {
      _endSubmitting();
      _snack(uploaded['message'] ?? 'Could not upload answer');
      return;
    }
    final mediaStatus = uploaded['media_status'];
    if (mediaStatus == 'processing') {
      final processed = await _waitForMediaProcessing(answerId);
      if (!mounted) return;
      if (processed['success'] != true) {
        _endSubmitting();
        _snack(processed['message'] ?? 'Could not analyze answer');
        return;
      }
    } else if (mediaStatus == 'error') {
      _endSubmitting();
      _snack('Could not analyze answer. Please try recording again.');
      return;
    }

    final finalized = await InterviewService.finalizeAnswer(
      sessionId: widget.sessionId,
      answerId: answerId,
      // Feedback is generated in one batch at Complete (see _submitText).
      generateFeedback: false,
    );
    if (!mounted) return;
    if (finalized['success'] != true) {
      _snack('Your answer was saved, but feedback generation failed.');
    }
    _endSubmitting();
    await _loadNextQuestion();
  }

  Future<Map<String, dynamic>> _waitForMediaProcessing(int answerId) async {
    const maxAttempts = 60;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final status = await InterviewService.getAnswerMediaStatus(
        sessionId: widget.sessionId,
        answerId: answerId,
      );
      if (!mounted) return {'success': false, 'message': 'Canceled'};
      if (status['success'] != true) {
        return status;
      }

      final mediaStatus = status['media_status'];
      if (mediaStatus == 'done') {
        return {'success': true};
      }
      if (mediaStatus == 'error') {
        return {
          'success': false,
          'message': 'Could not analyze answer. Please try recording again.',
        };
      }

      await Future.delayed(const Duration(seconds: 2));
    }

    return {
      'success': false,
      'message': 'Analysis is taking too long. Please try again in a moment.',
    };
  }

  Future<void> _completeAndGoToFeedback() async {
    _beginSubmitting();
    final res = await InterviewService.endSession(widget.sessionId);
    if (!mounted) return;
    if (res['success'] != true) {
      _endSubmitting();
      setState(() {
        _isLoadingQuestion = false;
        _loadError =
            res['message'] ?? 'Could not finish the interview. Please try again.';
      });
      return;
    }
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => FeedbackPage(sessionId: widget.sessionId),
      ),
    );
  }

  // ── Helpers ─────────────────────────────────────────────────────────
  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _beginSubmitting() {
    _analyzeTimer?.cancel();
    setState(() {
      _isSubmitting = true;
      _analyzeElapsed = 0;
    });
    _analyzeTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _analyzeElapsed++);
    });
  }

  void _endSubmitting() {
    _analyzeTimer?.cancel();
    _analyzeTimer = null;
    if (mounted) setState(() => _isSubmitting = false);
  }

  String _categoryTag() {
    final total = widget.maxQuestions;
    if (total <= 0) return 'Question';
    final p = _questionNumber / total;
    if (p <= 0.25) return 'Background';
    if (p <= 0.85) return 'Technical';
    return 'Closing';
  }

  String _fmt(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  // ── Build ───────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final total = widget.maxQuestions;
    final double? progress =
        total > 0 ? (_questionNumber / total).clamp(0.0, 1.0) : null;

    return Stack(
      children: [
        Scaffold(
          backgroundColor: const Color(0xFFF3F4F6),
          body: SafeArea(
            child: _loadError != null
                ? _buildError()
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 36, 24, 27),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 342),
                        child: Column(
                          children: [
                            _buildTopBar(progress, total),
                            const SizedBox(height: 13),
                            if (_videoMode) ...[
                              _buildCameraArea(),
                              const SizedBox(height: 13),
                            ],
                            _buildQuestionCard(),
                            const SizedBox(height: 13),
                            if (!_videoMode) ...[
                              _buildAnswerField(),
                              const SizedBox(height: 13),
                            ],
                            _videoMode
                                ? _buildRecordButton()
                                : _buildSubmitButton(),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ),
        if (_isSubmitting) _buildOverlay(),
      ],
    );
  }

  Widget _buildOverlay() {
    return Container(
      color: Colors.black.withValues(alpha: 0.35),
      child: Center(
        child: Container(
          width: 310,
          padding: const EdgeInsets.symmetric(horizontal: 44, vertical: 76),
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
              _AnalysisSpinner(animation: _analysisSpinnerController),
              const SizedBox(height: 24),
              const SizedBox(
                width: 222,
                child: Text(
                  'Analyzing Your Interview',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF4B5563),
                    fontSize: 16,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                    height: 1.13,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const SizedBox(
                width: 222,
                child: Text(
                  'Reviewing communication patterns...',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF9CA3AF),
                    fontSize: 12,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w500,
                    height: 1,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              _InnerShadow(
                borderRadius: BorderRadius.circular(100),
                child: Container(
                  width: 163,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: ShapeDecoration(
                    color: const Color(0xFF9CA3AF),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                  child: const Text(
                    'View',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w500,
                      height: 1.13,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 64),
            const SizedBox(height: 16),
            Text(_loadError!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, color: Colors.black54)),
            const SizedBox(height: 16),
            ElevatedButton(
                onPressed: _loadNextQuestion, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(double? progress, int total) {
    final counter = total > 0 ? '$_questionNumber/$total' : '$_questionNumber';
    final value = (progress ?? 0.0).clamp(0.0, 1.0).toDouble();

    return Container(
      width: double.infinity,
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(100),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14789FCE),
            blurRadius: 21.7,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text(
                'Interview in process',
                style: TextStyle(
                  color: Color(0xFF1E83FF),
                  fontSize: 14,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w600,
                  height: 1,
                ),
              ),
              const Spacer(),
              Container(
                width: 56,
                height: 21,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF48AAFF),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  counter,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w600,
                    height: 1.58,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(100),
            child: SizedBox(
              width: double.infinity,
              height: 7,
              child: Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFD9D9D9),
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                  FractionallySizedBox(
                    widthFactor: value,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFFD6EAFF),
                            Color(0xFF83C8FF),
                            Color(0xFF1E83FF),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(100),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCameraArea() {
    return Container(
      height: 456,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.grey[300],
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1C000000),
            blurRadius: 14.9,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_isCameraReady && _cameraController != null)
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: _cameraController!.value.previewSize?.height ?? 342,
                height: _cameraController!.value.previewSize?.width ?? 456,
                child: CameraPreview(_cameraController!),
              ),
            )
          else
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFE5E7EB), Color(0xFFD1D5DB)],
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.videocam_off_outlined,
                      size: 48,
                      color: Color(0xFF6B7280),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Camera unavailable',
                      style: TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: 14,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    TextButton(
                      onPressed: _initCamera,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          Positioned(
            top: 18,
            right: 13,
            child: Row(
              children: [
                _buildCameraControlButton(
                  color: const Color(0xFF48AAFF),
                  icon: Icons.pause,
                  onPressed: () {},
                ),
                const SizedBox(width: 6),
                _buildCameraControlButton(
                  color: const Color(0xFFE05359),
                  icon: Icons.call_end,
                  onPressed: _showExitConfirmation,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCameraControlButton({
    required Color color,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return _InnerShadow(
      borderRadius: BorderRadius.circular(100),
      child: SizedBox(
        width: 46,
        height: 46,
        child: IconButton(
          onPressed: onPressed,
          style: IconButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            shape: const CircleBorder(),
          ),
          icon: Icon(icon, size: 24),
        ),
      ),
    );
  }

  Widget _buildQuestionCard() {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 156),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14789FCE),
            blurRadius: 21.7,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                _questionNumber > 0 ? 'Question $_questionNumber' : 'Question',
                style: const TextStyle(
                  color: Color(0xFF1E83FF),
                  fontSize: 16,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                  height: 1.13,
                ),
              ),
              const Spacer(),
              Container(
                height: 21,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(color: const Color(0xFF48AAFF)),
                ),
                child: Text(
                  _categoryTag(),
                  style: const TextStyle(
                    color: Color(0xFF1E83FF),
                    fontSize: 12,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w500,
                    height: 1,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 56,
                height: 21,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF48AAFF),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  _fmt(_recordSeconds),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w600,
                    height: 1.58,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 19),
          if (_isLoadingQuestion)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Color(0xFF1E83FF))),
                  SizedBox(width: 12),
                  Text('Generating question…',
                      style: TextStyle(color: Colors.black54)),
                ],
              ),
            )
          else
            Text(
              _questionText.isNotEmpty
                  ? _questionText
                  : 'No question text provided.',
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: 12,
                fontFamily: 'Inter',
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAnswerField() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14789FCE),
            blurRadius: 21.7,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: TextField(
        controller: _answerController,
        enabled: !_isLoadingQuestion && !_isSubmitting,
        minLines: 4,
        maxLines: 10,
        textInputAction: TextInputAction.newline,
        decoration: const InputDecoration(
          hintText: 'Type your answer here…',
          border: InputBorder.none,
        ),
        style: const TextStyle(
          color: Color(0xFF4B5563),
          fontSize: 14,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildSubmitButton() {
    final disabled = _isLoadingQuestion || _isSubmitting;
    return _InnerShadow(
      borderRadius: BorderRadius.circular(100),
      child: SizedBox(
        width: double.infinity,
        height: 46,
        child: ElevatedButton.icon(
          onPressed: disabled ? null : _submitText,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF1E83FF),
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFF9CA3AF),
            shadowColor: Colors.transparent,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(100),
            ),
          ),
          icon: const Icon(Icons.send, size: 16),
          label: const Text(
            'Submit Answer',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w600,
              height: 1.13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRecordButton() {
    final disabled = _isSubmitting || _isLoadingQuestion;
    return _InnerShadow(
      borderRadius: BorderRadius.circular(100),
      child: SizedBox(
        width: double.infinity,
        height: 46,
        child: ElevatedButton.icon(
          onPressed: disabled
              ? null
              : (_isRecording ? _stopRecordingAndSubmit : _startRecording),
          style: ElevatedButton.styleFrom(
            backgroundColor: _isRecording
                ? const Color(0xFFE05359)
                : const Color(0xFF1E83FF),
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFF9CA3AF),
            shadowColor: Colors.transparent,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(100),
            ),
          ),
          icon: Icon(_isRecording ? Icons.stop : Icons.mic, size: 16),
          label: Text(
            _isRecording ? 'Stop & Submit' : 'Start Recording',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w600,
              height: 1.13,
            ),
          ),
        ),
      ),
    );
  }

  // ── Exit dialog ─────────────────────────────────────────────────────
  Future<void> _showExitConfirmation() async {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            width: 310,
            padding: const EdgeInsets.symmetric(horizontal: 44, vertical: 76),
            decoration: ShapeDecoration(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _InnerShadow(
                  borderRadius: BorderRadius.circular(100),
                  child: Container(
                    width: 99,
                    height: 99,
                    decoration: ShapeDecoration(
                      color: const Color(0xFFE05359),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(100)),
                    ),
                    child: const Center(
                      child: Text('!',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 56,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w700,
                              height: 1)),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const SizedBox(
                  width: 222,
                  child: Text('Are you sure you want to end the interview?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Color(0xFF4B5563),
                          fontSize: 16,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w700,
                          height: 1.13)),
                ),
                const SizedBox(height: 24),
                _InnerShadow(
                  borderRadius: BorderRadius.circular(100),
                  child: SizedBox(
                    width: 163,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).pushNamedAndRemoveUntil(
                          AppRoutes.home,
                          (route) => false,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFEC7D81),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shadowColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(100)),
                      ),
                      child: const Text('End Now',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w500,
                              height: 1.13)),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _InnerShadow(
                  borderRadius: BorderRadius.circular(100),
                  child: SizedBox(
                    width: 163,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF1E83FF),
                        elevation: 0,
                        shadowColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 14),
                        side: const BorderSide(
                            color: Color(0xFF1E83FF), width: 1),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(100)),
                      ),
                      child: const Text('Resume',
                          style: TextStyle(
                              color: Color(0xFF1E83FF),
                              fontSize: 16,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w500,
                              height: 1.13)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AnalysisSpinner extends StatelessWidget {
  final Animation<double> animation;

  const _AnalysisSpinner({
    required this.animation,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 99,
      height: 99,
      child: CustomPaint(
        painter: _AnalysisSpinnerPainter(animation: animation),
      ),
    );
  }
}

class _AnalysisSpinnerPainter extends CustomPainter {
  final Animation<double> animation;

  _AnalysisSpinnerPainter({required this.animation})
      : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    const strokeWidth = 15.0;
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
  bool shouldRepaint(covariant _AnalysisSpinnerPainter oldDelegate) {
    return oldDelegate.animation != animation;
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
