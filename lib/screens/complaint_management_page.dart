import 'dart:ui';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:animate_do/animate_do.dart';
import 'package:geolocator/geolocator.dart';          // ← Duplicate check ke liye
import 'complaint_detail_page.dart';

class ComplaintManagementPage extends StatefulWidget {
  final String? filter;
  const ComplaintManagementPage({super.key, this.filter});

  @override
  State<ComplaintManagementPage> createState() => _ComplaintManagementPageState();
}

class _ComplaintManagementPageState extends State<ComplaintManagementPage> with TickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> _allComplaints = [];
  bool _isLoading = true;
  StreamSubscription? _complaintSubscription;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() => setState(() {}));
    _handleIncomingFilter();
    _setupRealtimeComplaints();
  }

  void _setupRealtimeComplaints() {
    _complaintSubscription = Supabase.instance.client
        .from('complaints')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .listen((List<Map<String, dynamic>> data) {
      if (mounted) {
        setState(() {
          _allComplaints = data;
          _isLoading = false;
        });
      }
    });
  }

  void _handleIncomingFilter() {
    if (widget.filter == null) return;
    int initialIndex = 0;
    switch (widget.filter) {
      case 'NEW': case 'New': initialIndex = 0; break;
      case 'ASSIGNED': case 'Assigned': initialIndex = 1; break;
      case 'PENDING': case 'Pending': initialIndex = 2; break;
      case 'RESOLVED': case 'Resolved': initialIndex = 3; break;
      case 'REJECTED': case 'Rejected': initialIndex = 4; break;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tabController.animateTo(initialIndex);
    });
  }

  @override
  void dispose() {
    _complaintSubscription?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  // ==================== DUPLICATE DETECTION ====================
  bool _isDuplicate(Map<String, dynamic> complaint, List<Map<String, dynamic>> allComplaints) {
    final String id = complaint['id'] ?? '';
    final String category = complaint['category']?.toString() ?? '';
    final String title = complaint['title']?.toString().toLowerCase().trim() ?? '';
    final double? lat = complaint['location_lat']?.toDouble();
    final double? lng = complaint['location_lng']?.toDouble();

    for (var other in allComplaints) {
      if (other['id'] == id) continue;

      final String otherCategory = other['category']?.toString() ?? '';
      final String otherTitle = other['title']?.toString().toLowerCase().trim() ?? '';
      final double? otherLat = other['location_lat']?.toDouble();
      final double? otherLng = other['location_lng']?.toDouble();

      // Category must be same
      if (category != otherCategory) continue;

      // Title similarity
      bool titleSimilar = title.isNotEmpty && otherTitle.isNotEmpty &&
          (title == otherTitle || title.contains(otherTitle.substring(0, otherTitle.length > 15 ? 15 : otherTitle.length)));

      // Location proximity (within ~150 meters)
      bool locationClose = false;
      if (lat != null && lng != null && otherLat != null && otherLng != null) {
        double distance = Geolocator.distanceBetween(lat, lng, otherLat, otherLng);
        locationClose = distance < 150;
      }

      // Time window (last 30 days)
      bool recent = false;
      if (complaint['created_at'] != null && other['created_at'] != null) {
        DateTime d1 = DateTime.parse(complaint['created_at']);
        DateTime d2 = DateTime.parse(other['created_at']);
        recent = d1.difference(d2).inDays.abs() <= 30;
      }

      if ((titleSimilar || locationClose) && recent) {
        return true;
      }
    }
    return false;
  }

  List<Map<String, dynamic>> _getFilteredList(String statusType) {
    List<Map<String, dynamic>> filteredList;
    
    if (statusType == 'New') {
      filteredList = _allComplaints.where((c) => c['is_read'] == false).toList();
    } else {
      filteredList = _allComplaints.where((c) => 
        c['status'].toString().toLowerCase() == statusType.toLowerCase() && 
        c['is_read'] == true
      ).toList();
    }

    // Manual Sorting (Newest first)
    filteredList.sort((a, b) {
      DateTime dateA = DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime(1900);
      DateTime dateB = DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime(1900);
      return dateB.compareTo(dateA);
    });
    
    return filteredList;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('COMPLAINTS CONTROL', 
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
              _buildEnhancedTabBarNode(),
              const SizedBox(height: 10),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildStructuredComplaintsList('New'),
                    _buildStructuredComplaintsList('Assigned'),
                    _buildStructuredComplaintsList('Pending'),
                    _buildStructuredComplaintsList('Resolved'),
                    _buildStructuredComplaintsList('Rejected'),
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
    int newC = _allComplaints.where((c) => c['is_read'] == false).length;
    int assignedC = _allComplaints.where((c) => c['status'] == 'Assigned' && c['is_read'] == true).length;
    int pendingC = _allComplaints.where((c) => c['status'] == 'Pending' && c['is_read'] == true).length;
    int resolvedC = _allComplaints.where((c) => c['status'] == 'Resolved').length;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.black, width: 2.2),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _badge("NEW", newC.toString(), Colors.blue), 
          _badge("ASSIGNED", assignedC.toString(), Colors.purpleAccent), 
          _badge("PENDING", pendingC.toString(), Colors.orange), 
          _badge("RESOLVED", resolvedC.toString(), Colors.green), 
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

  Widget _buildEnhancedTabBarNode() {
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
          _individualTabNode(0, "🆕 NEW", Colors.blueAccent),
          _individualTabNode(1, "📋 ASSIGNED", Colors.purpleAccent),
          _individualTabNode(2, "⏳ PENDING", Colors.orangeAccent),
          _individualTabNode(3, "✅ DONE", Colors.greenAccent),
          _individualTabNode(4, "❌ REJECTED", Colors.redAccent),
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
      child: Text(title.toUpperCase(), 
        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1)),
    );
  }

 // ==================== Updated _buildStructuredComplaintsList ====================

