import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:animate_do/animate_do.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:ui';

class PendingProvidersListPage extends StatefulWidget {
  final String initialTab;
  const PendingProvidersListPage({super.key, this.initialTab = 'PENDING'});

  @override
  State<PendingProvidersListPage> createState() => _PendingProvidersListPageState();
}

class _PendingProvidersListPageState extends State<PendingProvidersListPage> with TickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> _allProviders = [];
  bool _isLoading = true;
  String? _errorMessage;
  StreamSubscription? _providerSubscription;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() => setState(() {}));
    _handleInitialTab();
    _setupRealtimeProviders();
  }

  void _handleInitialTab() {
    int index = 0;
    switch (widget.initialTab.toUpperCase()) {
      case 'PENDING': index = 0; break;
      case 'APPROVED': index = 1; break;
      case 'REJECTED': index = 2; break;
      case 'ALL': index = 3; break;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tabController.animateTo(index);
    });
  }

  void _setupRealtimeProviders() {
    _providerSubscription = Supabase.instance.client
        .from('service_providers')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .listen((data) {
      if (mounted) {
        setState(() {
          _allProviders = data;
          _isLoading = false;
        });
      }
    }, onError: (error) {
      if (mounted) setState(() => _errorMessage = "Error: $error");
    });
  }

  List<Map<String, dynamic>> _getFiltered(String status) {
    List<Map<String, dynamic>> list = status == 'ALL'
        ? List.from(_allProviders)
        : _allProviders.where((p) =>
            (p['status'] ?? 'Pending').toString().toLowerCase() == status.toLowerCase()
          ).toList();

    list.sort((a, b) {
      final da = DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime(1900);
      final db = DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime(1900);
      return db.compareTo(da);
    });
    return list;
  }

  @override
  void dispose() {
    _providerSubscription?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('SERVICE PROVIDER APPROVALS',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 18)),
        centerTitle: true,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.fromARGB(255, 39, 87, 108), Color.fromARGB(255, 2, 88, 117), Color.fromARGB(255, 19, 110, 149)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildModernHeaderStats(),
              const SizedBox(height: 15),
              _buildEnhancedTabBar(),
              const SizedBox(height: 10),
              Expanded(
                child: _errorMessage != null
                    ? Center(child: Text(_errorMessage!, style: const TextStyle(color: Colors.redAccent, fontSize: 16)))
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _ProviderListView(status: 'Pending'),
                          _ProviderListView(status: 'Approved'),
                          _ProviderListView(status: 'Rejected'),
                          _ProviderListView(status: 'ALL'),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModernHeaderStats() {
    int pending = _allProviders.where((p) => (p['status'] ?? 'Pending') == 'Pending').length;
    int approved = _allProviders.where((p) => p['status'] == 'Approved').length;
    int rejected = _allProviders.where((p) => p['status'] == 'Rejected').length;
    int total = _allProviders.length;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.1), width: 2),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _badge("PENDING", pending.toString(), Colors.orange),
          _badge("APPROVED", approved.toString(), Colors.green),
          _badge("REJECTED", rejected.toString(), Colors.redAccent),
          _badge("TOTAL", total.toString(), Colors.cyanAccent),
        ],
      ),
    );
  }

  Widget _badge(String label, String count, Color color) {
    return Column(
      children: [
        Text(count, style: TextStyle(color: color, fontSize: 22, fontWeight: FontWeight.w900)),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold, letterSpacing: 1)),
      ],
    );
  }

  Widget _buildEnhancedTabBar() {
    return Container(
      height: 40,
      margin: const EdgeInsets.symmetric(horizontal: 20),
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        dividerColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        labelPadding: const EdgeInsets.symmetric(horizontal: 5),
        tabs: [
          _individualTabNode(0, "⏳ PENDING", Colors.orangeAccent),
          _individualTabNode(1, "✅ APPROVED", Colors.greenAccent),
          _individualTabNode(2, "❌ REJECTED", Colors.redAccent),
          _individualTabNode(3, "📋 ALL", Colors.cyanAccent),
        ],
      ),
    );
  }

  Widget _individualTabNode(int index, String title, Color color) {
    final isSelected = _tabController.index == index;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: isSelected ? color.withOpacity(0.2) : Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(20),
        border: isSelected ? Border.all(color: color, width: 1.5) : null,
      ),
      child: Text(title,
          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1)),
    );
  }
}

