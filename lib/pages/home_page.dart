import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:ai_interview/config/app_icons.dart';
import 'package:ai_interview/pages/interview_duration_page.dart';
import 'package:ai_interview/pages/profile_page.dart';
import 'package:ai_interview/config/app_routes.dart';
import 'package:ai_interview/widgets/custom_bottom_nav.dart';
import 'package:ai_interview/services/auth_service.dart';
import 'package:ai_interview/services/user_service.dart';
import 'package:ai_interview/services/interview_service.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _backgroundColor = Color(0xFFF3F4F6);
  static const _headingColor = Color(0xFF374151);
  static const _bodyColor = Color(0xFF4B5563);
  static const _mutedColor = Color(0xFF9CA3AF);
  static const _actionBlue = Color(0xFF1E83FF);
  static const _softBlue = Color(0xFFD6EAFF);
  static const _cardShadow = BoxShadow(
    color: Color(0x14789FCF),
    blurRadius: 21.7,
    offset: Offset(0, 10),
  );

  String _userName = '';
  Map<String, dynamic>? _profile;
  Map<String, dynamic>? _progress;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final name = await AuthService.getUserName();
    final profile = await UserService.getProfile();
    final metricsResult = await InterviewService.getDashboardMetrics();

    if (!mounted) return;
    setState(() {
      _userName = name;
      _profile = profile;
      if (metricsResult['success'] == true) {
        _progress = metricsResult['data'];
      }
    });
  }

  int _asInt(dynamic value) {
    if (value is num) return value.round();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _userInitial() {
    final trimmed = _userName.trim();
    if (trimmed.isEmpty) return 'U';
    return trimmed.characters.first.toUpperCase();
  }

  String _industryFromProfile() {
    final resume = _profile?['resume'] as String?;
    if (resume == null || resume.trim().isEmpty) return 'Not Set';
    final parts =
        resume.split('|').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    return parts.isNotEmpty ? parts.first : 'Not Set';
  }

  String _targetRoleFromProfile() {
    final resume = _profile?['resume'] as String?;
    if (resume == null || resume.trim().isEmpty) return 'Not Set';
    final parts =
        resume.split('|').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    return parts.length > 1 ? parts[1] : 'Not Set';
  }

  String _experienceLabel(dynamic value) {
    final level = value?.toString().trim() ?? '';
    switch (level.toLowerCase()) {
      case 'junior':
        return '0-2 Years';
      case 'mid':
        return '3-5 Years';
      case 'senior':
        return '5+ Years';
      default:
        return level.isEmpty ? 'Not Set' : level;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              bottom: 90,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 37, 24, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 342),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 24,
                      children: [
                        _buildHeader(context),
                        _buildReadyCard(context),
                        _buildStatsRow(context),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: CustomBottomNav(activeRoute: AppRoutes.home),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            spacing: 12,
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: CircleAvatar(
                  backgroundColor: _softBlue,
                  child: Text(
                    _userInitial(),
                    style: const TextStyle(
                      color: _actionBlue,
                      fontSize: 20,
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 190,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Welcome back \u{1F44B}',
                      style: TextStyle(
                        color: _mutedColor,
                        fontSize: 12,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w500,
                        height: 19 / 12,
                      ),
                    ),
                    Text(
                      _userName.isNotEmpty ? _userName : 'Welcome',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _bodyColor,
                        fontSize: 20,
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w600,
                        height: 24 / 20,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          _circleIconButton(
            icon: Icons.settings_outlined,
            onTap: () => Navigator.pushNamed(context, AppRoutes.settings),
          ),
        ],
      ),
    );
  }

  Widget _circleIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Container(
      width: 36,
      height: 36,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: IconButton(
        icon: Icon(icon, size: 16, color: _bodyColor),
        padding: EdgeInsets.zero,
        onPressed: onTap,
      ),
    );
  }

  Widget _buildReadyCard(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 138,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: _cardDecoration(),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 20,
        children: [
          SizedBox(
            width: 117,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 10,
              children: [
                const Text(
                  'Ready to practice?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _headingColor,
                    fontSize: 20,
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                    height: 24 / 20,
                  ),
                ),
                _buildStartButton(context),
              ],
            ),
          ),
          Image.asset(
            AppIcons.icMic2,
            width: 89,
            height: 138,
            fit: BoxFit.fill,
          ),
        ],
      ),
    );
  }

  Widget _buildStartButton(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(100),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const InterviewDurationPage(),
            ),
          );
        },
        child: Ink(
          width: 117,
          height: 28,
          decoration: BoxDecoration(
            color: _actionBlue,
            borderRadius: BorderRadius.circular(100),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(100),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.center,
                      colors: [Color(0x2EFFFFFF), Color(0x00FFFFFF)],
                    ),
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  SvgPicture.asset(
                    AppIcons.icPlay,
                    width: 16,
                    height: 16,
                    colorFilter:
                        const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                  ),
                  const Text(
                    'Start',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w500,
                      height: 1,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatsRow(BuildContext context) {
    final targetRole = _targetRoleFromProfile();
    final experienceLevel = _experienceLabel(_profile?['experience_level']);
    final industry = _industryFromProfile();
    final totalSessions = _asInt(_progress?['total_sessions']);
    final scoreValue = _asInt(_progress?['average_score']).clamp(0, 100).toInt();
    final weakestCategory = _progress?['weakest_category']?.toString() ?? '';
    final recommendation =
        weakestCategory.trim().isNotEmpty ? weakestCategory : 'Confidence';
    final trendDisplay = totalSessions > 1
        ? 'Improved +10% since last time'
        : totalSessions == 1
            ? 'First score recorded'
            : 'Start practising!';

    return SizedBox(
      height: 372,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          Expanded(
            child: _buildEditProfileCard(
              context,
              industry: industry,
              targetRole: targetRole,
              experience: experienceLevel,
            ),
          ),
          Expanded(
            child: Column(
              spacing: 16,
              children: [
                _buildScoreCard(scoreValue, trendDisplay),
                _buildRecommendedCard(recommendation),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditProfileCard(
    BuildContext context, {
    required String industry,
    required String targetRole,
    required String experience,
  }) {
    return Container(
      height: 372,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: _cardDecoration(),
      child: Column(
        spacing: 12,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Edit Profile',
                style: TextStyle(
                  color: _headingColor,
                  fontSize: 16,
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                  height: 18 / 16,
                ),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(100),
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ProfilePage(),
                      ),
                    );
                    _loadData();
                  },
                  child: Ink(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(
                      color: _actionBlue,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: SvgPicture.asset(
                        AppIcons.icEdit,
                        width: 16,
                        height: 16,
                        colorFilter: const ColorFilter.mode(
                          Colors.white,
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 20,
              children: [
                _buildProfileStat(AppIcons.icWork, 'Industry:', industry),
                _buildProfileStat(
                  AppIcons.icPosition,
                  'Target Position:',
                  targetRole,
                ),
                _buildProfileStat(
                  AppIcons.icProgress,
                  'Experience:',
                  experience,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreCard(int score, String trendText) {
    return Container(
      width: double.infinity,
      height: 234,
      padding: const EdgeInsets.fromLTRB(27, 20, 27, 20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          const SizedBox(
            width: 107,
            child: Text(
              'Last Session Score',
              style: TextStyle(
                color: _headingColor,
                fontSize: 16,
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
                height: 18 / 16,
              ),
            ),
          ),
          Center(child: _ScoreRing(score: score)),
          Center(
            child: SizedBox(
              width: 85,
              child: Text(
                trendText,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _headingColor,
                  fontSize: 10,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w600,
                  height: 12 / 10,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecommendedCard(String recommendation) {
    return Container(
      width: double.infinity,
      height: 120,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          const SizedBox(
            width: 127,
            child: Text(
              'Recommended Practice',
              style: TextStyle(
                color: _headingColor,
                fontSize: 16,
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
                height: 18 / 16,
              ),
            ),
          ),
          Container(
            width: 127,
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFF0661FF)),
              borderRadius: BorderRadius.circular(100),
            ),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  recommendation,
                  maxLines: 1,
                  style: const TextStyle(
                    color: Color(0xFF0661FF),
                    fontSize: 14,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w600,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileStat(String icon, String label, String value) {
    return SizedBox(
      width: 90,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: 4,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: _softBlue,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: SvgPicture.asset(
                icon,
                width: 16,
                height: 16,
                colorFilter: const ColorFilter.mode(
                  _actionBlue,
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _actionBlue,
              fontSize: 12,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w500,
              height: 1,
            ),
          ),
          Text(
            value,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _bodyColor,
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

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: const [_cardShadow],
    );
  }
}

class _ScoreRing extends StatelessWidget {
  const _ScoreRing({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 94,
      height: 94,
      child: CustomPaint(
        painter: _ScoreRingPainter(score / 100),
        child: Center(
          child: Text(
            '$score',
            style: const TextStyle(
              color: Color(0xFF48AAFF),
              fontSize: 40,
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w600,
              height: 48 / 40,
            ),
          ),
        ),
      ),
    );
  }
}

class _ScoreRingPainter extends CustomPainter {
  const _ScoreRingPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 9.0;
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(strokeWidth / 2);
    final clampedProgress = progress.clamp(0.0, 1.0);

    final trackPaint = Paint()
      ..color = const Color(0xFFD6EAFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    final progressPaint = Paint()
      ..color = const Color(0xFF1E83FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    canvas.drawArc(arcRect, -math.pi / 2, math.pi * 2, false, trackPaint);
    canvas.drawArc(
      arcRect,
      -math.pi / 2,
      math.pi * 2 * clampedProgress,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ScoreRingPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
