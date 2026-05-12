import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:animate_do/animate_do.dart';
import 'vendor_detail_approval_page.dart';

class ApprovalsListPage extends StatelessWidget {
  const ApprovalsListPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Dummy Data for Pending Approvals
    final List<Map<String, dynamic>> pendingList = [
      {"id": "V-001", "name": "Zeeshan Electrician", "type": "Vendor", "category": "Electrician", "experience": "5 Years", "status": "Pending"},
      {"id": "S-002", "name": "HealthCare Clinic", "type": "Service Provider", "category": "Health", "experience": "10 Years", "status": "Pending"},
    ];

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('PENDING APPROVALS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Stack(
        children: [
          _backgroundGradient(),
          SafeArea(
            child: ListView.builder(
              padding: const EdgeInsets.all(15),
              itemCount: pendingList.length,
              itemBuilder: (context, index) {
                final user = pendingList[index];
                return FadeInLeft(
                  delay: Duration(milliseconds: index * 100),
                  child: _approvalCard(context, user),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _backgroundGradient() => Container(decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF2E0249), Color(0xFF1A0F2E)], begin: Alignment.topLeft, end: Alignment.bottomRight)));

  Widget _approvalCard(BuildContext context, Map<String, dynamic> user) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      child: InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => VendorApprovalListPage())),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), border: Border.all(color: Colors.white10)),
              child: Row(
                children: [
                  CircleAvatar(radius: 25, backgroundColor: Colors.white12, child: Icon(user['type'] == 'Vendor' ? Icons.build : Icons.local_hospital, color: Colors.blueAccent)),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user['name'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                        Text("${user['type']} | ${user['category']}", style: const TextStyle(color: Colors.white54, fontSize: 11)),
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
  }
}