// ====================== LIST VIEW ======================
class _ProviderListView extends StatelessWidget {
  final String status;
  const _ProviderListView({required this.status, super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.findAncestorStateOfType<_PendingProvidersListPageState>()!;
    final providers = state._getFiltered(status);

    if (state._isLoading) return const Center(child: CircularProgressIndicator(color: Colors.white));

    if (providers.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.inbox_outlined, color: Colors.white24, size: 70),
            const SizedBox(height: 16),
            Text("NO $status PROVIDERS", style: const TextStyle(color: Colors.white38, fontSize: 18)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      itemCount: providers.length,
      itemBuilder: (context, index) {
        final p = providers[index];
        final createdAt = DateTime.tryParse(p['created_at']?.toString() ?? '') ?? DateTime.now();
        final providerStatus = p['status'] ?? 'Pending';

        return FadeInUp(
          duration: Duration(milliseconds: 300 + (index * 80)),
          child: GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProviderDetailReviewPage(data: p))),
            child: Container(
              margin: const EdgeInsets.only(bottom: 15),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.25),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white10),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                title: Text(p['service_title'] ?? 'Unknown Service',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p['specialization'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60)),
                    const SizedBox(height: 6),
                    Text(DateFormat('dd MMM yyyy • hh:mm a').format(createdAt), style: const TextStyle(color: Colors.cyanAccent, fontSize: 12)),
                  ],
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(color: _getStatusColor(providerStatus).withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
                      child: Text(providerStatus.toUpperCase(), style: TextStyle(color: _getStatusColor(providerStatus), fontSize: 10, fontWeight: FontWeight.bold)),
                    ),
                    const Icon(Icons.arrow_forward_ios, color: Colors.white54, size: 16),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Approved': return Colors.green;
      case 'Rejected': return Colors.red;
      default: return Colors.orange;
    }
  }
}

// ====================== PROVIDER DETAIL PAGE ======================
class ProviderDetailReviewPage extends StatefulWidget {
  final Map<String, dynamic> data;
  const ProviderDetailReviewPage({super.key, required this.data});

  @override
  State<ProviderDetailReviewPage> createState() => _ProviderDetailReviewPageState();
}

class _ProviderDetailReviewPageState extends State<ProviderDetailReviewPage> {
  bool isWorking = false;
  late String currentStatus;

  @override
  void initState() {
    super.initState();
    // Status setup
    bool isApproved = widget.data['is_approved'] == true;
    currentStatus = isApproved 
        ? 'Approved' 
        : (widget.data['status'] == 'Rejected' ? 'Rejected' : 'Pending');
  }

  // ==================== NOTIFICATION ====================
  Future<void> _sendNotification(String userId, String title, String message) async {
    try {
      await Supabase.instance.client.from('provider_alerts').insert({
        'user_id': userId,
        'title': title,
        'message': message,
        'is_read': false,
      });
      debugPrint("✅ Notification Sent");
    } catch (e) {
      debugPrint("❌ Notification Error: $e");
    }
  }

  // ==================== APPROVE ====================
  Future<void> _approve() async {
    setState(() => isWorking = true);
    try {
      await Supabase.instance.client
          .from('service_providers')
          .update({'is_approved': true, 'status': 'Approved'})
          .eq('id', widget.data['id']);

      final userId = widget.data['user_id'];
      if (userId != null) {
        await _sendNotification(
          userId,
          '✅ Account Approved!',
          'Your Request has been Approved. Now you are able to Publish your service Ads.'
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Provider Approved!"), backgroundColor: Colors.green)
        );
        Navigator.pop(context);
      }
    } catch (e) {
      debugPrint("Approve Error: $e");
    } finally {
      if (mounted) setState(() => isWorking = false);
    }
  }

