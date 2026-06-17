import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ai_interview/config/app_routes.dart';
import 'package:ai_interview/widgets/custom_bottom_nav.dart';
import 'package:ai_interview/services/interview_service.dart';
import 'package:ai_interview/pages/feedback_page.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  static const _backgroundColor = Color(0xFFF3F4F6);
  static const _titleColor = Color(0xFF374151);
  static const _mutedTextColor = Color(0xFF9CA3AF);
  static const _actionBlue = Color(0xFF1E83FF);

  List<Map<String, dynamic>> _sessions = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    final sessions = await InterviewService.getSessionHistory();
    if (mounted) {
      setState(() {
        _sessions = sessions;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Count all active/past sessions
    final completedSessions = _sessions;

    return Scaffold(
      backgroundColor: _backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 37, 24, 0),
              child: _buildAppBar(context),
            ),
            const SizedBox(height: 35),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child:
                          CircularProgressIndicator(color: _actionBlue),
                    )
                  : _sessions.isEmpty
                      ? _buildEmptyState()
                      : SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildTitleSection(completedSessions.length),
                              const SizedBox(height: 16),
                              ..._sessions
                                  .map((session) => _buildSessionCard(session)),
                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
            ),
            // Bottom nav
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: CustomBottomNav(activeRoute: AppRoutes.history),
            ),
          ],
        ),
      ),
    );
  }

  // ── App Bar ──────────────────────────────────────────────────────────
  Widget _buildAppBar(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Back button
        Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new,
                size: 18, color: _titleColor),
            padding: EdgeInsets.zero,
            onPressed: () => Navigator.pop(context),
          ),
        ),
        // Settings button
        Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: IconButton(
            icon: const Icon(Icons.settings_outlined,
                size: 18, color: _titleColor),
            padding: EdgeInsets.zero,
            onPressed: () {
              Navigator.pushNamed(context, AppRoutes.settings);
            },
          ),
        ),
      ],
    );
  }

  // ── Title Section ───────────────────────────────────────────────────
  Widget _buildTitleSection(int completedCount) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Session History',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              fontFamily: 'Poppins',
              height: 1,
              color: _titleColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$completedCount sessions completed',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              fontFamily: 'Inter',
              height: 1,
              color: _mutedTextColor,
            ),
          ),
        ],
      ),
    );
  }

  // ── Empty State ─────────────────────────────────────────────────────
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          const Text(
            'No sessions yet',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              fontFamily: 'Poppins',
              color: Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Start a practice session to see your history here',
            style: TextStyle(fontSize: 14, color: Color(0xFF9CA3AF)),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ── Session Card ────────────────────────────────────────────────────
  Widget _buildSessionCard(Map<String, dynamic> session) {
    // Parse date
    final startTime = session['start_time'] != null
        ? DateTime.tryParse(session['start_time'])
        : null;
    final dateStr = startTime != null
        ? DateFormat('MMM dd, yyyy').format(startTime)
        : 'Unknown date';

    // Type label
    final lengthType = session['length_type'] ?? 'standard';
    final typeLabel = _capitalize(lengthType);

    // Duration
    final durationMinutes = session['duration_minutes'] ?? 0;
    final durationStr = '${durationMinutes}min';

    // Score
    final score = session['overall_score'];
    final scoreInt = score is num ? score.round() : 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(32, 28, 32, 28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14789FCF),
              blurRadius: 21.7,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          children: [
            // Top row: Date + Type/Duration on left, Score badge on right
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Date and type info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dateStr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Poppins',
                          height: 1.125,
                          color: _actionBlue,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$typeLabel • $durationStr',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          fontFamily: 'Inter',
                          height: 1,
                          color: _mutedTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                _buildScoreBadge(scoreInt),
              ],
            ),
            const SizedBox(height: 20),
            _buildReportButton(session['id'] as int),
          ],
        ),
      ),
    );
  }

  Widget _buildReportButton(int sessionId) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(100),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => FeedbackPage(sessionId: sessionId),
            ),
          );
        },
        child: Ink(
          width: double.infinity,
          height: 46,
          decoration: BoxDecoration(
            color: _actionBlue,
            borderRadius: BorderRadius.circular(100),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(100),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.center,
                        colors: [
                          Color(0x2EFFFFFF),
                          Color(0x00FFFFFF),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const Text(
                'View Report',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  fontFamily: 'Poppins',
                  height: 1.125,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Score Badge ─────────────────────────────────────────────────────
  Widget _buildScoreBadge(int score) {
    Color badgeColor;
    if (score <= 0) {
      badgeColor = const Color(0xFFAEB7C4);
    } else if (score >= 80) {
      badgeColor = const Color(0xFF39CEA0);
    } else if (score >= 60) {
      badgeColor = const Color(0xFFFC9947);
    } else {
      badgeColor = const Color(0xFFEC7D81);
    }

    return Container(
      constraints: const BoxConstraints(minWidth: 38, minHeight: 35),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: badgeColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.center,
                    colors: [
                      Color(0x2EFFFFFF),
                      Color(0x00FFFFFF),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Text(
            '$score%',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w500,
              fontFamily: 'Inter',
              fontSize: 12,
              height: 19 / 12,
            ),
          ),
        ],
      ),
    );
  }

  // ── Helpers ─────────────────────────────────────────────────────────
  String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }
}
