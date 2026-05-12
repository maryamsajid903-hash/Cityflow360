import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:geolocator/geolocator.dart';
import 'package:animate_do/animate_do.dart';

class ComplaintDetailPage extends StatefulWidget {
  final Map<String, dynamic> complaint;
  const ComplaintDetailPage({super.key, required this.complaint});

  @override
  State<ComplaintDetailPage> createState() => _ComplaintDetailPageState();
}

class _ComplaintDetailPageState extends State<ComplaintDetailPage> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final _deadlineController = TextEditingController();

  // === Teal Theme (Rescue & Safety Page jaisa) ===
  static const Color primary = Color.fromARGB(255, 65, 100, 116);
  static const Color accent = Color(0xFF00D4FF);
  static const Color bgStart = Color.fromARGB(255, 54, 129, 160);
  static const Color bgMid = Color.fromARGB(255, 120, 138, 144);
  static const Color bgEnd = Color.fromARGB(255, 50, 159, 206);

  List<Map<String, dynamic>> _vendors = [];
  String? _selectedVendorId;
  String _selectedPriority = 'Normal';
  String _selectedStatus = 'Pending';
  bool _isUpdating = false;
  bool _isLoadingVendors = true;
  Map<String, dynamic>? _assignedVendorInfo;
  List<Map<String, dynamic>> _similarComplaints = [];

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.complaint['status'] ?? 'Pending';
    _selectedPriority = widget.complaint['urgency_level'] ?? 'Normal';
    _selectedVendorId = widget.complaint['assigned_vendor_id']?.toString();
    _deadlineController.text = (widget.complaint['deadline_days'] ?? 0).toString();

    _fetchFilteredVendors();
    if (_selectedVendorId != null) _fetchAssignedVendorInfo();
    _fetchSimilarComplaints();
  }

  // ================== Data Fetching Methods ==================
  Future<void> _fetchFilteredVendors() async {
    setState(() => _isLoadingVendors = true);
    try {
      final category = widget.complaint['category'] ?? '';
      final data = await _supabase
          .from('vendor_for_category')
          .select('user_id, specialization, experience_years')
          .eq('complaint_category', category)
          .eq('is_online', true);

      setState(() {
        _vendors = List<Map<String, dynamic>>.from(data);
        _isLoadingVendors = false;
      });
    } catch (e) {
      setState(() => _isLoadingVendors = false);
      debugPrint('Vendor fetch error: $e');
    }
  }

  Future<void> _fetchAssignedVendorInfo() async {
    try {
      final data = await _supabase
          .from('vendor_profiles')
          .select('user_id, specialization, experience_years, is_online')
          .eq('user_id', _selectedVendorId!)
          .maybeSingle();
      if (mounted) setState(() => _assignedVendorInfo = data);
    } catch (_) {}
  }

  Future<void> _fetchSimilarComplaints() async {
    try {
      final category = widget.complaint['category'];
      final lat = widget.complaint['location_lat']?.toDouble();
      final lng = widget.complaint['location_lng']?.toDouble();
      if (category == null) return;

      final data = await _supabase
          .from('complaints')
          .select('*')
          .eq('category', category)
          .neq('id', widget.complaint['id'])
          .limit(6);

      List<Map<String, dynamic>> similar = [];
      for (var c in data) {
        bool isSimilar = false;
        final oLat = c['location_lat']?.toDouble();
        final oLng = c['location_lng']?.toDouble();
        if (lat != null && lng != null && oLat != null && oLng != null) {
          double distance = Geolocator.distanceBetween(lat, lng, oLat, oLng);
          if (distance < 200) isSimilar = true;
        }
        if (isSimilar) similar.add(c);
      }
      if (mounted) setState(() => _similarComplaints = similar);
    } catch (e) {
      debugPrint("Similar complaints error: $e");
    }
  }

  bool get _dbIsAssigned => widget.complaint['status'] == 'Assigned';
  bool get _isLocked => widget.complaint['status'] == 'Resolved' || widget.complaint['status'] == 'Rejected';
  bool get _showAdminActions => !_isLocked;

  Future<void> _updateComplaint() async {
    setState(() => _isUpdating = true);
    final String? vendorUserId = _selectedVendorId;
    String finalStatus = _selectedStatus;
    if (vendorUserId != null && _selectedStatus == 'Pending') {
      finalStatus = 'Assigned';
    }

    try {
      await _supabase.from('complaints').update({
        'status': finalStatus,
        'assigned_vendor_id': vendorUserId,
        'urgency_level': _selectedPriority,
        'deadline_days': int.tryParse(_deadlineController.text.trim()) ?? 0,
        'updated_at': DateTime.now().toIso8601String(),
        'is_read': true,
      }).eq('id', widget.complaint['id']);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: const Text("✅ Work Order Updated!"), backgroundColor: accent),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      debugPrint("Update Error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("❌ Error: $e"), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  // ================== Full Screen Image Viewer ==================
  void _showFullImage(String imageUrl) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            InteractiveViewer(
              child: CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.contain,
                width: double.infinity,
                height: double.infinity,
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 30),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================== UI Widgets ==================
  Widget _sectionTitle(String text) => Text(
        text,
        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold, letterSpacing: 0.5),
      );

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

  @override
  Widget build(BuildContext context) {
    final comp = widget.complaint;
    final List mediaUrls = comp['media_urls'] ?? [];

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text("MANAGE COMPLAINT",
            style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2,color: Colors.white)),
        centerTitle: true,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [bgStart, bgMid, bgEnd],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FadeInDown(child: _sectionTitle("📸 MEDIA EVIDENCE")),
                const SizedBox(height: 12),
                _buildMediaList(mediaUrls),

                const SizedBox(height: 24),
                FadeInDown(delay: const Duration(milliseconds: 100), child: _sectionTitle("📋 COMPLAINT DETAILS")),
                const SizedBox(height: 12),
                _infoCard(comp),

                const SizedBox(height: 24),
                _sectionTitle("📍 LOCATION ON MAP"),
                const SizedBox(height: 12),
                _buildLocationMap(comp),

                const SizedBox(height: 24),

                if (_similarComplaints.isNotEmpty) ...[
                  _sectionTitle("🔴 SIMILAR COMPLAINTS"),
                  const SizedBox(height: 12),
                  ..._similarComplaints.map((c) => _similarComplaintCard(c)),
                  const SizedBox(height: 24),
                ],

                if (_dbIsAssigned || _isLocked) ...[
                  _sectionTitle("👷 ASSIGNMENT INFO"),
                  const SizedBox(height: 12),
                  _assignmentInfoCard(comp),
                  const SizedBox(height: 24),
                ],

                if (_isLocked) ...[
                  _vendorWorkProofSection(comp),
                  const SizedBox(height: 24),
                ],

                if (_showAdminActions) ...[
                  _sectionTitle("⚙️ ADMIN ACTIONS"),
                  const SizedBox(height: 12),
                  _adminActionsSection(),

                  const SizedBox(height: 40),
                  _isUpdating
                      ? const Center(child: CircularProgressIndicator(color: accent))
                      : FadeInUp(
                          child: SizedBox(
                            width: double.infinity,
                            height: 56,
                            child: ElevatedButton(
                              onPressed: _updateComplaint,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primary,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                              child: const Text("UPDATE WORK ORDER",
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                            ),
                          ),
                        ),
                ],
                const SizedBox(height: 50),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ================== All Sections ==================
  Widget _buildMediaList(List urls) {
    if (urls.isEmpty) {
      return _glassContainer(
        child: const SizedBox(height: 100, child: Center(child: Text("No Evidence Provided", style: TextStyle(color: Colors.white54)))),
      );
    }
    return SizedBox(
      height: 140,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: urls.length,
        itemBuilder: (_, i) {
          final url = urls[i].toString();
          return GestureDetector(
            onTap: () => _showFullImage(url),
            child: Container(
              width: 140,
              margin: const EdgeInsets.only(right: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: url.contains('vid_')
                    ? const Center(child: Icon(Icons.play_circle, color: Colors.white, size: 50))
                    : CachedNetworkImage(
                        imageUrl: url,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white38),
                      ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _infoCard(Map<String, dynamic> comp) => _glassContainer(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _infoRow(Icons.title, "Title", comp['title'] ?? 'No Title'),
              const Divider(color: Colors.white24, height: 20),
              _infoRow(Icons.category, "Category", comp['category'] ?? 'General'),
              const Divider(color: Colors.white24, height: 20),
              _infoRow(Icons.person, "Applicant", comp['applicant_name'] ?? 'N/A'),
              const Divider(color: Colors.white24, height: 20),
              _infoRow(Icons.phone, "Contact", comp['resident_contact'] ?? 'N/A'),
              const Divider(color: Colors.white24, height: 20),
              _infoRow(Icons.location_on, "Address", comp['manual_address'] ?? 'No Address'),
              const Divider(color: Colors.white24, height: 20),
              const Text("Description:", style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.black.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
                child: Text(comp['description'] ?? 'No description.', style: const TextStyle(color: Colors.white70, height: 1.5)),
              ),
            ],
          ),
        ),
      );

  Widget _infoRow(IconData icon, String label, String value) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                const SizedBox(height: 4),
                Text(value, style: const TextStyle(color: Colors.white, fontSize: 14)),
              ],
            ),
          ),
        ],
      );

  Widget _buildLocationMap(Map<String, dynamic> comp) {
    final lat = comp['location_lat']?.toDouble();
    final lng = comp['location_lng']?.toDouble();
    if (lat == null || lng == null) {
      return _glassContainer(
        child: const SizedBox(height: 180, child: Center(child: Text("No location provided", style: TextStyle(color: Colors.white70)))),
      );
    }
    return _glassContainer(
      child: SizedBox(
        height: 220,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: FlutterMap(
            options: MapOptions(initialCenter: LatLng(lat, lng), initialZoom: 17),
            children: [
              TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png'),
              MarkerLayer(markers: [Marker(point: LatLng(lat, lng), child: const Icon(Icons.location_pin, color: Colors.red, size: 50))]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _similarComplaintCard(Map<String, dynamic> comp) => _glassContainer(
        child: ListTile(
          contentPadding: const EdgeInsets.all(16),
          title: Text(comp['title'] ?? 'Untitled', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          subtitle: Text("${comp['category']} • ${comp['manual_address'] ?? 'No address'}", style: const TextStyle(color: Colors.white60)),
          trailing: const Icon(Icons.arrow_forward_ios, color: Colors.white54),
          onTap: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ComplaintDetailPage(complaint: comp))),
        ),
      );

  Widget _assignmentInfoCard(Map<String, dynamic> comp) => _glassContainer(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _infoRow(Icons.person_pin, "Assigned Vendor", _assignedVendorInfo != null ? "${_assignedVendorInfo!['specialization']} — ${_assignedVendorInfo!['experience_years']} yrs" : "Not assigned yet"),
              const Divider(color: Colors.white24, height: 20),
              _infoRow(Icons.calendar_today, "Assigned On", comp['updated_at'] != null ? _formatDate(comp['updated_at']) : 'N/A'),
              const Divider(color: Colors.white24, height: 20),
              _infoRow(Icons.timer_outlined, "Deadline", "${comp['deadline_days'] ?? 0} days"),
              const Divider(color: Colors.white24, height: 20),
              _infoRow(Icons.event_available, "Due Date", _calculateDueDate(comp)),
              const Divider(color: Colors.white24, height: 20),
              _infoRow(Icons.bolt, "Priority", comp['urgency_level'] ?? 'Normal'),
            ],
          ),
        ),
      );

  String _calculateDueDate(Map<String, dynamic> comp) {
    final assigned = comp['updated_at'] != null ? DateTime.tryParse(comp['updated_at'].toString()) : null;
    final days = comp['deadline_days'] ?? 0;
    if (assigned == null) return 'N/A';
    final due = assigned.add(Duration(days: days));
    return _formatDate(due.toIso8601String());
  }

  Widget _vendorWorkProofSection(Map<String, dynamic> comp) {
    final workProofUrls = (comp['work_proof_urls'] as List? ?? []);
    final vendorNote = comp['vendor_note'] ?? '';
    if (workProofUrls.isEmpty && vendorNote.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle("🔧 VENDOR COMPLETION PROOF"),
        const SizedBox(height: 12),
        _glassContainer(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (vendorNote.isNotEmpty) ...[
                  const Text("Vendor Note:", style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.black.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
                    child: Text(vendorNote, style: const TextStyle(color: Colors.white70)),
                  ),
                  const SizedBox(height: 16),
                ],
                if (workProofUrls.isNotEmpty) ...[
                  const Text("Proof Photos:", style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1),
                    itemCount: workProofUrls.length,
                    itemBuilder: (_, i) => GestureDetector(
                      onTap: () => _showFullImage(workProofUrls[i].toString()),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: CachedNetworkImage(
                          imageUrl: workProofUrls[i].toString(),
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white38),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _adminActionsSection() => _glassContainer(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label("Current Status"),
              _dropdown(['Pending', 'Assigned', 'Resolved', 'Rejected'], _selectedStatus, (v) => setState(() => _selectedStatus = v!)),
              const SizedBox(height: 16),
              _label("Assign Vendor"),
              _vendorDropdown(),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _label("Priority"),
                      _dropdown(['Normal', 'High', 'Urgent'], _selectedPriority, (v) => setState(() => _selectedPriority = v!)),
                    ]),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _label("Deadline (Days)"),
                      TextField(
                        controller: _deadlineController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.black.withOpacity(0.2),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                        ),
                      ),
                    ]),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(t, style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
      );

  Widget _dropdown(List<String> items, String val, Function(String?) onChange) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: Colors.black.withOpacity(0.2), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white24)),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: val,
            isExpanded: true,
            dropdownColor: primary,
            style: const TextStyle(color: Colors.white),
            items: items.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
            onChanged: onChange,
          ),
        ),
      );

  Widget _vendorDropdown() {
    if (_isLoadingVendors) return const Center(child: CircularProgressIndicator(color: accent));
    if (_vendors.isEmpty) return const Text("No active vendors found", style: TextStyle(color: Colors.orangeAccent));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.2), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white24)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedVendorId,
          hint: const Text("Choose Active Vendor", style: TextStyle(color: Colors.white54)),
          isExpanded: true,
          dropdownColor: primary,
          style: const TextStyle(color: Colors.white),
          items: [
            const DropdownMenuItem<String>(value: null, child: Text("— None —")),
            ..._vendors.map((v) => DropdownMenuItem<String>(
                  value: v['user_id'].toString(),
                  child: Text("${v['specialization']} — ${v['experience_years']} yrs"),
                )),
          ],
          onChanged: (v) => setState(() => _selectedVendorId = v),
        ),
      ),
    );
  }

  String _formatDate(String dateStr) {
    try {
      final d = DateTime.parse(dateStr).toLocal();
      return "${d.day}/${d.month}/${d.year}";
    } catch (_) {
      return dateStr;
    }
  }
}