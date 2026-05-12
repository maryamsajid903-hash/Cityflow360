import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:animate_do/animate_do.dart';
import 'package:url_launcher/url_launcher.dart';

class VendorApprovalListPage extends StatefulWidget {
  final String initialTab;
  const VendorApprovalListPage({super.key, this.initialTab = 'PENDING'});

  @override
  State<VendorApprovalListPage> createState() => _VendorApprovalListPageState();
}

class _VendorApprovalListPageState extends State<VendorApprovalListPage> with TickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> _allVendors = [];
  bool _isLoading = true;
  String? _errorMessage;
  StreamSubscription? _vendorSubscription;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() => setState(() {}));
    _handleInitialTab();
    _setupRealtimeVendors();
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

  void _setupRealtimeVendors() {
    _vendorSubscription = Supabase.instance.client
        .from('vendor_profiles')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .listen((data) {
      if (mounted) {
        setState(() {
          _allVendors = data;
          _isLoading = false;
        });
      }
    }, onError: (error) {
      if (mounted) setState(() => _errorMessage = "Error: $error");
    });
  }

  List<Map<String, dynamic>> _getFiltered(String status) {
    List<Map<String, dynamic>> list = status == 'ALL'
        ? List.from(_allVendors)
        : _allVendors.where((v) {
            bool isApproved = v['is_approved'] == true;
            String vendorStatus = isApproved 
                ? 'Approved' 
                : (v['status'] == 'Rejected' ? 'Rejected' : 'Pending');
            return vendorStatus.toLowerCase() == status.toLowerCase();
          }).toList();

    list.sort((a, b) {
      final da = DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime(1900);
      final db = DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime(1900);
      return db.compareTo(da);
    });
    return list;
  }

  @override
  void dispose() {
    _vendorSubscription?.cancel();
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
        title: const Text('VENDOR APPROVALS',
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
                          _VendorListView(status: 'Pending'),
                          _VendorListView(status: 'Approved'),
                          _VendorListView(status: 'Rejected'),
                          _VendorListView(status: 'ALL'),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== HEADER STATS ====================
  Widget _buildModernHeaderStats() {
    int pending = _allVendors.where((v) => 
      (v['is_approved'] != true) && (v['status'] != 'Rejected')).length;
    int approved = _allVendors.where((v) => v['is_approved'] == true).length;
    int rejected = _allVendors.where((v) => v['status'] == 'Rejected').length;
    int total = _allVendors.length;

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

  // ==================== TAB BAR ====================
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
class _VendorListView extends StatelessWidget {
  final String status;
  const _VendorListView({required this.status, super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.findAncestorStateOfType<_VendorApprovalListPageState>()!;
    final vendors = state._getFiltered(status);

    if (state._isLoading) return const Center(child: CircularProgressIndicator(color: Colors.white));

    if (vendors.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.inbox_outlined, color: Colors.white24, size: 70),
            const SizedBox(height: 16),
            Text("NO $status VENDORS", style: const TextStyle(color: Colors.white38, fontSize: 18)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      itemCount: vendors.length,
      itemBuilder: (context, index) {
        final v = vendors[index];
        final createdAt = DateTime.tryParse(v['created_at']?.toString() ?? '') ?? DateTime.now();
        bool isApproved = v['is_approved'] == true;
        String vendorStatus = isApproved ? 'Approved' : (v['status'] == 'Rejected' ? 'Rejected' : 'Pending');

        return FadeInUp(
          duration: Duration(milliseconds: 300 + (index * 80)),
          child: GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => VendorDetailReviewPage(data: v)
            )),
            child: Container(
              margin: const EdgeInsets.only(bottom: 15),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.25),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white10),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                title: Text(v['specialization'] ?? 'Unknown Vendor',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Experience: ${v['experience_years'] ?? 'N/A'} Years", 
                        style: const TextStyle(color: Colors.white60)),
                    const SizedBox(height: 6),
                    Text(DateFormat('dd MMM yyyy • hh:mm a').format(createdAt), 
                        style: const TextStyle(color: Colors.cyanAccent, fontSize: 12)),
                  ],
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: _getStatusColor(vendorStatus).withOpacity(0.2), 
                        borderRadius: BorderRadius.circular(20)
                      ),
                      child: Text(vendorStatus.toUpperCase(), 
                          style: TextStyle(color: _getStatusColor(vendorStatus), fontSize: 10, fontWeight: FontWeight.bold)),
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
// ====================== VENDOR DETAIL PAGE ======================
class VendorDetailReviewPage extends StatefulWidget {
  final Map<String, dynamic> data;
  const VendorDetailReviewPage({super.key, required this.data});

  @override
  State<VendorDetailReviewPage> createState() => _VendorDetailReviewPageState();
}

class _VendorDetailReviewPageState extends State<VendorDetailReviewPage> {
  bool isWorking = false;
  late String currentStatus;

  @override
  void initState() {
    super.initState();
    bool isApproved = widget.data['is_approved'] == true;
    currentStatus = isApproved 
        ? 'Approved' 
        : (widget.data['status'] == 'Rejected' ? 'Rejected' : 'Pending');
  }

  // ==================== NOTIFICATION ====================
  Future<void> _sendNotification(String userId, String title, String message) async {
    try {
      await Supabase.instance.client
          .from('provider_alerts') // You can create 'vendor_alerts' later if needed
          .insert({
            'user_id': userId,
            'title': title,
            'message': message,
            'is_read': false,
          });
      debugPrint("✅ Vendor Notification Sent");
    } catch (e) {
      debugPrint("❌ Notification Error: $e");
    }
  }

  // ==================== APPROVE ====================
 // ==================== APPROVE FUNCTION ====================
 Future<void> _approve() async {
  setState(() => isWorking = true);
  try {
    // Updating vendor_profiles to set them as active
    await Supabase.instance.client
        .from('vendor_profiles')
        .update({
          'is_approved': true,
          'status': 'Approved',
          'activated_at': DateTime.now().toIso8601String(), 
        })
        .eq('id', widget.data['id']);

    final userId = widget.data['user_id'];
    if (userId != null) {
      await _sendNotification(
        userId,
        '🚀 Profile Activated!',
        'Your profile is approved. You can now start receiving and accepting tasks.'
      );
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Vendor Approved!"), backgroundColor: Colors.green)
      );
      Navigator.pop(context);
    }
  } catch (e) {
    debugPrint("Approve Error: $e");
    // If you still get the error here, it means the 'reload schema' command is needed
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
      await Supabase.instance.client.from('vendor_profiles').update({
        'is_approved': false,
        'status': 'Rejected',
        'rejection_reason': reason ?? '',
      }).eq('id', widget.data['id']);

      final userId = widget.data['user_id'];
      if (userId != null) {
        String fullMessage = 'Your vendor application was rejected.';
        if (reason != null && reason!.isNotEmpty) {
          fullMessage += ' Reason: $reason';
        }
        await _sendNotification(userId, '❌ Vendor Application Rejected', fullMessage);
      }

      if (mounted) {
        setState(() => currentStatus = 'Rejected');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Rejected & Notified"), backgroundColor: Colors.orange)
        );
        Navigator.pop(context);
      }
    } catch (e) {
      debugPrint("Reject Error: $e");
    } finally {
      if (mounted) setState(() => isWorking = false);
    }
  }

  Future<void> _openPdf(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _showFullImage(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(child: Image.network(imageUrl, fit: BoxFit.contain)),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 30),
                onPressed: () => Navigator.pop(context)
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Glass container for consistent UI ---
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
        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold, letterSpacing: 0.5),
      );

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final List<String> mediaUrls = [
      if ((data['cnic_front_url'] ?? '').isNotEmpty) data['cnic_front_url'],
      if ((data['cnic_back_url'] ?? '').isNotEmpty) data['cnic_back_url'],
      if ((data['profile_photo_url'] ?? '').isNotEmpty) data['profile_photo_url'],
    ];
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text("VENDOR DETAILS", 
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Chip(
              backgroundColor: _statusColor(currentStatus).withOpacity(0.2),
              label: Text(currentStatus.toUpperCase(), 
                  style: TextStyle(color: _statusColor(currentStatus), fontWeight: FontWeight.bold)),
            ),
          ),
        ],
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
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FadeInDown(child: _sectionTitle("📸 IDENTITY DOCUMENTS & PHOTO")),
                const SizedBox(height: 12),
                _buildMediaList(mediaUrls),
                const SizedBox(height: 24),
                FadeInDown(delay: const Duration(milliseconds: 100), child: _sectionTitle("📋 VENDOR DETAILS")),
                const SizedBox(height: 12),
                _glassContainer(child: _buildInfoCard()),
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

  Widget _buildMediaList(List<String> urls) {
    if (urls.isEmpty) {
      return _glassContainer(
        child: const SizedBox(height: 100, child: Center(child: Text("No Documents Provided", style: TextStyle(color: Colors.white54)))),
      );
    }
    return SizedBox(
      height: 140,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: urls.length,
        itemBuilder: (_, i) {
          final url = urls[i];
          final isPdf = url.toLowerCase().endsWith('.pdf');
          return GestureDetector(
            onTap: () => isPdf ? _openPdf(url) : _showFullImage(context, url),
            child: Container(
              width: 140,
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
                        errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white38),
                      ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInfoCard() {
    final createdAt = DateTime.tryParse(widget.data['created_at']?.toString() ?? '') ?? DateTime.now();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.3),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white10)
      ),
      child: Column(
        children: [
          _infoRow(Icons.work_outline, "Specialization", widget.data['specialization']),
          const Divider(height: 20, color: Colors.white10),
          _infoRow(Icons.history, "Experience", "${widget.data['experience_years'] ?? 'N/A'} Years"),
          const Divider(height: 20, color: Colors.white10),
          _infoRow(Icons.calendar_today, "Applied On", DateFormat('dd MMM yyyy • hh:mm a').format(createdAt)),
        ],
      ),
    );
  }

  Widget _buildDocumentsCard(String title, List<Widget> items) {
    final validItems = items.where((item) => item is! SizedBox).toList();
    if (validItems.isEmpty) return const SizedBox();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.3),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white10)
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w900)),
          const SizedBox(height: 16),
          ...validItems,
        ],
      ),
    );
  }

  Widget _docItem(String label, String? url, {bool isImage = false}) {
    if (url == null || url.isEmpty) return const SizedBox();

    final isPdf = url.toLowerCase().endsWith('.pdf');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13)),
        const SizedBox(height: 8),
        if (isPdf)
          GestureDetector(
            onTap: () => _openPdf(url),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.withOpacity(0.5))
              ),
              child: const Row(
                children: [
                  Icon(Icons.picture_as_pdf, color: Colors.red),
                  SizedBox(width: 12),
                  Text("Open PDF", style: TextStyle(color: Colors.white))
                ]
              ),
            ),
          )
        else
          GestureDetector(
            onTap: () => _showFullImage(context, url),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                url,
                height: 200,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: 200,
                  color: Colors.white10,
                  child: const Icon(Icons.broken_image, color: Colors.white38, size: 50),
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _infoRow(IconData icon, String label, String? value) {
    return Row(
      children: [
        Icon(icon, color: Colors.cyanAccent, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
              Text(value ?? 'N/A', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _actionButton(String label, Color color, IconData icon, VoidCallback onTap) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Approved': return Colors.green.shade400;
      case 'Rejected': return Colors.red.shade400;
      default: return Colors.orange.shade400;
    }
  }
}