  // ==================== REJECT ====================
  Future<void> _reject() async {
    String? reason;
    final TextEditingController reasonController = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E3A4F),
        title: const Text("Rejection Reason", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: reasonController,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: "Enter reason (optional)",
            hintStyle: TextStyle(color: Colors.white60)
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          TextButton(
            onPressed: () {
              reason = reasonController.text.trim();
              Navigator.pop(ctx);
            },
            child: const Text("Reject", style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );

    if (reason == null && mounted) return;

    setState(() => isWorking = true);
    try {
      await Supabase.instance.client.from('service_providers').update({
        'is_approved': false,
        'status': 'Rejected',
        'rejection_reason': reason ?? '',
      }).eq('id', widget.data['id']);

      final userId = widget.data['user_id'];
      if (userId != null) {
        await _sendNotification(userId, '❌ Application Rejected', 'Reason: ${reason ?? "No reason provided"}');
      }

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      debugPrint("Reject Error: $e");
    } finally {
      if (mounted) setState(() => isWorking = false);
    }
  }

  // ==================== UI HELPERS ====================
  Widget _glassContainer({required Widget child}) => ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withOpacity(0.15)),
            ),
            child: child,
          ),
        ),
      );

  Widget _sectionTitle(String text) => Text(
        text,
        style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 0.5),
      );

  @override
  Widget build(BuildContext context) {
    final data = widget.data;

    // Media list with Titles
    final List<Map<String, String>> mediaList = [
      if ((data['passport_url'] ?? '').isNotEmpty) {'title': 'Passport Photo', 'url': data['passport_url']},
      if ((data['cnic_front_url'] ?? '').isNotEmpty) {'title': 'CNIC Front', 'url': data['cnic_front_url']},
      if ((data['cnic_back_url'] ?? '').isNotEmpty) {'title': 'CNIC Back', 'url': data['cnic_back_url']},
      if ((data['sanad_url'] ?? '').isNotEmpty) {'title': 'Sanad / Ijazah', 'url': data['sanad_url']},
      if ((data['degree_url'] ?? '').isNotEmpty) {'title': 'Academic Degree', 'url': data['degree_url']},
      if ((data['police_clearance_url'] ?? '').isNotEmpty) {'title': 'Police Clearance', 'url': data['police_clearance_url']},
      if ((data['gym_cert_url'] ?? '').isNotEmpty) {'title': 'Gym Certification', 'url': data['gym_cert_url']},
      if ((data['medical_license_url'] ?? '').isNotEmpty) {'title': 'Medical License', 'url': data['medical_license_url']},
    ];

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text("PROVIDER REVIEW", 
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Chip(
              backgroundColor: _statusColor(currentStatus).withOpacity(0.2),
              label: Text(currentStatus.toUpperCase(), 
                  style: TextStyle(color: _statusColor(currentStatus), fontWeight: FontWeight.bold, fontSize: 10)),
            ),
          ),
        ],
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
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle("📸 VERIFICATION DOCUMENTS"),
                const SizedBox(height: 12),
                _buildMediaList(mediaList),
                
                const SizedBox(height: 24),
                _sectionTitle("📋 SERVICE DETAILS"),
                const SizedBox(height: 12),
                _glassContainer(child: _buildInfoCard()),
                
                const SizedBox(height: 24),
                _sectionTitle("🛠 SPECIALIZATIONS"),
                const SizedBox(height: 12),
                _glassContainer(child: _buildSpecializationsCard()),
                
                const SizedBox(height: 30),
                if (currentStatus == 'Pending') ...[
                  if (isWorking)
                    const Center(child: CircularProgressIndicator(color: Colors.white))
                  else
                    Row(
                      children: [
                        Expanded(child: _actionButton("APPROVE", Colors.green.shade700, Icons.check_circle_outline, _approve)),
                        const SizedBox(width: 12),
                        Expanded(child: _actionButton("REJECT", Colors.red.shade700, Icons.cancel_outlined, _reject)),
                      ],
                    ),
                ],
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMediaList(List<Map<String, String>> media) {
    if (media.isEmpty) {
      return _glassContainer(
        child: const SizedBox(height: 100, child: Center(child: Text("No Documents Provided", style: TextStyle(color: Colors.white54)))),
      );
    }
    return SizedBox(
      height: 180,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: media.length,
        itemBuilder: (_, i) {
          final url = media[i]['url']!;
          final title = media[i]['title']!;
          final isPdf = url.toLowerCase().endsWith('.pdf');
          
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 6, left: 4),
                child: Text(title.toUpperCase(), style: const TextStyle(color: Colors.cyanAccent, fontSize: 9, fontWeight: FontWeight.bold)),
              ),
              GestureDetector(
                onTap: () => isPdf ? _openPdf(url) : _showFullImage(context, url),
                child: Container(
                  width: 140,
                  height: 140,
                  margin: const EdgeInsets.only(right: 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: isPdf
                        ? Container(
                            color: Colors.blue.withOpacity(0.2),
                            child: const Center(child: Icon(Icons.picture_as_pdf, color: Colors.red, size: 50)),
                          )
                        : Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(color: Colors.white10, child: const Icon(Icons.broken_image, color: Colors.white38)),
                          ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildInfoCard() {
    final createdAt = DateTime.tryParse(widget.data['created_at']?.toString() ?? '') ?? DateTime.now();
    return Container(
      padding: const EdgeInsets.all(20),
      color: Colors.black.withOpacity(0.2),
      child: Column(
        children: [
          _infoRow(Icons.work_outline, "Service Title", widget.data['service_title']),
          const Divider(height: 20, color: Colors.white10),
          _infoRow(Icons.history, "Experience", "${widget.data['experience_years'] ?? 'N/A'} Years"),
          const Divider(height: 20, color: Colors.white10),
          _infoRow(Icons.calendar_today, "Applied On", DateFormat('dd MMM yyyy • hh:mm a').format(createdAt)),
        ],
      ),
    );
  }

  Widget _buildSpecializationsCard() {
    final specs = (widget.data['specialization'] ?? '').toString().split(',').where((s) => s.trim().isNotEmpty).toList();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      color: Colors.black.withOpacity(0.2),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: specs.isEmpty 
          ? [const Text("No specific skills listed", style: TextStyle(color: Colors.white54, fontSize: 13))]
          : specs.map((s) => Chip(
              backgroundColor: Colors.white.withOpacity(0.1), 
              side: BorderSide.none,
              label: Text(s.trim(), style: const TextStyle(color: Color.fromARGB(255, 0, 0, 0), fontSize: 11))
            )).toList(),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String? value) {
    return Row(
      children: [
        Icon(icon, color: Colors.cyanAccent, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Colors.white60, fontSize: 11)),
              Text(value ?? 'N/A', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _actionButton(String label, Color color, IconData icon, VoidCallback onTap) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5)),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Approved': return Colors.greenAccent;
      case 'Rejected': return Colors.redAccent;
      default: return Colors.orangeAccent;
    }
  }

  Future<void> _openPdf(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _showFullImage(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      barrierColor: Colors.black,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(child: Image.network(imageUrl, fit: BoxFit.contain)),
            Positioned(top: 40, right: 20, child: IconButton(icon: const Icon(Icons.close, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context))),
          ],
        ),
      ),
    );
  }
}