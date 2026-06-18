import 'dart:math';

import 'package:flutter/material.dart';
import 'package:ai_interview/config/app_routes.dart';
import 'package:ai_interview/services/interview_service.dart';
import '../services/pdf_service.dart';
import 'pdf_preview_page.dart';

class FeedbackPage extends StatefulWidget {
  final int sessionId;

  const FeedbackPage({super.key, required this.sessionId});

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> {
  static const _primary = Color(0xFF1E83FF);
  static const _scoreBlue = Color(0xFF48AAFF);
  static const _deepBlue = Color(0xFF0661FF);
  static const _lightBlue = Color(0xFFB5DDFF);
  static const _trackLight = Color(0xFFD6EAFF);
  static const _greenPill = Color(0xFF39CEA0);
  static const _selectedTab = Color(0xFF83C8FF);
  static const _bodyText = Color(0xFF4B5563);
  static const _mutedText = Color(0xFF9CA3AF);
  static const _pageGrey = Color(0xFFF3F4F6);
  static const _cardShadow = Color(0x14789FCF);

  bool _isLoading = true;
  bool _isDeleting = false;
  String? _errorMessage;
  Map<String, dynamic>? _feedbackData;
  int _selectedQuestion = 0;

  @override
  void initState() {
    super.initState();
    _fetchFeedback();
  }

  Future<void> _fetchFeedback() async {
    final result = await InterviewService.generateFeedback(widget.sessionId);
    if (result['success'] == true) {
      setState(() {
        _feedbackData = result['feedback'];
        _isLoading = false;
      });
    } else {
      setState(() {
        _errorMessage = result['message'] ?? 'Failed to load feedback';
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteSession() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete session?'),
        content: const Text(
          'This will remove the session and its report from your history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    if (!mounted) return;

    setState(() => _isDeleting = true);
    final result = await InterviewService.deleteSession(widget.sessionId);
    if (!mounted) return;

    setState(() => _isDeleting = false);

    if (result['success'] == true) {
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.history,
        (route) => false,
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Failed to delete: ${result['message'] ?? 'Could not delete session'}',
        ),
      ),
    );
  }

  void _openReport() {
    final d = _feedbackData ?? const {};

    int n(dynamic v) => v == null ? 0 : (v as num).round();
    List<String> sl(dynamic v) =>
        (v as List?)?.map((e) => e.toString()).toList() ?? const [];

    final suggestions = sl(d['suggestions']);
    final qa = ((d['qa_pairs'] as List?) ?? const [])
        .map<Map<String, String>>((e) => {
              'question': (e['question'] ?? '').toString(),
              'answer': (e['answer'] ?? '').toString(),
            })
        .toList();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfPreviewPage(
          pdfService: PdfService(),
          score: n(d['overall_score']),
          voiceScore: n(d['voice_score']),
          facialScore: n(d['facial_score']),
          contentScore: n(d['content_score']),
          strengths: sl(d['strengths']),
          improvements:
              suggestions.isNotEmpty ? suggestions : sl(d['weaknesses']),
          qaList: qa,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: _primary),
              SizedBox(height: 16),
              Text(
                'Generating your feedback...',
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 64),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                style: const TextStyle(fontSize: 18, color: Colors.black54),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _isLoading = true;
                    _errorMessage = null;
                  });
                  _fetchFeedback();
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final data = _feedbackData ?? {};
    final overallScore = _asDouble(data['overall_score']);
    final voiceScore = _asDouble(data['voice_score']);
    final facialScore = _asDouble(data['facial_score']);
    final contentScore = _asDouble(data['content_score']);
    final strengths = List<String>.from(data['strengths'] ?? []);
    final weaknesses = List<String>.from(data['weaknesses'] ?? []);
    final suggestions = List<String>.from(data['suggestions'] ?? []);
    final qaPairs = List<Map<String, dynamic>>.from(data['qa_pairs'] ?? []);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              _primary,
              _scoreBlue,
              Color(0xB385C4FB),
              _pageGrey,
              _pageGrey,
            ],
            stops: [0, 0.09, 0.21, 0.45, 1.0],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 344),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(0, 34, 0, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(context),
                    const SizedBox(height: 34),
                    _buildOverallScore(overallScore),
                    const SizedBox(height: 42),
                    _buildMetricCards(voiceScore, facialScore, contentScore),
                    const SizedBox(height: 22),
                    _buildFeedbackCard(
                      title: 'Key Strengths',
                      items: strengths.take(3).toList(),
                      icon: Icons.workspace_premium_outlined,
                      color: _greenPill,
                      pillRadius: 100,
                    ),
                    const SizedBox(height: 22),
                    _buildFeedbackCard(
                      title: 'Improvement Suggestions',
                      items: (suggestions.isNotEmpty ? suggestions : weaknesses)
                          .take(3)
                          .toList(),
                      icon: Icons.lightbulb_outline,
                      color: _primary,
                      pillRadius: 16,
                    ),
                    const SizedBox(height: 36),
                    if (qaPairs.isNotEmpty) _buildResponseEvaluation(qaPairs),
                    const SizedBox(height: 32),
                    _buildBottomButtons(context),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  double _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        _circleIconButton(
          icon: Icons.arrow_back_ios_new,
          color: _bodyText,
          onPressed: () => Navigator.pop(context),
        ),
        const Spacer(),
        _circleIconButton(
          icon: Icons.settings_outlined,
          color: _bodyText,
          onPressed: () => Navigator.pushNamed(context, AppRoutes.settings),
        ),
        const SizedBox(width: 10),
        _circleIconButton(
          icon: Icons.delete_outline,
          color: Colors.redAccent,
          onPressed: _isDeleting ? null : _deleteSession,
          isLoading: _isDeleting,
        ),
      ],
    );
  }

  Widget _circleIconButton({
    required IconData icon,
    required Color color,
    required VoidCallback? onPressed,
    bool isLoading = false,
  }) {
    return Container(
      width: 40,
      height: 40,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: IconButton(
        padding: EdgeInsets.zero,
        onPressed: onPressed,
        icon: isLoading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.redAccent,
                ),
              )
            : Icon(icon, size: 18, color: color),
      ),
    );
  }

  Widget _buildOverallScore(double score) {
    return Center(
      child: SizedBox(
        width: 190,
        height: 190,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: const Size(180, 180),
              painter: _CircularScorePainter(
                score: score,
                strokeWidth: 14,
                backgroundColor: _trackLight,
                progressColor: _scoreBlue,
              ),
            ),
            Container(
              width: 130,
              height: 130,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Text(
                '${score.round()}',
                style: const TextStyle(
                  color: _scoreBlue,
                  fontSize: 58,
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                  height: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCards(
    double voiceScore,
    double facialScore,
    double contentScore,
  ) {
    return Row(
      children: [
        Expanded(
          child: _buildMetricCard(
            score: voiceScore,
            label: 'Voice\n& Tone',
            color: _lightBlue,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildMetricCard(
            score: facialScore,
            label: 'Facial\nExpression',
            color: _scoreBlue,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildMetricCard(
            score: contentScore,
            label: 'Content\nQuality',
            color: _deepBlue,
          ),
        ),
      ],
    );
  }

  Widget _buildMetricCard({
    required double score,
    required String label,
    required Color color,
  }) {
    return Container(
      height: 136,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      decoration: _cardDecoration(),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 64,
            height: 64,
            child: CustomPaint(
              painter: _CircularScorePainter(
                score: score,
                strokeWidth: 8,
                backgroundColor: _trackLight,
                progressColor: color,
              ),
              child: Center(
                child: Text(
                  '${score.round()}',
                  style: TextStyle(
                    color: color,
                    fontSize: 24,
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _bodyText,
              fontSize: 12,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
              height: 1.17,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedbackCard({
    required String title,
    required List<String> items,
    required IconData icon,
    required Color color,
    required double pillRadius,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 22),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(pillRadius),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: Colors.white, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w600,
                      height: 1.13,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (items.isNotEmpty) const SizedBox(height: 24),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 5,
                    height: 5,
                    margin: const EdgeInsets.only(top: 8, right: 12),
                    decoration: const BoxDecoration(
                      color: _mutedText,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      item,
                      style: const TextStyle(
                        color: _mutedText,
                        fontSize: 12,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w500,
                        height: 1.58,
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

  Widget _buildResponseEvaluation(List<Map<String, dynamic>> qaPairs) {
    final safeIndex = _selectedQuestion.clamp(0, qaPairs.length - 1);
    final selectedQ = qaPairs[safeIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Response evaluation',
          style: TextStyle(
            color: _bodyText,
            fontSize: 16,
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w600,
            height: 1.13,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 45,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: List.generate(qaPairs.length, (i) {
                  final isSelected = i == safeIndex;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedQuestion = i),
                    child: Container(
                      height: 45,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isSelected ? _selectedTab : Colors.white,
                        border: i == 0
                            ? null
                            : const Border(
                                top: BorderSide(color: Color(0xFFE5E7EB)),
                              ),
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(i == 0 ? 16 : 0),
                          bottomLeft: Radius.circular(
                            i == qaPairs.length - 1 ? 16 : 0,
                          ),
                        ),
                      ),
                      child: Text(
                        'Q${i + 1}',
                        style: TextStyle(
                          color: isSelected ? Colors.white : _bodyText,
                          fontSize: 12,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w500,
                          height: 1.58,
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
            Expanded(
              child: Container(
                constraints: const BoxConstraints(minHeight: 215),
                padding: const EdgeInsets.all(22),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(
                    topRight: Radius.circular(16),
                    bottomRight: Radius.circular(16),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _cardShadow,
                      blurRadius: 21.7,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Q:${selectedQ['question'] ?? ''}',
                      style: const TextStyle(
                        color: _scoreBlue,
                        fontSize: 14,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'A: ${selectedQ['answer'] ?? '(No answer)'}',
                      style: const TextStyle(
                        color: _bodyText,
                        fontSize: 12,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w600,
                        height: 1.58,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBottomButtons(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 46,
            child: OutlinedButton.icon(
              onPressed: _openReport,
              icon: const Icon(Icons.download, size: 18),
              label: const Text('Report'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _primary,
                side: const BorderSide(color: _primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(100),
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w500,
                  height: 1.13,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).pushNamedAndRemoveUntil(
                  AppRoutes.home,
                  (route) => false,
                );
              },
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Practice again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(100),
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w500,
                  height: 1.13,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: const [
        BoxShadow(
          color: _cardShadow,
          blurRadius: 21.7,
          offset: Offset(0, 10),
        ),
      ],
    );
  }
}

class _CircularScorePainter extends CustomPainter {
  final double score;
  final double strokeWidth;
  final Color backgroundColor;
  final Color progressColor;

  _CircularScorePainter({
    required this.score,
    required this.strokeWidth,
    required this.backgroundColor,
    required this.progressColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - strokeWidth) / 2;

    final bgPaint = Paint()
      ..color = backgroundColor
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, bgPaint);

    final progressPaint = Paint()
      ..color = progressColor
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final normalized = score.clamp(0, 100).toDouble() / 100;
    final sweepAngle = 2 * pi * normalized;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      sweepAngle,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CircularScorePainter oldDelegate) {
    return oldDelegate.score != score ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.progressColor != progressColor;
  }
}
