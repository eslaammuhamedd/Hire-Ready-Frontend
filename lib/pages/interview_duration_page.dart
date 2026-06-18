import 'package:flutter/material.dart';
import 'package:ai_interview/pages/camera/camera_access_page.dart';
import 'package:ai_interview/services/interview_service.dart';

class InterviewDurationPage extends StatefulWidget {
  const InterviewDurationPage({super.key});

  @override
  State<InterviewDurationPage> createState() => _InterviewDurationPageState();
}

class _InterviewDurationPageState extends State<InterviewDurationPage> {
  double _sliderValue = 10.0;
  String? _selectedSession;
  int _testingQuestionCount = 3;

  List<Map<String, dynamic>> _jobs = [];
  int? _selectedJobId;
  bool _loadingJobs = true;

  @override
  void initState() {
    super.initState();
    _loadJobs();
  }

  Future<void> _loadJobs() async {
    final jobs = await InterviewService.getJobs();
    if (mounted) {
      setState(() {
        _jobs = jobs;
        _loadingJobs = false;
      });
    }
  }

  String? get _selectedJobTitle {
    for (final job in _jobs) {
      if (job['id'] == _selectedJobId) {
        return (job['title'] ?? 'Untitled').toString();
      }
    }
    return null;
  }

  Future<void> _showJobPicker() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return SafeArea(
          child: Container(
            margin: const EdgeInsets.all(16),
            constraints: const BoxConstraints(maxHeight: 420),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x26000000),
                  blurRadius: 24,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Target Role',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Color(0xFF6B7280)),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                    itemCount: _jobs.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final job = _jobs[index];
                      final id = job['id'] as int;
                      final title = (job['title'] ?? 'Untitled').toString();
                      final isSelected = id == _selectedJobId;

                      return InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          setState(() => _selectedJobId = id);
                          Navigator.pop(context);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(0xFFE3F2FD)
                                : const Color(0xFFF9FAFB),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected
                                  ? const Color(0xFF1E83FF)
                                  : const Color(0xFFE5E7EB),
                              width: 1.4,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isSelected
                                        ? const Color(0xFF1E83FF)
                                        : Colors.black87,
                                  ),
                                ),
                              ),
                              if (isSelected)
                                const Icon(
                                  Icons.check_circle,
                                  color: Color(0xFF1E83FF),
                                  size: 20,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    _buildSlider(),
                    const SizedBox(height: 24),
                    _buildTitleSection(),
                    const SizedBox(height: 24),
                    _buildJobPicker(),
                    const SizedBox(height: 24),
                    _buildSessionCard(
                      title: 'Quick',
                      questions: '3-5 Questions',
                      description: 'Perfect for a quick warmup',
                      duration: '10 min',
                      value: 'quick',
                    ),
                    const SizedBox(height: 16),
                    _buildSessionCard(
                      title: 'Standard',
                      questions: '6-10 Questions',
                      description: 'Recommended practice session',
                      duration: '15 min',
                      value: 'standard',
                    ),
                    const SizedBox(height: 16),
                    _buildSessionCard(
                      title: 'Full',
                      questions: '11-15 Questions',
                      description: 'Comprehensive interview simulation',
                      duration: '30 min',
                      value: 'full',
                    ),
                    const SizedBox(height: 16),
                    _buildSessionCard(
                      title: 'Testing',
                      questions: '1-5 Questions',
                      description: 'Choose a custom short test',
                      duration: 'Test',
                      value: 'testing',
                    ),
                    if (_selectedSession == 'testing') ...[
                      const SizedBox(height: 12),
                      _buildTestingQuestionSelector(),
                    ],
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: _buildNextButton(context),
            ),
          ],
        ),
      ),
    );
  }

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
            icon: const Icon(
              Icons.arrow_back_ios_new,
              size: 18,
              color: Colors.black54,
            ),
            padding: EdgeInsets.zero,
            onPressed: () {
              Navigator.pop(context);
            },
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
                size: 18, color: Color(0xFF4B5563)),
            padding: EdgeInsets.zero,
            onPressed: () {
              Navigator.pushNamed(context, '/settings');
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSlider() {
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        activeTrackColor: const Color(0xFF1E83FF),
        inactiveTrackColor: const Color(0xFFE3F2FD),
        thumbColor: Colors.white,
        trackHeight: 8,
        trackShape: const RoundedRectSliderTrackShape(),
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 12,
          elevation: 3,
        ),
        overlayColor: const Color(0x291E83FF),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 22),
        activeTickMarkColor: Colors.white,
        inactiveTickMarkColor: const Color(0xFF90CAF9),
      ),
      child: Slider(
        value: _sliderValue,
        min: 10,
        max: 30,
        divisions: 2,
        onChanged: (value) {
          setState(() {
            _sliderValue = value;
            // Update selected session based on slider value
            if (value <= 10) {
              _selectedSession = 'quick';
            } else if (value <= 15) {
              _selectedSession = 'standard';
            } else {
              _selectedSession = 'full';
            }
          });
        },
      ),
    );
  }

  Widget _buildTitleSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Choose Session Length',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Select how long you\'d like to practice',
          style: TextStyle(fontSize: 14, color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildJobPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Target Role',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE3F2FD), width: 1.4),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0F000000),
                blurRadius: 16,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: _loadingJobs
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 12),
                      Text('Loading roles...'),
                    ],
                  ),
                )
              : _jobs.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Text(
                        'No roles available. Seed the backend job positions.',
                        style: TextStyle(color: Colors.redAccent),
                      ),
                    )
                  : Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: _showJobPicker,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 16,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFE3F2FD),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.work_outline,
                                  color: Color(0xFF1E83FF),
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _selectedJobTitle ?? 'Select a role',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: _selectedJobId == null
                                        ? FontWeight.w500
                                        : FontWeight.w700,
                                    color: _selectedJobId == null
                                        ? const Color(0xFF9CA3AF)
                                        : Colors.black87,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: Color(0xFF1E83FF),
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

  Widget _buildSessionCard({
    required String title,
    required String questions,
    required String description,
    required String duration,
    required String value,
  }) {
    final isSelected = _selectedSession == value;
    return InkWell(
      onTap: () {
        setState(() {
          if (_selectedSession == value) {
            _selectedSession = null;
          } else {
            _selectedSession = value;
            // Update slider based on selection
            if (value == 'quick') {
              _sliderValue = 10;
            } else if (value == 'standard') {
              _sliderValue = 15;
            } else if (value == 'full') {
              _sliderValue = 30;
            } else {
              _sliderValue = 10;
            }
          }
        });
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected ? null : Colors.white,
          gradient: isSelected
              ? const LinearGradient(
                  colors: [Color(0xFF83C8FF), Color(0xFF1E83FF)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                )
              : null,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color:
                          isSelected ? Colors.white : const Color(0xFF90CAF9),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    questions,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: isSelected ? Colors.white : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 13,
                      color: isSelected
                          ? Colors.white.withOpacity(0.9)
                          : Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color:
                    isSelected ? Colors.white.withOpacity(0.2) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? Colors.white : const Color(0xFF90CAF9),
                  width: 1.5,
                ),
              ),
              child: Text(
                duration,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : const Color(0xFF90CAF9),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTestingQuestionSelector() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE3F2FD)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Number of questions',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Color(0xFF4B5563),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: List.generate(5, (index) {
              final count = index + 1;
              final isSelected = _testingQuestionCount == count;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: index == 4 ? 0 : 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      setState(() => _testingQuestionCount = count);
                    },
                    child: Container(
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF1E83FF)
                            : const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF1E83FF)
                              : const Color(0xFFE5E7EB),
                        ),
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: isSelected
                              ? Colors.white
                              : const Color(0xFF4B5563),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  int _maxQuestionsForSelectedSession() {
    switch (_selectedSession) {
      case 'testing':
        return _testingQuestionCount;
      case 'quick':
        return 5;
      case 'full':
        return 15;
      case 'standard':
      default:
        return 10;
    }
  }

  Widget _buildNextButton(BuildContext context) {
    final isEnabled = _selectedSession != null && _selectedJobId != null;
    final buttonColor = isEnabled ? const Color(0xFF1E83FF) : Colors.grey[600]!;

    return Container(
      width: double.infinity,
      height: 56,
      decoration: BoxDecoration(
        gradient: isEnabled
            ? const LinearGradient(
                colors: [Color(0xFF1E83FF), Color(0xFF1976D2)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: isEnabled ? null : buttonColor,
        borderRadius: BorderRadius.circular(30),
      ),
      child: ElevatedButton(
        onPressed: isEnabled
            ? () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CameraAccessPage(
                      sessionLength: _selectedSession!,
                      positionId: _selectedJobId!,
                      maxQuestions: _maxQuestionsForSelectedSession(),
                    ),
                  ),
                );
              }
            : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
        ),
        child: const Text(
          'Next',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
