import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:animate_do/animate_do.dart';

class AdminHealthSetup extends StatefulWidget {
  const AdminHealthSetup({super.key});

  @override
  State<AdminHealthSetup> createState() => _AdminHealthSetupState();
}

class _AdminHealthSetupState extends State<AdminHealthSetup> {
  // Controllers
  final _hospitalNameController = TextEditingController();
  final _locationController = TextEditingController();
  final _appointmentNumber = TextEditingController();
  final _servicesController = TextEditingController();
  
  // Specialist Details (Dynamic list for multiple doctors)
  final _drNameController = TextEditingController();
  final _drSpecialityController = TextEditingController();
  final _drTimingController = TextEditingController();
  final _drFeesController = TextEditingController();

  // Dummy List for Admin View
  List<Map<String, dynamic>> healthFacilities = [
    {
      "title": "City General Hospital",
      "location": "Sector G-11, Islamabad",
      "contact": "051-1234567",
      "services": "ICU, Emergency, Pharmacy, Lab",
      "specialists": [
        {"name": "Dr. Ahmed", "field": "Cardiologist", "time": "9AM - 2PM", "fees": "2000"}
      ]
    }
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text("HEALTH FACILITY SETUP", 
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
      ),
      body: Stack(
        children: [
          _backgroundGradient(),
          SafeArea(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  // --- SECTION 1: ADD HOSPITAL/CLINIC ---
                  Padding(
                    padding: const EdgeInsets.all(15),
                    child: FadeInDown(child: _buildEntryForm()),
                  ),

                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    child: Row(
                      children: [
                        Icon(Icons.local_hospital, color: Colors.blueAccent, size: 20),
                        SizedBox(width: 10),
                        Text("REGISTERED FACILITIES", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                      ],
                    ),
                  ),

                  // --- SECTION 2: LIST OF FACILITIES ---
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 15),
                    itemCount: healthFacilities.length,
                    itemBuilder: (context, index) {
                      return FadeInUp(
                        delay: Duration(milliseconds: index * 100),
                        child: _healthFacilityTile(healthFacilities[index], index),
                      );
                    },
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _backgroundGradient() => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [Color(0xFF2E0249), Color(0xFF1A0F2E)],
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
      ),
    ),
  );

  Widget _buildEntryForm() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(25),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(25), border: Border.all(color: Colors.white10)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("Hospital / Clinic Details", style: TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 15),
              _input("Facility Title (e.g. Life Care Clinic)", Icons.business, _hospitalNameController),
              _input("Location / Address", Icons.location_on, _locationController),
              _input("Appointment Contact Number", Icons.phone, _appointmentNumber),
              _input("General Services (ICU, Lab etc.)", Icons.settings_suggest, _servicesController),
              
              const Divider(color: Colors.white12, height: 30),
              
              const Text("Specialist Doctor Details", style: TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 15),
              _input("Doctor Name", Icons.person, _drNameController),
              _input("Specialization (e.g. Skin, Heart)", Icons.workspace_premium, _drSpecialityController),
              Row(
                children: [
                  Expanded(child: _input("Timings", Icons.access_time, _drTimingController)),
                  const SizedBox(width: 10),
                  Expanded(child: _input("Fees (PKR)", Icons.payments, _drFeesController)),
                ],
              ),
              
              const SizedBox(height: 20),
              _actionBtn("SAVE FACILITY", Colors.blueAccent),
            ],
          ),
        ),
      ),
    );
  }

  Widget _healthFacilityTile(Map<String, dynamic> item, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white10),
      ),
      child: ExpansionTile(
        iconColor: Colors.blueAccent,
        collapsedIconColor: Colors.white38,
        leading: const CircleAvatar(backgroundColor: Colors.blueAccent, child: Icon(Icons.medical_services, color: Colors.white, size: 20)),
        title: Text(item['title'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: Text(item['location'], style: const TextStyle(color: Colors.white38, fontSize: 11)),
        children: [
          Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _detailRow("Services:", item['services']),
                _detailRow("Appointment:", item['contact']),
                const Divider(color: Colors.white12),
                const Text("Doctors & Fees:", style: TextStyle(color: Colors.orangeAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 5),
                // Dynamic Doctors List
                ...(item['specialists'] as List).map((doc) => Container(
                  margin: const EdgeInsets.only(top: 5),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("${doc['name']} (${doc['field']})", style: const TextStyle(color: Colors.white70, fontSize: 11)),
                      Text("Fee: ${doc['fees']}", style: const TextStyle(color: Colors.greenAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                    ],
                  ),
                )).toList(),
                const SizedBox(height: 15),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(onPressed: () {}, icon: const Icon(Icons.edit, size: 16), label: const Text("Edit")),
                    TextButton.icon(
                      onPressed: () => setState(() => healthFacilities.removeAt(index)), 
                      icon: const Icon(Icons.delete, size: 16, color: Colors.redAccent), 
                      label: const Text("Delete", style: TextStyle(color: Colors.redAccent))
                    ),
                  ],
                )
              ],
            ),
          )
        ],
      ),
    );
  }

  // --- UI COMPONENTS ---
  Widget _input(String h, IconData i, TextEditingController c) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(12)),
    child: TextField(
      controller: c,
      style: const TextStyle(color: Colors.white, fontSize: 12),
      decoration: InputDecoration(
        icon: Icon(i, color: Colors.white30, size: 18), 
        hintText: h, 
        hintStyle: const TextStyle(color: Colors.white24, fontSize: 11), 
        border: InputBorder.none
      ),
    ),
  );

  Widget _actionBtn(String t, Color c) => Container(
    width: double.infinity, height: 48,
    decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(12)),
    child: Center(child: Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
  );

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Row(
      children: [
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11)),
        const SizedBox(width: 5),
        Expanded(child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold))),
      ],
    ),
  );
}