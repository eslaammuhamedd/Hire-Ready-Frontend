import 'dart:async';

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

class _InterviewSessionPageState extends State<InterviewSessionPage> {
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
  bool _videoMode = false;

  // Camera / recording
  CameraController? _cameraController;
  bool _isCameraReady = false;
  bool _isRecording = false;
  int _recordSeconds = _maxRecordSeconds;
  Timer? _recordTimer;
  Timer? _analyzeTimer;
  int _analyzeElapsed = 0;

  @override
  void initState() {
    super.initState();
    _loadNextQuestion();
    _initCamera();
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _analyzeTimer?.cancel();
    _cameraController?.dispose();
    _answerController.dispose();
    super.dispose();
  }

  // ── Camera ──────────────────────────────────────────────────────────
  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return;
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
      if (mounted) setState(() => _isCameraReady = false);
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
    if (uploaded['warning'] != null) {
      _snack('Saved, but: ${uploaded['warning']}');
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
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
                        child: _buildTopBar(progress, total),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 8),
                          child: Column(
                            children: [
                              _buildModeToggle(),
                              const SizedBox(height: 16),
                              if (_videoMode) ...[
                                _buildCameraArea(),
                                const SizedBox(height: 16),
                              ],
                              _buildQuestionCard(),
                              const SizedBox(height: 16),
                              if (!_videoMode) _buildAnswerField(),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 16),
                        child: _videoMode
                            ? _buildRecordButton()
                            : _buildSubmitButton(),
                      ),
                    ],
                  ),
          ),
        ),
        if (_isSubmitting) _buildOverlay(),
      ],
    );
  }

  Widget _buildOverlay() {
    return Container(
      color: Colors.black.withOpacity(0.35),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
          margin: const EdgeInsets.symmetric(horizontal: 40),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1F000000),
                blurRadius: 24,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 44,
                height: 44,
                child: CircularProgressIndicator(
                  strokeWidth: 3.5,
                  color: Color(0xFF1E83FF),
                ),
              ),
              const SizedBox(height: 20),
              const Text('Analyzing your response',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF111827),
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.none,
                  )),
              const SizedBox(height: 6),
              Text(
                _videoMode
                    ? '${_analyzeElapsed}s elapsed · this can take up to a minute'
                    : '${_analyzeElapsed}s elapsed',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF6B7280),
                  fontSize: 13,
                  decoration: TextDecoration.none,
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
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              const Text('Interview in process',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1E83FF))),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E83FF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(counter,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            backgroundColor: Colors.grey[200],
            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF1E83FF)),
            minHeight: 4,
          ),
        ),
      ],
    );
  }

  Widget _buildModeToggle() {
    return SegmentedButton<bool>(
      segments: const [
        ButtonSegment(
            value: false, label: Text('Type'), icon: Icon(Icons.keyboard)),
        ButtonSegment(
            value: true, label: Text('Record'), icon: Icon(Icons.videocam)),
      ],
      selected: {_videoMode},
      onSelectionChanged: (_isRecording || _isSubmitting)
          ? null
          : (s) => setState(() => _videoMode = s.first),
    );
  }

  Widget _buildCameraArea() {
    return Container(
      height: 320,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.grey[300],
        borderRadius: BorderRadius.circular(24),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_isCameraReady && _cameraController != null)
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: _cameraController!.value.previewSize?.height ?? 320,
                height: _cameraController!.value.previewSize?.width ?? 320,
                child: CameraPreview(_cameraController!),
              ),
            )
          else
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.videocam_off, size: 48, color: Colors.grey[600]),
                  const SizedBox(height: 8),
                  Text('Camera unavailable',
                      style: TextStyle(color: Colors.grey[700])),
                  TextButton(
                      onPressed: _initCamera, child: const Text('Retry')),
                ],
              ),
            ),
          if (_isRecording)
            Positioned(
              top: 12,
              left: 12,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.fiber_manual_record,
                        color: Colors.white, size: 12),
                    const SizedBox(width: 6),
                    Text(_fmt(_recordSeconds),
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          Positioned(
            top: 12,
            right: 12,
            child: Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                  color: Color(0xFFE05359), shape: BoxShape.circle),
              child: IconButton(
                icon: const Icon(Icons.call_end, color: Colors.white, size: 20),
                onPressed: _showExitConfirmation,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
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
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E83FF)),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFE3F2FD),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(_categoryTag(),
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E83FF))),
              ),
            ],
          ),
          const SizedBox(height: 16),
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
                  fontSize: 15, color: Colors.black87, height: 1.5),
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
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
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
      ),
    );
  }

  Widget _buildSubmitButton() {
    final disabled = _isLoadingQuestion || _isSubmitting;
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton.icon(
        onPressed: disabled ? null : _submitText,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1E83FF),
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.grey[400],
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        ),
        icon: const Icon(Icons.send, size: 20),
        label: const Text('Submit Answer',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      ),
    );
  }

  Widget _buildRecordButton() {
    final disabled = _isSubmitting || _isLoadingQuestion;
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton.icon(
        onPressed: disabled
            ? null
            : (_isRecording ? _stopRecordingAndSubmit : _startRecording),
        style: ElevatedButton.styleFrom(
          backgroundColor:
              _isRecording ? const Color(0xFFE05359) : const Color(0xFF1E83FF),
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.grey[400],
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        ),
        icon: Icon(_isRecording ? Icons.stop : Icons.fiber_manual_record),
        label: Text(_isRecording ? 'Stop & Submit' : 'Start Recording',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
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
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            decoration: ShapeDecoration(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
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
                            fontSize: 60,
                            fontWeight: FontWeight.w700)),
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
                          fontWeight: FontWeight.w700,
                          height: 1.4)),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: 163,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pushNamedAndRemoveUntil(
                        AppRoutes.home,
                        (route) => false,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE05359),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(100)),
                    ),
                    child: const Text('End Now',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w500)),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: 163,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      elevation: 0,
                      side: const BorderSide(color: Color(0xFF1E83FF), width: 1),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(100)),
                    ),
                    child: const Text('Resume',
                        style: TextStyle(
                            color: Color(0xFF1E83FF),
                            fontSize: 16,
                            fontWeight: FontWeight.w500)),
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
