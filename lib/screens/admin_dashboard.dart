import 'dart:async';
import 'package:flutter/material.dart';
import 'package:animate_do/animate_do.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// --- ALL PAGE IMPORTS ---
import 'complaint_management_page.dart';
import 'harassment_management_page.dart';
import 'vendor_detail_approval_page.dart';        // Vendor Page
import 'provider_approval_pages.dart';         // Provider Page (PendingProvidersListPage)
import 'post_education_ad_page.dart';
import 'admin_notifications_page.dart';
import 'admin_rescue_setup.dart';
import 'admin_bus_routes_page.dart';
import 'admin_ambulance_setup.dart';
import 'admin_background_settings_page.dart';
import 'admin_analytics_page.dart'; // Analytics Page

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  String userEmail = "Loading...";

  // Complaint Stats
  int _newComplaints = 0, _assignedComplaints = 0, _pendingComplaints = 0;
  int _resolvedComplaints = 0, _rejectedComplaints = 0;

  // Harassment Stats
  int _newHarassment = 0, _pendingHarassment = 0;
  int _resolvedHarassment = 0, _rejectedHarassment = 0;

  // Vendor Stats
  int _pendingVendors = 0, _approvedVendors = 0, _rejectedVendors = 0;

  // Provider Stats
  int _pendingProviders = 0, _approvedProviders = 0, _rejectedProviders = 0;

  StreamSubscription? _complaintSub;
  StreamSubscription? _harassmentSub;
  StreamSubscription? _vendorSub;
  StreamSubscription? _providerSub;

  @override
  void initState() {
    super.initState();
    _getCurrentUserEmail();
    _setupListeners();
  }

  void _getCurrentUserEmail() {
    final user = Supabase.instance.client.auth.currentUser;
    setState(() => userEmail = user?.email ?? "Admin");
  }

  void _setupListeners() {
    // Complaints Listener
    _complaintSub = Supabase.instance.client
        .from('complaints')
        .stream(primaryKey: ['id'])
        .listen((data) {
      int n = 0, a = 0, p = 0, rs = 0, rj = 0;
      for (var c in data) {
        String s = c['status'] ?? 'Pending';
        if (!(c['is_read'] ?? false)) n++;
        else if (s == 'Assigned') a++;
        else if (s == 'Pending') p++;
        else if (s == 'Resolved') rs++;
        else if (s == 'Rejected') rj++;
      }
      if (mounted) {
        setState(() {
          _newComplaints = n;
          _assignedComplaints = a;
          _pendingComplaints = p;
          _resolvedComplaints = rs;
          _rejectedComplaints = rj;
        });
      }
    });

    // Harassment Listener
    _harassmentSub = Supabase.instance.client
        .from('harassment_reports')
        .stream(primaryKey: ['id'])
        .listen((data) {
      int n = 0, p = 0, rs = 0, rj = 0;
      for (var r in data) {
        String s = r['status'] ?? 'Pending';
        if (!(r['is_read'] ?? false)) n++;
        else if (s == 'Pending') p++;
        else if (s == 'Resolved') rs++;
        else if (s == 'Rejected') rj++;
      }
      if (mounted) {
        setState(() {
          _newHarassment = n;
          _pendingHarassment = p;
          _resolvedHarassment = rs;
          _rejectedHarassment = rj;
        });
      }
    });

    // Vendor Listener
    _vendorSub = Supabase.instance.client
        .from('vendor_profiles')
        .stream(primaryKey: ['id'])
        .listen((data) {
      int p = 0, a = 0, r = 0;
      for (var v in data) {
        bool isApproved = v['is_approved'] == true;
        String status = (v['status'] ?? '').toString().toLowerCase();
        if (isApproved) a++;
        else if (status == 'rejected') r++;
        else p++;
      }
      if (mounted) {
        setState(() {
          _pendingVendors = p;
          _approvedVendors = a;
          _rejectedVendors = r;
        });
      }
    });

    // Provider Listener
    _providerSub = Supabase.instance.client
        .from('service_providers')
        .stream(primaryKey: ['id'])
        .listen((data) {
      int p = 0, a = 0, r = 0;
      for (var v in data) {
        String status = (v['status'] ?? 'Pending').toString();
        if (status == 'Approved') a++;
        else if (status == 'Rejected') r++;
        else p++;
      }
      if (mounted) {
        setState(() {
          _pendingProviders = p;
          _approvedProviders = a;
          _rejectedProviders = r;
        });
      }
    });
  }

  @override
  void dispose() {
    _complaintSub?.cancel();
    _harassmentSub?.cancel();
    _vendorSub?.cancel();
    _providerSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    double screenWidth = MediaQuery.of(context).size.width;
    bool isMobile = screenWidth < 1100;

    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 219, 228, 234),
      drawer: isMobile ? _buildSidebarContent(context, true) : null,
      body: Row(
        children: [
          if (!isMobile) _buildSidebarContent(context, false),
          Expanded(
            child: SafeArea(
              child: Column(
                children: [
                  _buildTopHeader(context, isMobile),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(screenWidth > 600 ? 30 : 15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FadeInDown(child: _sectionTitle("CIVIC COMPLAINT OVERVIEW", const Color(0xFF2D677A))),
                          const SizedBox(height: 25),
                          _buildResponsiveGrid([
                            _statCard("NEW", _newComplaints, Colors.blue.shade700, () => ComplaintManagementPage(filter: "NEW")),
                            _statCard("ASSIGNED", _assignedComplaints, Colors.purple.shade700, () => ComplaintManagementPage(filter: "ASSIGNED")),
                            _statCard("PENDING", _pendingComplaints, Colors.orange.shade800, () => ComplaintManagementPage(filter: "PENDING")),
                            _statCard("RESOLVED", _resolvedComplaints, Colors.green.shade700, () => ComplaintManagementPage(filter: "RESOLVED")),
                            _statCard("REJECTED", _rejectedComplaints, Colors.red.shade700, () => ComplaintManagementPage(filter: "REJECTED")),
                          ]),

                          const SizedBox(height: 50),

                          FadeInDown(child: _sectionTitle("HARASSMENT & SECURITY OVERVIEW", Colors.red.shade900)),
                          const SizedBox(height: 25),
                          _buildResponsiveGrid([
                            _statCard("NEW", _newHarassment, Colors.blue.shade700, () => HarassmentManagementPage(filter: "NEW")),
                            _statCard("PENDING", _pendingHarassment, Colors.orange.shade800, () => HarassmentManagementPage(filter: "PENDING")),
                            _statCard("RESOLVED", _resolvedHarassment, Colors.green.shade700, () => HarassmentManagementPage(filter: "RESOLVED")),
                            _statCard("REJECTED", _rejectedHarassment, Colors.red.shade700, () => HarassmentManagementPage(filter: "REJECTED")),
                          ]),

                          const SizedBox(height: 50),

                          // Providers Section
                          FadeInDown(child: _sectionTitle("SERVICE PROVIDERS APPROVALS", Colors.indigo.shade700)),
                          const SizedBox(height: 25),
                          _buildResponsiveGrid([
                            _statCard("PENDING", _pendingProviders, Colors.orange.shade800, () => PendingProvidersListPage(initialTab: 'PENDING')),
                            _statCard("APPROVED", _approvedProviders, Colors.green.shade700, () => PendingProvidersListPage(initialTab: 'APPROVED')),
                            _statCard("REJECTED", _rejectedProviders, Colors.red.shade700, () => PendingProvidersListPage(initialTab: 'REJECTED')),
                            _statCard("ALL", _pendingProviders + _approvedProviders + _rejectedProviders, Colors.indigo.shade700, () => PendingProvidersListPage(initialTab: 'ALL')),
                          ]),

                          const SizedBox(height: 50),

                          // Vendors Section
                          FadeInDown(child: _sectionTitle("VENDORS APPROVALS", Colors.teal.shade700)),
                          const SizedBox(height: 25),
                          _buildResponsiveGrid([
                            _statCard("PENDING", _pendingVendors, Colors.orange.shade800, () => VendorApprovalListPage(initialTab: 'PENDING')),
                            _statCard("APPROVED", _approvedVendors, Colors.green.shade700, () => VendorApprovalListPage(initialTab: 'APPROVED')),
                            _statCard("REJECTED", _rejectedVendors, Colors.red.shade700, () => VendorApprovalListPage(initialTab: 'REJECTED')),
                            _statCard("ALL", _pendingVendors + _approvedVendors + _rejectedVendors, Colors.teal.shade700, () => VendorApprovalListPage(initialTab: 'ALL')),
                          ]),

                          const SizedBox(height: 40),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== CONSISTENT STAT CARD ====================
  Widget _statCard(String label, int count, Color color, VoidCallback onTap) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.5), width: 2),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(count.toString(), style: TextStyle(color: color, fontSize: 38, fontWeight: FontWeight.w900)),
              const SizedBox(height: 6),
              Text(label, style: const TextStyle(color: Colors.grey, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 0.6)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, Color color) {
    return Text(title, style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 1.2));
  }

  Widget _buildResponsiveGrid(List<Widget> children) {
    return LayoutBuilder(builder: (context, constraints) {
      int crossAxisCount = constraints.maxWidth < 600 ? 2 : (constraints.maxWidth < 950 ? 3 : 4);
      return GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 15,
        mainAxisSpacing: 15,
        childAspectRatio: 1.45,
        children: children,
      );
    });
  }

  Widget _buildTopHeader(BuildContext context, bool isMobile) {
    return Padding(
      padding: const EdgeInsets.all(25),
      child: Row(
        children: [
          if (isMobile)
            Builder(builder: (ctx) => IconButton(
              icon: const Icon(Icons.menu, color: Color(0xFF234654), size: 28),
              onPressed: () => Scaffold.of(ctx).openDrawer(),
            )),
          const Expanded(child: Text("COMMAND CENTER",
              style: TextStyle(color: Color(0xFF234654), fontSize: 24, fontWeight: FontWeight.w900))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Row(children: [
              const Icon(Icons.circle, color: Colors.green, size: 8),
              const SizedBox(width: 10),
              Text(userEmail.split('@')[0].toUpperCase(),
                  style: const TextStyle(color: Color(0xFF234654), fontSize: 11, fontWeight: FontWeight.bold)),
            ]),
          )
        ],
      ),
    );
  }

  Widget _buildSidebarContent(BuildContext context, bool isDrawer) {
    return Container(
      width: 270,
      height: double.infinity,
      color: const Color(0xFF234654),
      child: Column(
        children: [
          const SizedBox(height: 50),
          const CircleAvatar(radius: 35, backgroundColor: Colors.white24, child: Icon(Icons.admin_panel_settings, size: 40, color: Colors.white)),
          const SizedBox(height: 15),
          const Text("SYSTEM ADMIN", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
          const Divider(color: Colors.white10, height: 40, indent: 20, endIndent: 20),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              children: [
                _sidebarItem(context, Icons.dashboard_rounded, "Dashboard", null, active: true),
                _sidebarItem(context, Icons.gavel_rounded, "Civic Complaints", const ComplaintManagementPage()),
                _sidebarItem(context, Icons.security_rounded, "Harassment Logs", const HarassmentManagementPage(filter: "NEW")),
                _sidebarItem(context, Icons.people_alt_rounded, "Service Providers", null),
                _sidebarItem(context, Icons.storefront_rounded, "Vendor Approvals", const VendorApprovalListPage()),
                _sidebarItem(context, Icons.analytics_rounded, "Analytics", AnalyticsDashboardPage()),
                 _sidebarItem(context, Icons.analytics_rounded, "Upload Bus Routes", AdminBusRoutesPage()),
                _sidebarItem(context, Icons.campaign_rounded, "Broadcast", const AdminNotificationsPage()),
                _sidebarItem(context, Icons.emergency_rounded, "Rescue Setup", const AdminRescueSafetyPage()),
                _sidebarItem(context, Icons.local_hospital_rounded, "Ambulance Setup", const AdminAmbulanceSetup()),
                _sidebarItem(context, Icons.home_work_rounded, "Background Setting", const AdminBackgroundSettingsPage()),
              ],
            ),
          ),
          _sidebarItem(context, Icons.logout_rounded, "Logout", null, onTap: () async {
            await Supabase.instance.client.auth.signOut();
            Navigator.pushReplacementNamed(context, '/');
          }),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _sidebarItem(BuildContext context, IconData icon, String title, Widget? target, {bool active = false, VoidCallback? onTap}) {
    return Material(
      color: Colors.transparent,
      child: ListTile(
        onTap: () {
          if (Navigator.canPop(context)) Navigator.pop(context);
          if (onTap != null) {
            onTap();
            return;
          }
          if (target != null) {
            Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => target));
          }
        },
        leading: Icon(icon, color: active ? Colors.cyanAccent : Colors.white70, size: 22),
        title: Text(title, style: TextStyle(color: active ? Colors.white : Colors.white70, fontSize: 13, fontWeight: active ? FontWeight.bold : FontWeight.normal)),
        tileColor: active ? Colors.white.withOpacity(0.1) : Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}