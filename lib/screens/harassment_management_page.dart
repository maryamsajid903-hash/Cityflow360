import 'dart:ui';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:animate_do/animate_do.dart';

class HarassmentManagementPage extends StatefulWidget {
  final String? filter; // 'NEW', 'PENDING', 'RESOLVED', 'REJECTED'
  const HarassmentManagementPage({super.key, this.filter});

  @override
  State<HarassmentManagementPage> createState() => _HarassmentManagementPageState();
}

class _HarassmentManagementPageState extends State<HarassmentManagementPage> with TickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> _allReports = [];
  bool _isLoading = true;
  StreamSubscription? _reportSubscription;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() => setState(() {}));
    _handleIncomingFilter();
    _setupRealtimeReports();
  }

  // --- DATABASE & LOGIC ---

  void _setupRealtimeReports() {
    _reportSubscription = Supabase.instance.client
        .from('harassment_reports')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .listen((List<Map<String, dynamic>> data) {
      if (mounted) {
        setState(() {
          _allReports = data;
          _isLoading = false;
        });
      }
    });
  }

  void _handleIncomingFilter() {
    if (widget.filter == null) return;
    int initialIndex = 0;
    switch (widget.filter!.toUpperCase()) {
      case 'PENDING': initialIndex = 1; break;
      case 'RESOLVED': initialIndex = 2; break;
      case 'REJECTED': initialIndex = 3; break;
      default: initialIndex = 0;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tabController.animateTo(initialIndex);
    });
  }

  @override
  void dispose() {
    _reportSubscription?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _getFilteredList(String tabType) {
    List<Map<String, dynamic>> filtered = [];
    switch (tabType.toUpperCase()) {
      case 'NEW':
        filtered = _allReports.where((r) => r['is_read'] == false).toList();
        break;
      case 'PENDING':
        filtered = _allReports.where((r) => r['status'] == 'Pending').toList();
        break;
      case 'RESOLVED':
        filtered = _allReports.where((r) => r['status'] == 'Resolved').toList();
        break;
      case 'REJECTED':
        filtered = _allReports.where((r) => r['status'] == 'Rejected').toList();
        break;
    }
    return filtered;
  }

  Future<void> _updateStatus(String id, String status) async {
    try {
      await Supabase.instance.client.from('harassment_reports').update({'status': status}).eq('id', id);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Report marked as $status"),
            backgroundColor: status == 'Resolved' ? Colors.green : Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint("Update error: $e");
    }
  }

  // --- UI COMPONENTS (GLASSMORPHISM) ---

  Widget _glassContainer({required Widget child, double opacity = 0.1, double blur = 10}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(opacity),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.15)),
          ),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'SECURITY COMMAND CENTER',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 16),
        ),
        centerTitle: true,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF27576C), Color(0xFF025875), Color(0xFF136E95)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildModernHeaderStats(),
              const SizedBox(height: 10),
              _buildEnhancedTabBar(),
              const SizedBox(height: 15),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: ['NEW', 'PENDING', 'RESOLVED', 'REJECTED'].map((t) => _buildStructuredList(t)).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModernHeaderStats() {
    int n = _allReports.where((r) => r['is_read'] == false).length;
    int p = _allReports.where((r) => r['status'] == 'Pending').length;
    int r = _allReports.where((r) => r['status'] == 'Resolved').length;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.3),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildStatBadge("NEW", n.toString(), Colors.blueAccent),
          Container(width: 1, height: 30, color: Colors.white10),
          _buildStatBadge("PENDING", p.toString(), Colors.orangeAccent),
          Container(width: 1, height: 30, color: Colors.white10),
          _buildStatBadge("RESOLVED", r.toString(), Colors.greenAccent),
        ],
      ),
    );
  }

  Widget _buildStatBadge(String label, String count, Color color) {
    return Column(
      children: [
        Text(count, style: TextStyle(color: color, fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildEnhancedTabBar() {
    return Container(
      height: 45,
      margin: const EdgeInsets.symmetric(horizontal: 20),
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        dividerColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        labelPadding: const EdgeInsets.symmetric(horizontal: 5),
        tabs: [
          _buildTabNode(0, "🆕 NEW", Colors.blueAccent),
          _buildTabNode(1, "⏳ PENDING", Colors.orangeAccent),
          _buildTabNode(2, "✅ RESOLVED", Colors.greenAccent),
          _buildTabNode(3, "❌ REJECTED", Colors.redAccent),
        ],
      ),
    );
  }

  Widget _buildTabNode(int index, String title, Color color) {
    final bool isSelected = _tabController.index == index;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: isSelected ? color.withOpacity(0.25) : Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(20),
        border: isSelected ? Border.all(color: color.withOpacity(0.5)) : null,
      ),
      child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildStructuredList(String tabType) {
    final reports = _getFilteredList(tabType);
    if (_isLoading) return const Center(child: CircularProgressIndicator(color: Colors.cyanAccent));
    if (reports.isEmpty) {
      return Center(child: Text("NO $tabType REPORTS FOUND", style: const TextStyle(color: Colors.white24, fontWeight: FontWeight.bold)));
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      itemCount: reports.length,
      itemBuilder: (context, index) {
        final report = reports[index];
        final bool isHigh = report['urgency_level'] == 'High';

        return FadeInUp(
          duration: Duration(milliseconds: 200 + (index * 50)),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              onTap: () => _showDetailsSheet(report, tabType == 'NEW'),
              borderRadius: BorderRadius.circular(20),
              child: _glassContainer(
                opacity: 0.15,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      _glassContainer(
                        opacity: 0.1,
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          child: Icon(
                            isHigh ? Icons.gpp_maybe : Icons.security,
                            color: isHigh ? Colors.redAccent : Colors.cyanAccent,
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(report['title'] ?? 'Incident Report', 
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                            const SizedBox(height: 5),
                            Text(report['description'] ?? '', 
                                maxLines: 1, overflow: TextOverflow.ellipsis, 
                                style: const TextStyle(color: Colors.white60, fontSize: 12)),
                            const SizedBox(height: 8),
                            Text(
                              DateFormat('dd MMM • hh:mm a').format(DateTime.parse(report['created_at'])),
                              style: const TextStyle(color: Colors.cyanAccent, fontSize: 10, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward_ios, color: Colors.white24, size: 14),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // --- DETAILED SHEET ---

  void _showDetailsSheet(Map<String, dynamic> report, bool isNew) async {
    if (isNew) {
      await Supabase.instance.client.from('harassment_reports').update({'is_read': true}).eq('id', report['id']);
    }

    final List<dynamic> media = report['media_urls'] ?? [];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        maxChildSize: 0.95,
        builder: (_, sc) => Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF27576C), Color(0xFF025875)],
            ),
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          ),
          child: ListView(
            controller: sc,
            padding: const EdgeInsets.all(25),
            children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(10)))),
              const SizedBox(height: 25),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("INCIDENT DOSSIER", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 18)),
                  _glassContainer(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: Text(
                        report['urgency_level']?.toUpperCase() ?? 'NORMAL',
                        style: const TextStyle(color: Colors.redAccent, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),
              
              const Text("📋 IDENTIFICATION", style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              _glassContainer(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      _infoRow(Icons.fingerprint, "LOG ID", report['id'].toString().split('-')[0].toUpperCase()),
                      const Divider(color: Colors.white10, height: 30),
                      _infoRow(Icons.phone, "CONTACT", report['victim_contact'] ?? "N/A"),
                      const Divider(color: Colors.white10, height: 30),
                      _infoRow(Icons.location_on, "LOCATION", report['manual_address'] ?? "GPS Location Attached"),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 25),
              const Text("📄 NARRATIVE", style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              _glassContainer(
                opacity: 0.2,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    report['description'] ?? 'No narrative provided.',
                    style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.6),
                  ),
                ),
              ),

              if (media.isNotEmpty) ...[
                const SizedBox(height: 25),
                const Text("📸 EVIDENCE LOG", style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                _buildEvidenceList(media),
              ],

              const SizedBox(height: 40),
              if (report['status'] == 'Pending')
                Row(
                  children: [
                    Expanded(child: _actionBtn("REJECT REPORT", Colors.redAccent, () => _updateStatus(report['id'], 'Rejected'))),
                    const SizedBox(width: 15),
                    Expanded(child: _actionBtn("RESOLVE CASE", Colors.greenAccent, () => _updateStatus(report['id'], 'Resolved'))),
                  ],
                ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEvidenceList(List<dynamic> media) {
    return SizedBox(
      height: 160,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: media.length,
        itemBuilder: (context, i) {
          final url = media[i].toString();
          final isVid = url.contains('.mp4') || url.contains('vid_');
          return GestureDetector(
            onTap: () => _viewFullScreenMedia(url, isVid),
            child: Container(
              width: 140,
              margin: const EdgeInsets.only(right: 15),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    isVid 
                      ? Container(color: Colors.black45, child: const Icon(Icons.play_circle_fill, color: Colors.white70, size: 45))
                      : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white24)),
                    Positioned(top: 8, right: 8, child: Icon(isVid ? Icons.videocam : Icons.image, size: 14, color: Colors.white60)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _viewFullScreenMedia(String url, bool isVideo) {
    showDialog(
      context: context,
      builder: (context) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(child: isVideo ? const Icon(Icons.play_circle_fill, size: 80, color: Colors.white) : Image.network(url)),
            Positioned(top: 40, left: 20, child: IconButton(icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.pop(context))),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: Colors.cyanAccent, size: 18),
        const SizedBox(width: 15),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.bold)),
              Text(value, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _actionBtn(String title, Color color, VoidCallback onTap) {
    return ElevatedButton(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(
        backgroundColor: color.withOpacity(0.1),
        foregroundColor: color,
        elevation: 0,
        side: BorderSide(color: color.withOpacity(0.4)),
        padding: const EdgeInsets.symmetric(vertical: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      child: Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: 1)),
    );
  }
}
