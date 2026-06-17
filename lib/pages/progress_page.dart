import 'package:flutter/material.dart';
import 'package:ai_interview/config/app_routes.dart';
import 'package:ai_interview/services/interview_service.dart';
import 'package:ai_interview/widgets/custom_bottom_nav.dart';

class ProgressPage extends StatefulWidget {
  const ProgressPage({super.key});

  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await InterviewService.getProgressSummary();
    if (!mounted) return;

    if (result['success'] == true) {
      setState(() {
        _data = (result['data'] as Map<String, dynamic>?) ?? {};
        _error = null;
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _error = result['message'] ?? 'Could not load progress';
      _isLoading = false;
    });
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
              child: _isLoading
                  ? const Center(
                      child:
                          CircularProgressIndicator(color: Color(0xFF1E83FF)),
                    )
                  : _error != null
                      ? _buildErrorState()
                      : SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 4,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 8),
                              _buildTitleSection(),
                              const SizedBox(height: 24),
                              _buildMetricsRow(),
                              const SizedBox(height: 20),
                              _buildPerformanceTrendCard(),
                              const SizedBox(height: 16),
                              _buildCategoryPerformanceCard(),
                              const SizedBox(height: 24),
                            ],
                          ),
                        ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: CustomBottomNav(activeRoute: AppRoutes.progress),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 56),
            const SizedBox(height: 16),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontFamily: 'Inter',
                fontWeight: FontWeight.w500,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _isLoading = true;
                  _error = null;
                });
                _load();
              },
              child: const Text(
                'Retry',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Map<String, dynamic> get _progress => _data ?? <String, dynamic>{};

  List<Map<String, dynamic>> get _trend {
    final trend = _progress['trend'];
    if (trend is List) return trend.cast<Map<String, dynamic>>();
    return [];
  }

  num _asNum(dynamic value) => value is num ? value : 0;

  String _formatMinutes(dynamic value) {
    final minutes = _asNum(value).round();
    if (minutes < 60) return '${minutes}m';

    final hours = minutes / 60;
    if (minutes % 60 == 0) return '${hours.round()}h';
    return '${hours.toStringAsFixed(1)}h';
  }

  List<String> _xLabels(int length) {
    return List.generate(length, (index) => '#${index + 1}');
  }

  Widget _buildTrendPlaceholder() {
    return const Center(
      child: Text(
        'Complete more sessions to see your trend',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 14,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w500,
          color: Color(0xFF9CA3AF),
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
            icon: const Icon(Icons.arrow_back_ios_new,
                size: 18, color: Colors.black54),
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
              Navigator.pushNamed(context, AppRoutes.settings);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTitleSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Progress',
          style: TextStyle(
            fontSize: 28,
            fontFamily: 'Poppins',
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Track your improvement over time',
          style: TextStyle(
            fontSize: 14,
            fontFamily: 'Inter',
            fontWeight: FontWeight.w500,
            color: Color.fromARGB(255, 55, 54, 54),
          ),
        ),
      ],
    );
  }

  Widget _buildMetricsRow() {
    final avgScore = _asNum(_progress['avg_score']).round().toString();
    final bestScore = _asNum(_progress['best_score']).round().toString();
    final practiceTime = _formatMinutes(_progress['total_practice_minutes']);
    final sessions = _asNum(_progress['completed_sessions']).round().toString();

    return LayoutBuilder(
      builder: (context, constraints) {
        final gridWidth =
            constraints.maxWidth >= 342 ? 342.0 : constraints.maxWidth;

        return Center(
          child: SizedBox(
            width: gridWidth,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _buildMetricCard(
                        label: 'Avg \nScore',
                        value: avgScore,
                        color: const Color(0xFFFC9947),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildMetricCard(
                        label: 'Best\nScore',
                        value: bestScore,
                        color: const Color(0xFF39CEA0),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _buildMetricCard(
                        label: 'Practice\nTime',
                        value: practiceTime,
                        color: const Color(0xFF48AAFF),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildMetricCard(
                        label: 'Session numbers',
                        value: sessions,
                        color: const Color(0xFF48AAFF),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMetricCard({
    required String label,
    required String value,
    required Color color,
  }) {
    const radius = BorderRadius.all(Radius.circular(16));

    return _InnerShadow(
      borderRadius: radius,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: color,
          borderRadius: radius,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                  height: 1.38,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 11),
            SizedBox(
              width: double.infinity,
              height: 39,
              child: OverflowBox(
                minHeight: 56,
                maxHeight: 56,
                alignment: Alignment.centerRight,
                child: SizedBox(
                  width: double.infinity,
                  child: Text(
                    value,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 48,
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                      height: 1.17,
                      color: Colors.white,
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

  Widget _buildPerformanceTrendCard() {
    final trend = _trend;
    final scores =
        trend.map((session) => _asNum(session['final_score']).toDouble()).toList();
    final labels = _xLabels(trend.length);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Performance Trend',
            style: TextStyle(
              fontSize: 16,
              fontFamily: 'Poppins',
              fontWeight: FontWeight.bold,
              color: Colors.black,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 180,
            child: trend.length >= 2
                ? _buildLineChart(
                    dataPoints: scores,
                    lineColor: Colors.purple,
                    xLabels: labels,
                    showLegend: false,
                  )
                : _buildTrendPlaceholder(),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryPerformanceCard() {
    final trend = _trend;
    final labels = _xLabels(trend.length);
    final facial = trend
        .map((session) => _asNum(session['behavioral_score']).toDouble())
        .toList();
    final voice = trend
        .map((session) => _asNum(session['communication_score']).toDouble())
        .toList();
    final content = trend
        .map((session) => _asNum(session['technical_score']).toDouble())
        .toList();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Category Performance',
            style: TextStyle(
              fontSize: 16,
              fontFamily: 'Poppins',
              fontWeight: FontWeight.bold,
              color: Colors.black,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 180,
            child: trend.length >= 2
                ? _buildMultiLineChart(
                    series: [facial, voice, content],
                    colors: const [
                      Colors.purple,
                      Color(0xFF1E83FF),
                      Color(0xFF6A1B9A),
                    ],
                    xLabels: labels,
                  )
                : _buildTrendPlaceholder(),
          ),
          const SizedBox(height: 16),
          _buildLegend(),
        ],
      ),
    );
  }

  Widget _buildLineChart({
    required List<double> dataPoints,
    required Color lineColor,
    required List<String> xLabels,
    bool showLegend = false,
  }) {
    return CustomPaint(
      size: const Size(double.infinity, 180),
      painter: _LineChartPainter(
        dataPoints: dataPoints,
        lineColor: lineColor,
        xLabels: xLabels,
      ),
    );
  }

  Widget _buildMultiLineChart({
    required List<List<double>> series,
    required List<Color> colors,
    required List<String> xLabels,
  }) {
    return CustomPaint(
      size: const Size(double.infinity, 180),
      painter: _MultiLineChartPainter(
        series: series,
        colors: colors,
        xLabels: xLabels,
      ),
    );
  }

  Widget _buildLegend() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildLegendItem('Facial', Colors.purple),
        const SizedBox(width: 20),
        _buildLegendItem('Voice', const Color(0xFF1E83FF)),
        const SizedBox(width: 20),
        _buildLegendItem('Content', const Color(0xFF6A1B9A)),
      ],
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontFamily: 'Inter',
            fontWeight: FontWeight.w500,
            color: Colors.grey,
          ),
        ),
      ],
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

class _LineChartPainter extends CustomPainter {
  final List<double> dataPoints;
  final Color lineColor;
  final List<String> xLabels;

  _LineChartPainter({
    required this.dataPoints,
    required this.lineColor,
    required this.xLabels,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    final yAxisLabels = [0, 25, 50, 75, 100];
    final padding = 40.0;
    final chartWidth = size.width - padding * 2;
    final chartHeight = size.height - padding * 2;

    // Draw Y-axis labels
    final textStyle = const TextStyle(
      fontSize: 10,
      fontFamily: 'Inter',
      fontWeight: FontWeight.w500,
      color: Colors.grey,
    );
    for (int i = 0; i < yAxisLabels.length; i++) {
      final y = padding + (chartHeight / (yAxisLabels.length - 1)) * i;
      final textPainter = TextPainter(
        text: TextSpan(
          text: yAxisLabels[yAxisLabels.length - 1 - i].toString(),
          style: textStyle,
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(0, y - textPainter.height / 2));
    }

    // Draw X-axis labels
    for (int i = 0; i < xLabels.length; i++) {
      final x = padding + (chartWidth / (xLabels.length - 1)) * i;
      final textPainter = TextPainter(
        text: TextSpan(text: xLabels[i], style: textStyle),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(x - textPainter.width / 2, size.height - padding + 8),
      );
    }

    // Draw grid lines
    final gridPaint = Paint()
      ..color = Colors.grey.withOpacity(0.1)
      ..strokeWidth = 1;
    for (int i = 0; i < yAxisLabels.length; i++) {
      final y = padding + (chartHeight / (yAxisLabels.length - 1)) * i;
      canvas.drawLine(
        Offset(padding, y),
        Offset(size.width - padding, y),
        gridPaint,
      );
    }

    // Draw line
    if (dataPoints.length >= 2) {
      final path = Path();
      for (int i = 0; i < dataPoints.length; i++) {
        final x = padding + (chartWidth / (dataPoints.length - 1)) * i;
        final y = padding + chartHeight - (chartHeight * dataPoints[i] / 100);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);

      // Draw points
      final pointPaint = Paint()
        ..color = lineColor
        ..style = PaintingStyle.fill;
      for (int i = 0; i < dataPoints.length; i++) {
        final x = padding + (chartWidth / (dataPoints.length - 1)) * i;
        final y = padding + chartHeight - (chartHeight * dataPoints[i] / 100);
        canvas.drawCircle(Offset(x, y), 4, pointPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) {
    return oldDelegate.dataPoints != dataPoints ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.xLabels != xLabels;
  }
}

class _MultiLineChartPainter extends CustomPainter {
  final List<List<double>> series;
  final List<Color> colors;
  final List<String> xLabels;

  _MultiLineChartPainter({
    required this.series,
    required this.colors,
    required this.xLabels,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final yAxisLabels = [0, 25, 50, 75, 100];
    final padding = 40.0;
    final chartWidth = size.width - padding * 2;
    final chartHeight = size.height - padding * 2;

    // Draw Y-axis labels
    final textStyle = const TextStyle(
      fontSize: 10,
      fontFamily: 'Inter',
      fontWeight: FontWeight.w500,
      color: Colors.grey,
    );
    for (int i = 0; i < yAxisLabels.length; i++) {
      final y = padding + (chartHeight / (yAxisLabels.length - 1)) * i;
      final textPainter = TextPainter(
        text: TextSpan(
          text: yAxisLabels[yAxisLabels.length - 1 - i].toString(),
          style: textStyle,
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(0, y - textPainter.height / 2));
    }

    // Draw X-axis labels
    for (int i = 0; i < xLabels.length; i++) {
      final x = padding + (chartWidth / (xLabels.length - 1)) * i;
      final textPainter = TextPainter(
        text: TextSpan(text: xLabels[i], style: textStyle),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(x - textPainter.width / 2, size.height - padding + 8),
      );
    }

    // Draw grid lines
    final gridPaint = Paint()
      ..color = Colors.grey.withOpacity(0.1)
      ..strokeWidth = 1;
    for (int i = 0; i < yAxisLabels.length; i++) {
      final y = padding + (chartHeight / (yAxisLabels.length - 1)) * i;
      canvas.drawLine(
        Offset(padding, y),
        Offset(size.width - padding, y),
        gridPaint,
      );
    }

    for (int lineIndex = 0; lineIndex < series.length; lineIndex++) {
      final points = series[lineIndex];
      if (points.length < 2) continue;
      final color = colors[lineIndex];
      final paint = Paint()
        ..color = color
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke;

      final path = Path();
      for (int i = 0; i < points.length; i++) {
        final x = padding + (chartWidth / (points.length - 1)) * i;
        final y = padding + chartHeight - (chartHeight * points[i] / 100);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);

      // Draw points
      final pointPaint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      for (int i = 0; i < points.length; i++) {
        final x = padding + (chartWidth / (points.length - 1)) * i;
        final y = padding + chartHeight - (chartHeight * points[i] / 100);
        canvas.drawCircle(Offset(x, y), 4, pointPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MultiLineChartPainter oldDelegate) {
    return oldDelegate.series != series ||
        oldDelegate.colors != colors ||
        oldDelegate.xLabels != xLabels;
  }
}
