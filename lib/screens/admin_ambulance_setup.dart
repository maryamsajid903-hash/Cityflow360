import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:animate_do/animate_do.dart';

class AdminAmbulanceSetup extends StatefulWidget {
  const AdminAmbulanceSetup({super.key});

  @override
  State<AdminAmbulanceSetup> createState() => _AdminAmbulanceSetupState();
}

class _AdminAmbulanceSetupState extends State<AdminAmbulanceSetup> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final supabase = Supabase.instance.client;

  // Controllers
  final _name = TextEditingController();
  final _area = TextEditingController();
  final _phone = TextEditingController();
  final _contact_number = TextEditingController();
  final _charges = TextEditingController();
  final _driverCharges = TextEditingController();

  String _type = 'Non-AC';
  bool _hasOxygen = false;
  bool _hasVentilator = false;

  List<XFile> _pickedFiles = [];
  List<Uint8List> _pickedBytes = [];
  bool _loading = false;
  String? _editingId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _name.dispose();
    _area.dispose();
    _phone.dispose();
    _contact_number.dispose();
    _charges.dispose();
    _driverCharges.dispose();
    super.dispose();
  }

  // ====================== MEDIA PICKER ======================
  Future<void> _pickMedia() async {
    final picker = ImagePicker();
    final List<XFile> images = await picker.pickMultiImage(imageQuality: 70);
    if (images.isNotEmpty) {
      for (var file in images) {
        final bytes = await file.readAsBytes();
        setState(() {
          _pickedFiles.add(file);
          _pickedBytes.add(bytes);
        });
      }
    }
  }

  // ====================== SUBMIT ======================
  Future<void> _submit() async {
    if (_name.text.trim().isEmpty || _phone.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Service Name and Phone are required")),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      List<String> urls = [];
      for (int i = 0; i < _pickedFiles.length; i++) {
        if (_pickedFiles[i].path.startsWith('http')) {
          urls.add(_pickedFiles[i].path);
          continue;
        }
        final fileName = "ambulance/${DateTime.now().millisecondsSinceEpoch}_$i.jpg";
        await supabase.storage.from('disaster-alerts').uploadBinary(fileName, _pickedBytes[i]);
        urls.add(supabase.storage.from('disaster-alerts').getPublicUrl(fileName));
      }

      final payload = {
        'service_name': _name.text.trim(),
        'area': _area.text.trim(),
        'contact_number': _phone.text.trim(),
        'contact_number': _contact_number.text.trim(),
        'charges':_charges.text.trim(),
        'ambulance_type': _type,
        'has_oxygen': _hasOxygen,
        'has_ventilator': _hasVentilator,
        'media_urls': urls,

      };

      if (_editingId == null) {
        await supabase.from('ambulances').insert(payload);
      } else {
        await supabase.from('ambulances').update(payload).eq('id', _editingId!);
      }

      _clearAll();
      _tabController.animateTo(1); // Go to List tab
    } catch (e) {
      debugPrint("Error: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _loading = false);
    }
  }

  void _clearAll() {
    _name.clear();
    _area.clear();
    _phone.clear();
    _contact_number.clear();
    _charges.clear();
    setState(() {
      _editingId = null;
      _pickedFiles.clear();
      _pickedBytes.clear();
      _type = 'Non-AC';
      _hasOxygen = false;
      _hasVentilator = false;
    });
  }

  void _startEdit(Map<String, dynamic> item) {
    setState(() {
      _editingId = item['id'].toString();
      _name.text = item['service_name'] ?? '';
      _area.text = item['area'] ?? '';
      _phone.text = item['contact_number'] ?? '';
      _contact_number.text = item['contact_number'] ?? '';
      _charges.text = item['charges']?? '';
      _type = item['ambulance_type'] ?? 'Non-AC';
      _hasOxygen = item['has_oxygen'] ?? false;
      _hasVentilator = item['has_ventilator'] ?? false;

      // Handle existing images
      final List<dynamic> urls = item['media_urls'] ?? [];
      _pickedFiles = urls.map((url) => XFile(url.toString())).toList();
      _pickedBytes = List.generate(_pickedFiles.length, (_) => Uint8List(0));

      _tabController.animateTo(0);
    });
  }

  Future<void> _delete(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete Ambulance?"),
        content: const Text("This action cannot be undone."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text("Delete", style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm == true) {
      await supabase.from('ambulances').delete().eq('id', id);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Ambulance deleted successfully")),
      );
    }
  }

  // ====================== BUILD ======================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "AMBULANCE MANAGEMENT",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.2),
        ),
        centerTitle: true,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.fromARGB(255, 39, 87, 108),
              Color.fromARGB(255, 2, 88, 117),
              Color.fromARGB(255, 19, 110, 149),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              const SizedBox(height: 15),
              _buildModernTabBar(),
              const SizedBox(height: 10),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    SingleChildScrollView(padding: const EdgeInsets.all(20), child: _buildRegisterForm()),
                    _buildHistoryList(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12),
      ),
      child: const Center(
        child: Text(
          "AMBULANCE SERVICES",
          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 1),
        ),
      ),
    );
  }

  Widget _buildModernTabBar() {
    return Container(
      height: 48,
      margin: const EdgeInsets.symmetric(horizontal: 20),
      child: TabBar(
        controller: _tabController,
        dividerColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        tabs: [
          _buildTabNode(0, "➕ REGISTER NEW", Colors.cyanAccent),
          _buildTabNode(1, "📋 ALL AMBULANCES", Colors.orangeAccent),
        ],
      ),
    );
  }

  Widget _buildTabNode(int index, String title, Color color) {
    final isSelected = _tabController.index == index;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: isSelected ? color.withOpacity(0.25) : Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(20),
        border: isSelected ? Border.all(color: color, width: 1.5) : null,
      ),
      child: Text(
        title,
        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900),
      ),
    );
  }

  // ====================== REGISTER FORM ======================
  Widget _buildRegisterForm() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _customTextField(_name, "Service Name", "e.g. City Care Ambulance"),
          _customTextField(_area, "Area / Location", "e.g. Sector F-10, Islamabad"),
          _customTextField(_phone, "Contact Number", "e.g. 03xx-xxxxxxx"),
          _customTextField(_contact_number, "Driver Contact (Optional)", ""),
          _customTextField(_charges, "Charges (Optional)", ""),

          const SizedBox(height: 20),
          _inputLabel("Ambulance Type"),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(12)),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _type,
                isExpanded: true,
                items: ['AC', 'Non-AC'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                onChanged: (val) => setState(() => _type = val!),
              ),
            ),
          ),

          SwitchListTile(
            title: const Text("Has Oxygen Tank"),
            value: _hasOxygen,
            onChanged: (val) => setState(() => _hasOxygen = val),
            activeColor: Colors.blue,
          ),
          SwitchListTile(
            title: const Text("Has Ventilator"),
            value: _hasVentilator,
            onChanged: (val) => setState(() => _hasVentilator = val),
            activeColor: Colors.blue,
          ),

          const SizedBox(height: 20),
          _inputLabel("Ambulance Photos"),
          InkWell(
            onTap: _pickMedia,
            child: Container(
              height: 100,
              width: double.infinity,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade400),
                borderRadius: BorderRadius.circular(16),
                color: Colors.grey.shade50,
              ),
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.camera_alt, size: 40, color: Colors.grey),
                    SizedBox(height: 8),
                    Text("Tap to add photos", style: TextStyle(color: Colors.grey)),
                  ],
                ),
              ),
            ),
          ),

          _buildImagePreview(),

          const SizedBox(height: 30),
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              onPressed: _loading ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1B313B),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 6,
              ),
              child: _loading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Text(_editingId == null ? "SAVE AMBULANCE" : "UPDATE AMBULANCE",
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _customTextField(TextEditingController controller, String label, String hint) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          filled: true,
          fillColor: Colors.grey.shade50,
        ),
      ),
    );
  }

  Widget _inputLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B313B))),
      );

  Widget _buildImagePreview() {
    if (_pickedFiles.isEmpty) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(
        height: 90,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          itemCount: _pickedFiles.length,
          itemBuilder: (context, i) => Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _pickedFiles[i].path.startsWith('http')
                      ? Image.network(_pickedFiles[i].path, width: 80, height: 80, fit: BoxFit.cover)
                      : Image.memory(_pickedBytes[i], width: 80, height: 80, fit: BoxFit.cover),
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: InkWell(
                    onTap: () => setState(() {
                      _pickedFiles.removeAt(i);
                      _pickedBytes.removeAt(i);
                    }),
                    child: const CircleAvatar(radius: 12, backgroundColor: Colors.red, child: Icon(Icons.close, size: 14, color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ====================== HISTORY LIST ======================
  Widget _buildHistoryList() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: supabase.from('ambulances').stream(primaryKey: ['id']).order('created_at', ascending: false),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: Colors.white));
        }

        final items = snapshot.data!;

        if (items.isEmpty) {
          return const Center(child: Text("No ambulances added yet", style: TextStyle(color: Colors.white70, fontSize: 16)));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return FadeInUp(
              duration: Duration(milliseconds: 100 + index * 50),
              child: Card(
                margin: const EdgeInsets.only(bottom: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  leading: item['media_urls'] != null && (item['media_urls'] as List).isNotEmpty
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network((item['media_urls'] as List)[0], width: 60, height: 60, fit: BoxFit.cover),
                        )
                      : const Icon(Icons.local_hospital, size: 50, color: Colors.grey),
                  title: Text(item['service_name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text("${item['area'] ?? ''} • ${item['contact_number'] ?? ''}"),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _startEdit(item)),
                      IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _delete(item['id'].toString())),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}