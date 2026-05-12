import 'dart:ui';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

// ==================== ANALYTICS PAGE ====================
class AnalyticsDashboardPage extends StatefulWidget {
  const AnalyticsDashboardPage({super.key});

  @override
  State<AnalyticsDashboardPage> createState() => _AnalyticsDashboardPageState();
}

class _AnalyticsDashboardPageState extends State<AnalyticsDashboardPage>
    with TickerProviderStateMixin {
  // --- Data ---
  List<Map<String, dynamic>> _complaints = [];
  List<Map<String, dynamic>> _harassmentReports = [];
  List<Map<String, dynamic>> _vendors = [];
  bool _isLoading = true;

  // --- Filters ---
  String _selectedRange = '30d'; // '7d', '30d', '90d', 'all'
  late AnimationController _fadeController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _fadeAnim = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _fetchAll();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _fetchAll() async {
    setState(() => _isLoading = true);
    try {
      final complaints = await Supabase.instance.client
          .from('complaints')
          .select()
          .order('created_at', ascending: false);
      final harassment = await Supabase.instance.client
          .from('harassment_reports')
          .select()
          .order('created_at', ascending: false);
      final vendors = await Supabase.instance.client
          .from('vendor_profiles')
          .select()
          .order('created_at', ascending: false);
      if (mounted) {
        setState(() {
          _complaints = List<Map<String, dynamic>>.from(complaints);
          _harassmentReports = List<Map<String, dynamic>>.from(harassment);
          _vendors = List<Map<String, dynamic>>.from(vendors);
          _isLoading = false;
        });
        _fadeController.forward(from: 0);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  DateTime get _rangeStart {
    final now = DateTime.now();
    switch (_selectedRange) {
      case '7d': return now.subtract(const Duration(days: 7));
      case '30d': return now.subtract(const Duration(days: 30));
      case '90d': return now.subtract(const Duration(days: 90));
      default: return DateTime(2000);
    }
  }

  List<Map<String, dynamic>> get _filteredComplaints => _complaints.where((c) {
        final d = DateTime.tryParse(c['created_at']?.toString() ?? '');
        return d != null && d.isAfter(_rangeStart);
      }).toList();

  // ==================== COMPUTED ANALYTICS ====================

  Map<String, int> get _categoryCount {
    final map = <String, int>{};
    for (var c in _filteredComplaints) {
      final cat = c['category']?.toString() ?? 'Other';
      map[cat] = (map[cat] ?? 0) + 1;
    }
    return Map.fromEntries(map.entries.toList()..sort((a, b) => b.value.compareTo(a.value)));
  }

  Map<String, int> get _statusCount {
    final map = <String, int>{'New': 0, 'Assigned': 0, 'Pending': 0, 'Resolved': 0, 'Rejected': 0};
    for (var c in _filteredComplaints) {
      final isNew = c['is_read'] == false;
      if (isNew) {
        map['New'] = (map['New'] ?? 0) + 1;
      } else {
        final s = c['status']?.toString() ?? 'Pending';
        map[s] = (map[s] ?? 0) + 1;
      }
    }
    return map;
  }

  double get _resolutionRate {
    final total = _filteredComplaints.length;
    if (total == 0) return 0;
    final resolved = _filteredComplaints.where((c) => c['status'] == 'Resolved').length;
    return (resolved / total) * 100;
  }

  double get _pendingRate {
    final total = _filteredComplaints.length;
    if (total == 0) return 0;
    final pending = _filteredComplaints.where((c) => c['status'] == 'Pending').length;
    return (pending / total) * 100;
  }

  Map<String, int> get _areaCount {
    final map = <String, int>{};
    for (var c in _filteredComplaints) {
      final area = c['manual_address']?.toString().trim() ??
          c['area']?.toString().trim() ?? 'Unknown Area';
      if (area.isEmpty) continue;
      // Take first part (city/sector)
      final key = area.split(',').first.trim();
      if (key.isEmpty) continue;
      map[key] = (map[key] ?? 0) + 1;
    }
    final sorted = map.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(sorted.take(6));
  }

  // Daily complaints for last N days
  List<_DayData> get _dailyComplaintTrend {
    final days = _selectedRange == '7d' ? 7 : _selectedRange == '30d' ? 30 : 90;
    final now = DateTime.now();
    return List.generate(days, (i) {
      final day = now.subtract(Duration(days: days - 1 - i));
      final count = _filteredComplaints.where((c) {
        final d = DateTime.tryParse(c['created_at']?.toString() ?? '');
        return d != null &&
            d.year == day.year &&
            d.month == day.month &&
            d.day == day.day;
      }).length;
      return _DayData(day, count);
    });
  }

  // Vendor performance: from vendor_profiles table
  List<_VendorPerf> get _vendorPerformance {
    // Build from vendor_profiles - show all approved vendors with their stats
    final approved = _vendors.where((v) => v['is_approved'] == true).toList();
    if (approved.isEmpty) return [];

    final list = approved.map((v) {
      final spec = v['specialization']?.toString() ?? 'Unknown';
      final exp = v['experience_years'] ?? 0;
      final activatedAt = DateTime.tryParse(v['activated_at']?.toString() ?? v['created_at']?.toString() ?? '');
      final now = DateTime.now();
      // Days active since approval
      final daysActive = activatedAt != null ? now.difference(activatedAt).inDays + 1 : 1;

      // Count complaints resolved by this vendor (match by user_id or specialization)
      final userId = v['user_id']?.toString() ?? '';
      final resolved = _complaints.where((c) =>
        c['status'] == 'Resolved' &&
        (c['assigned_to']?.toString() == userId || c['vendor_id']?.toString() == v['id']?.toString())
      ).length;

      final pending = _complaints.where((c) =>
        (c['status'] == 'Pending' || c['status'] == 'Assigned') &&
        (c['assigned_to']?.toString() == userId || c['vendor_id']?.toString() == v['id']?.toString())
      ).length;

      return _VendorPerf(
        name: spec,
        experience: exp is int ? exp : int.tryParse(exp.toString()) ?? 0,
        resolved: resolved,
        pending: pending,
        daysActive: daysActive,
      );
    }).toList()
      ..sort((a, b) => b.resolved.compareTo(a.resolved));

    return list.take(6).toList();
  }

  // Harassment stats
  int get _harassmentNew =>
      _harassmentReports.where((r) => r['is_read'] == false).length;
  int get _harassmentPending =>
      _harassmentReports.where((r) => r['status'] == 'Pending').length;
  int get _harassmentResolved =>
      _harassmentReports.where((r) => r['status'] == 'Resolved').length;

  // Vendor stats
  int get _vendorsPending => _vendors
      .where((v) => v['is_approved'] != true && v['status'] != 'Rejected')
      .length;
  int get _vendorsApproved =>
      _vendors.where((v) => v['is_approved'] == true).length;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: const Color.fromARGB(255, 15, 168, 219),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'ANALYTICS COMMAND',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
            fontSize: 17,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _fetchAll,
            tooltip: 'Refresh',
          )
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.fromARGB(255, 13, 88, 125),
              Color(0xFF025875),
              Color(0xFF136E95),
            ],
          ),
        ),
        child: _isLoading
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: Colors.cyanAccent),
                    SizedBox(height: 16),
                    Text('Loading Analytics...', style: TextStyle(color: Colors.white70, fontSize: 14)),
                  ],
                ),
              )
            : SafeArea(
                child: FadeTransition(
                  opacity: _fadeAnim,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    children: [
                      // --- DATE RANGE FILTER ---
                      _buildDateRangeFilter(),
                      const SizedBox(height: 20),

                      // --- OVERVIEW CARDS ---
                      _sectionLabel('📊 OVERVIEW'),
                      const SizedBox(height: 10),
                      _buildOverviewCards(),
                      const SizedBox(height: 24),

                      // --- COMPLAINT TREND (Line Chart) ---
                      _sectionLabel('📈 COMPLAINT TREND'),
                      const SizedBox(height: 10),
                      _buildTrendChart(),
                      const SizedBox(height: 24),

                      // --- STATUS DISTRIBUTION ---
                      _sectionLabel('🔵 STATUS DISTRIBUTION'),
                      const SizedBox(height: 10),
                      _buildStatusDistribution(),
                      const SizedBox(height: 24),

                      // --- RESOLUTION & PENDING RATES ---
                      _sectionLabel('⚡ PERFORMANCE RATES'),
                      const SizedBox(height: 10),
                      _buildPerformanceRates(),
                      const SizedBox(height: 24),

                      // --- CATEGORY BREAKDOWN ---
                      _sectionLabel('🗂 CATEGORY BREAKDOWN'),
                      const SizedBox(height: 10),
                      _buildCategoryChart(),
                      const SizedBox(height: 24),

                      // --- HOT AREAS ---
                      _sectionLabel('📍 HIGH-COMPLAINT AREAS'),
                      const SizedBox(height: 10),
                      _buildAreaHeatList(),
                      const SizedBox(height: 24),

                      // --- VENDOR PERFORMANCE ---
                      _sectionLabel('🏆 VENDOR PERFORMANCE'),
                      const SizedBox(height: 10),
                      _buildVendorPerformance(),
                      const SizedBox(height: 24),

                      // --- HARASSMENT SUMMARY ---
                      _sectionLabel('🛡 HARASSMENT REPORTS'),
                      const SizedBox(height: 10),
                      _buildHarassmentSummary(),
                      const SizedBox(height: 24),

                      // --- VENDOR APPROVAL SUMMARY ---
                      _sectionLabel('🏢 VENDOR APPROVALS'),
                      const SizedBox(height: 10),
                      _buildVendorApprovalSummary(),
                      const SizedBox(height: 30),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  // ==================== WIDGETS ====================

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.cyanAccent,
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
          ),
        ),
      );

  Widget _glassCard({required Widget child, Color? borderColor}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor ?? Colors.white.withOpacity(0.12)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.18),
            blurRadius: 12,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: child,
    );
  }

  // --- DATE RANGE FILTER ---
  Widget _buildDateRangeFilter() {
    final options = [
      ('7d', '7 DAYS'),
      ('30d', '30 DAYS'),
      ('90d', '90 DAYS'),
      ('all', 'ALL TIME'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: options.map((opt) {
          final selected = _selectedRange == opt.$1;
          return GestureDetector(
            onTap: () {
              setState(() => _selectedRange = opt.$1);
              _fadeController.forward(from: 0);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
              decoration: BoxDecoration(
                color: selected ? Colors.cyanAccent.withOpacity(0.18) : Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(20),
                border: selected
                    ? Border.all(color: Colors.cyanAccent, width: 1.5)
                    : Border.all(color: Colors.white12),
              ),
              child: Text(
                opt.$2,
                style: TextStyle(
                  color: selected ? Colors.cyanAccent : Colors.white60,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // --- OVERVIEW CARDS ---
  Widget _buildOverviewCards() {
    final total = _filteredComplaints.length;
    final resolved = _filteredComplaints.where((c) => c['status'] == 'Resolved').length;
    final pending = _filteredComplaints.where((c) => c['status'] == 'Pending').length;
    final newC = _filteredComplaints.where((c) => c['is_read'] == false).length;

    final cards = [
      _OCard('TOTAL', total.toString(), Colors.cyanAccent, Icons.bar_chart_rounded),
      _OCard('RESOLVED', resolved.toString(), Colors.greenAccent, Icons.check_circle_outline),
      _OCard('PENDING', pending.toString(), Colors.orangeAccent, Icons.hourglass_top_rounded),
      _OCard('NEW', newC.toString(), Colors.blueAccent, Icons.fiber_new_rounded),
    ];

    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 4.7,
      children: cards.map((c) => _overviewCard(c)).toList(),
    );
  }

  Widget _overviewCard(_OCard c) {
    return _glassCard(
      borderColor: c.color.withOpacity(0.3),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: c.color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(c.icon, color: c.color, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    c.value,
                    style: TextStyle(
                      color: c.color,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                  Text(
                    c.label,
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- TREND CHART ---
  Widget _buildTrendChart() {
    final data = _dailyComplaintTrend;
    final maxVal = data.map((d) => d.count).fold(1, (a, b) => a > b ? a : b);
    // Only show every Nth label to avoid clutter
    final labelStep = data.length <= 7 ? 1 : data.length <= 30 ? 5 : 15;

    return _glassCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Complaints per Day',
              style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 140,
              child: CustomPaint(
                painter: _TrendChartPainter(data: data, maxVal: maxVal),
                child: Container(),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(data.length, (i) {
                if (i % labelStep != 0 && i != data.length - 1) return const SizedBox.shrink();
                return Text(
                  DateFormat('d/M').format(data[i].date),
                  style: const TextStyle(color: Colors.white38, fontSize: 9),
                );
              }).where((w) => w is! SizedBox || (w as SizedBox).width == null).toList()
                ..removeWhere((w) => w is SizedBox),
            ),
          ],
        ),
      ),
    );
  }

  // --- STATUS DISTRIBUTION ---
  Widget _buildStatusDistribution() {
    final statusMap = _statusCount;
    final total = statusMap.values.fold(0, (a, b) => a + b);

    final colors = {
      'New': Colors.blueAccent,
      'Assigned': const Color(0xFF4EA4EB),
      'Pending': Colors.orangeAccent,
      'Resolved': Colors.greenAccent,
      'Rejected': Colors.redAccent,
    };

    return _glassCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            // Donut Chart with centered text via Stack
            SizedBox(
              width: 120,
              height: 120,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size(120, 120),
                    painter: _DonutChartPainter(
                      values: statusMap.values.map((v) => v.toDouble()).toList(),
                      colors: statusMap.keys.map((k) => colors[k] ?? Colors.white).toList(),
                      total: total.toDouble(),
                    ),
                  ),
                  Text(
                    total.toString(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 20),
            // Legend
            Expanded(
              child: Column(
                children: statusMap.entries.map((e) {
                  final pct = total == 0 ? 0.0 : (e.value / total) * 100;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: colors[e.key] ?? Colors.white,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            e.key,
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ),
                        Text(
                          '${e.value}  (${pct.toStringAsFixed(1)}%)',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- PERFORMANCE RATES ---
  Widget _buildPerformanceRates() {
    return Row(
      children: [
        Expanded(child: _rateCard('Resolution Rate', _resolutionRate, Colors.greenAccent, Icons.check_circle_outline_rounded)),
        const SizedBox(width: 12),
        Expanded(child: _rateCard('Pending Rate', _pendingRate, Colors.orangeAccent, Icons.hourglass_top_rounded)),
      ],
    );
  }

  Widget _rateCard(String label, double value, Color color, IconData icon) {
    return _glassCard(
      borderColor: color.withOpacity(0.25),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${value.toStringAsFixed(1)}%',
              style: TextStyle(color: color, fontSize: 28, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: value / 100,
                backgroundColor: Colors.white10,
                valueColor: AlwaysStoppedAnimation<Color>(color),
                minHeight: 5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- CATEGORY BAR CHART ---
  Widget _buildCategoryChart() {
    final cats = _categoryCount;
    if (cats.isEmpty) {
      return _glassCard(
        child: const Padding(
          padding: EdgeInsets.all(30),
          child: Center(child: Text('No data', style: TextStyle(color: Colors.white38))),
        ),
      );
    }
    final maxVal = cats.values.first;
    final catColors = [
      Colors.cyanAccent, Colors.purpleAccent, Colors.orangeAccent,
      Colors.greenAccent, Colors.pinkAccent, Colors.blueAccent,
    ];

    return _glassCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: cats.entries.toList().asMap().entries.map((entry) {
            final i = entry.key;
            final cat = entry.value;
            final pct = maxVal == 0 ? 0.0 : cat.value / maxVal;
            final color = catColors[i % catColors.length];
            final totalF = _filteredComplaints.length;
            final catPct = totalF == 0 ? 0.0 : (cat.value / totalF) * 100;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          cat.key,
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${cat.value}  (${catPct.toStringAsFixed(1)}%)',
                        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: pct,
                      backgroundColor: Colors.white10,
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                      minHeight: 8,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // --- AREA HEATMAP LIST ---
  Widget _buildAreaHeatList() {
    final areas = _areaCount;
    if (areas.isEmpty) {
      return _glassCard(
        child: const Padding(
          padding: EdgeInsets.all(30),
          child: Center(child: Text('No location data', style: TextStyle(color: Colors.white38))),
        ),
      );
    }
    final maxVal = areas.values.first;
    final areaColors = [
      Colors.redAccent, Colors.orangeAccent, Colors.yellowAccent,
      Colors.greenAccent, Colors.cyanAccent, Colors.blueAccent,
    ];

    return _glassCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: areas.entries.toList().asMap().entries.map((entry) {
            final i = entry.key;
            final area = entry.value;
            final pct = maxVal == 0 ? 0.0 : area.value / maxVal;
            final color = areaColors[i % areaColors.length];

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.15),
                      shape: BoxShape.circle,
                      border: Border.all(color: color.withOpacity(0.4)),
                    ),
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w900),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          area.key,
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: pct,
                            backgroundColor: Colors.white10,
                            valueColor: AlwaysStoppedAnimation<Color>(color),
                            minHeight: 5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    area.value.toString(),
                    style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 15),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // --- VENDOR PERFORMANCE ---
  Widget _buildVendorPerformance() {
    final perfs = _vendorPerformance;
    if (perfs.isEmpty) {
      return _glassCard(
        child: const Padding(
          padding: EdgeInsets.all(30),
          child: Center(
            child: Text(
              'No approved vendors yet',
              style: TextStyle(color: Colors.white38),
            ),
          ),
        ),
      );
    }

    return Column(
      children: perfs.map((v) {
        Color ratingColor = Colors.blueAccent;
        if (v.rating.contains('TOP')) ratingColor = Colors.amber;
        else if (v.rating.contains('GOOD')) ratingColor = Colors.greenAccent;
        else if (v.rating.contains('ACTIVE')) ratingColor = Colors.cyanAccent;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          child: _glassCard(
            borderColor: ratingColor.withOpacity(0.2),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  // Rating badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: ratingColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: ratingColor.withOpacity(0.3)),
                    ),
                    child: Text(
                      v.rating,
                      style: TextStyle(color: ratingColor, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Name + experience
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          v.name,
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${v.experience} yrs exp  •  ${v.daysActive}d active',
                          style: const TextStyle(color: Colors.white38, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Stats
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.check_circle, color: Colors.greenAccent, size: 12),
                          const SizedBox(width: 4),
                          Text(
                            '${v.resolved} resolved',
                            style: const TextStyle(color: Colors.greenAccent, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(Icons.hourglass_top, color: Colors.orangeAccent, size: 12),
                          const SizedBox(width: 4),
                          Text(
                            '${v.pending} pending',
                            style: const TextStyle(color: Colors.orangeAccent, fontSize: 11),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // --- HARASSMENT SUMMARY ---
  Widget _buildHarassmentSummary() {
    return _glassCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _summaryBadge('TOTAL', _harassmentReports.length.toString(), Colors.cyanAccent),
            _vDivider(),
            _summaryBadge('NEW', _harassmentNew.toString(), Colors.blueAccent),
            _vDivider(),
            _summaryBadge('PENDING', _harassmentPending.toString(), Colors.orangeAccent),
            _vDivider(),
            _summaryBadge('RESOLVED', _harassmentResolved.toString(), Colors.greenAccent),
          ],
        ),
      ),
    );
  }

  // --- VENDOR APPROVAL SUMMARY ---
  Widget _buildVendorApprovalSummary() {
    return _glassCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _summaryBadge('TOTAL', _vendors.length.toString(), Colors.cyanAccent),
            _vDivider(),
            _summaryBadge('PENDING', _vendorsPending.toString(), Colors.orangeAccent),
            _vDivider(),
            _summaryBadge('APPROVED', _vendorsApproved.toString(), Colors.greenAccent),
            _vDivider(),
            _summaryBadge('REJECTED',
                _vendors.where((v) => v['status'] == 'Rejected').length.toString(),
                Colors.redAccent),
          ],
        ),
      ),
    );
  }

  Widget _summaryBadge(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: TextStyle(color: color, fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: Colors.white60, fontSize: 8, fontWeight: FontWeight.bold, letterSpacing: 1)),
      ],
    );
  }

  Widget _vDivider() => Container(width: 1, height: 30, color: Colors.white10);
}

// ==================== DATA MODELS ====================

class _DayData {
  final DateTime date;
  final int count;
  _DayData(this.date, this.count);
}

class _VendorStats {
  int total = 0;
  int onTime = 0;
}

class _VendorPerf {
  final String name;
  final int experience;
  final int resolved;
  final int pending;
  final int daysActive;
  _VendorPerf({
    required this.name,
    required this.experience,
    required this.resolved,
    required this.pending,
    required this.daysActive,
  });
  String get rating {
    if (resolved >= 10) return '⭐ TOP';
    if (resolved >= 5) return '✅ GOOD';
    if (resolved >= 1) return '🔵 ACTIVE';
    return '🆕 NEW';
  }
}

class _OCard {
  final String label;
  final String value;
  final Color color;
  final IconData icon;
  _OCard(this.label, this.value, this.color, this.icon);
}

// ==================== CUSTOM PAINTERS ====================

class _TrendChartPainter extends CustomPainter {
  final List<_DayData> data;
  final int maxVal;

  _TrendChartPainter({required this.data, required this.maxVal});

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final gridPaint = Paint()
      ..color = Colors.white.withOpacity(0.06)
      ..strokeWidth = 1;

    // Grid lines
    for (int i = 0; i <= 4; i++) {
      final y = size.height - (i / 4) * size.height;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Line + fill
    final linePaint = Paint()
      ..color = Colors.cyanAccent
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.cyanAccent.withOpacity(0.18),
          Colors.cyanAccent.withOpacity(0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    final path = Path();
    final fillPath = Path();
    final n = data.length;

    for (int i = 0; i < n; i++) {
      final x = (i / (n - 1)) * size.width;
      final yVal = maxVal == 0 ? 0.0 : (data[i].count / maxVal);
      final y = size.height - yVal * size.height;
      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
      // Dots
      if (n <= 30) {
        canvas.drawCircle(
          Offset(x, y),
          3,
          Paint()..color = Colors.cyanAccent,
        );
      }
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _DonutChartPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;
  final double total;

  _DonutChartPainter({
    required this.values,
    required this.colors,
    required this.total,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2;
    final strokeWidth = radius * 0.42;

    final bgPaint = Paint()
      ..color = Colors.white.withOpacity(0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius - strokeWidth / 2, bgPaint);

    if (total == 0) return;

    double startAngle = -pi / 2;
    for (int i = 0; i < values.length; i++) {
      if (values[i] == 0) continue;
      final sweep = (values[i] / total) * 2 * pi;
      final paint = Paint()
        ..color = colors[i % colors.length]
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - strokeWidth / 2),
        startAngle + 0.04,
        sweep - 0.08,
        false,
        paint,
      );
      startAngle += sweep;
    }

    // Center text drawn via canvas directly (no TextPainter/ParagraphBuilder needed)
    // Text is overlaid via Stack widget in _buildStatusDistribution
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}