Widget _buildStructuredComplaintsList(String statusType) {
  final complaints = _getFilteredList(statusType);
  if (_isLoading) return const Center(child: CircularProgressIndicator(color: Colors.white));
  if (complaints.isEmpty) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.inbox_outlined, size: 80, color: Colors.white24),
          const SizedBox(height: 16),
          Text("NO $statusType COMPLAINTS", 
            style: const TextStyle(color: Colors.white38, fontSize: 16)),
        ],
      ),
    );
  }

  return ListView.builder(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    itemCount: complaints.length,
    itemBuilder: (context, index) {
      final item = complaints[index];
      final DateTime createdAt = DateTime.tryParse(item['created_at']?.toString() ?? '') ?? DateTime.now();
      final bool isDup = _isDuplicate(item, _allComplaints);

      return FadeInUp(
        duration: Duration(milliseconds: 300 + (index * 80)),
        child: GestureDetector(
          onTap: () => Navigator.push(
            context, 
            MaterialPageRoute(builder: (_) => ComplaintDetailPage(complaint: item))
          ),
          child: Container(
            width: double.infinity,           // Full Width
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withOpacity(0.12)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),   // Increased padding
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status + Date Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _statusChip(item['status'] ?? 'New'),
                      Text(
                        DateFormat('dd MMM • hh:mm a').format(createdAt),
                        style: const TextStyle(color: Color.fromARGB(255, 255, 255, 255), fontSize: 11),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Title
                  Text(
                    item['title'] ?? 'Untitled Complaint',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Description
                  Text(
                    item['description'] ?? '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color.fromARGB(255, 255, 255, 255), fontSize: 13.5, height: 1.4),
                  ),

                  const SizedBox(height: 12),

                  // Bottom Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (isDup)
                        const Chip(
                          label: Text("🔴 Duplicate", style: TextStyle(fontSize: 11, color: Colors.white)),
                          backgroundColor: Colors.redAccent,
                          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                        )
                      else
                        Text(
                          item['category'] ?? '',
                          style: const TextStyle(color: Colors.cyanAccent, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      
                      const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white54, size: 18),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

Widget _statusChip(String status) {
  Color color = Colors.orange;
  if (status == 'Resolved') color = Colors.green;
  else if (status == 'Assigned') color = const Color.fromARGB(255, 78, 164, 235);
  else if (status == 'Rejected') color = Colors.red;

  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    decoration: BoxDecoration(
      color: color.withOpacity(0.15),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withOpacity(0.4)),
    ),
    child: Text(
      status.toUpperCase(),
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
    ),
  );
}
}