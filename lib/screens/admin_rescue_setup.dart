import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:animate_do/animate_do.dart';

class AdminRescueSafetyPage extends StatefulWidget {
  const AdminRescueSafetyPage({super.key});

  @override
  State<AdminRescueSafetyPage> createState() => _AdminRescueSafetyPageState();
}

class _AdminRescueSafetyPageState extends State<AdminRescueSafetyPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final supabase = Supabase.instance.client;

  // Controllers
  final _nameC = TextEditingController();
  final _centerC = TextEditingController();
  final _locC = TextEditingController();
  final _phoneC = TextEditingController();

  final _titleC = TextEditingController();
  final _catC = TextEditingController();
  final _doC = TextEditingController();
  final _avoidC = TextEditingController();

  List<XFile> _pickedFiles = [];
  List<Uint8List> _pickedBytes = [];
  bool _isLoading = false;
  String? _editingId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nameC.dispose();
    _centerC.dispose();
    _locC.dispose();
    _phoneC.dispose();
    _titleC.dispose();
    _catC.dispose();
    _doC.dispose();
    _avoidC.dispose();
    super.dispose();
  }

  // ====================== DIALOG ======================
  void _showStatusDialog({required String title, required String message, bool isError = false}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title, style: TextStyle(color: isError ? Colors.redAccent : Colors.greenAccent, fontWeight: FontWeight.bold)),
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("OK"))],
      ),
    );
  }

  // ====================== MEDIA PICKER ======================
  Future<void> _pickMedia(bool isVideo) async {
    final picker = ImagePicker();
    final List<XFile> files = isVideo 
        ? await picker.pickMultipleMedia() 
        : await picker.pickMultiImage();

    if (files.isNotEmpty) {
      for (var file in files) {
        final bytes = await file.readAsBytes();
        setState(() {
          _pickedFiles.add(file);
          _pickedBytes.add(bytes);
        });
      }
    }
  }

  // ====================== SAVE DATA ======================
  Future<void> _saveData(bool isRescue) async {
    setState(() => _isLoading = true);
    final table = isRescue ? 'rescue_contacts' : 'precautions';

    try {
      List<String> mediaUrls = [];

      if (!isRescue && _pickedBytes.isNotEmpty) {
        for (int i = 0; i < _pickedFiles.length; i++) {
          final fileName = "safety/${DateTime.now().millisecondsSinceEpoch}_${_pickedFiles[i].name}";
          await supabase.storage.from('disaster-alerts').uploadBinary(fileName, _pickedBytes[i]);
          mediaUrls.add(supabase.storage.from('disaster-alerts').getPublicUrl(fileName));
        }
      }

      final data = isRescue
          ? {
              'service_name': _nameC.text.trim(),
              'center_name': _centerC.text.trim(),
              'location': _locC.text.trim(),
              'contact_number': _phoneC.text.trim(),
            }
          : {
              'title': _titleC.text.trim(),
              'category': _catC.text.trim(),
              'what_to_do': _doC.text.trim(),
              'what_to_avoid': _avoidC.text.trim(),
              'media_urls': mediaUrls,
            };

      if (_editingId != null) {
        await supabase.from(table).update(data).eq('id', _editingId!);
        _showStatusDialog(title: "Success", message: "Entry updated successfully.");
      } else {
        await supabase.from(table).insert(data);
        _showStatusDialog(title: "Published", message: "Information has been published.");
      }

      _clearForm();
      _tabController.animateTo(isRescue ? 2 : 3);
    } catch (e) {
      _showStatusDialog(title: "Error", message: "Failed to save. Please try again.", isError: true);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _clearForm() {
    _nameC.clear();
    _centerC.clear();
    _locC.clear();
    _phoneC.clear();
    _titleC.clear();
    _catC.clear();
    _doC.clear();
    _avoidC.clear();
    setState(() {
      _pickedFiles.clear();
      _pickedBytes.clear();
      _editingId = null;
    });
  }

  void _startEdit(Map<String, dynamic> item, String table) {
    setState(() {
      _editingId = item['id'].toString();
      if (table == 'rescue_contacts') {
        _nameC.text = item['service_name'] ?? '';
        _centerC.text = item['center_name'] ?? '';
        _locC.text = item['location'] ?? '';
        _phoneC.text = item['contact_number'] ?? '';
        _tabController.animateTo(0);
      } else {
        _titleC.text = item['title'] ?? '';
        _catC.text = item['category'] ?? '';
        _doC.text = item['what_to_do'] ?? '';
        _avoidC.text = item['what_to_avoid'] ?? '';
        _tabController.animateTo(1);
      }
    });
  }

  Future<void> _deleteItem(String table, String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete?"),
        content: const Text("This action cannot be undone."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text("Delete", style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm == true) {
      await supabase.from(table).delete().eq('id', id);
      _showStatusDialog(title: "Deleted", message: "Item has been removed.");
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
        title: const Text(
          "RESCUE & SAFETY MANAGER",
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
              _buildHeaderStats(),
              const SizedBox(height: 15),
              _buildModernTabBar(),
              const SizedBox(height: 10),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    SingleChildScrollView(padding: const EdgeInsets.all(20), child: _buildForm(true)),
                    SingleChildScrollView(padding: const EdgeInsets.all(20), child: _buildForm(false)),
                    _buildManageList('rescue_contacts', 'service_name'),
                    _buildManageList('precautions', 'title'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ====================== HEADER STATS ======================
  Widget _buildHeaderStats() {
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
          "RESCUE SERVICES & SAFETY TIPS",
          style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold, letterSpacing: 1),
        ),
      ),
    );
  }

  // ====================== MODERN TAB BAR ======================
  Widget _buildModernTabBar() {
    return Container(
      height: 48,
      margin: const EdgeInsets.symmetric(horizontal: 20),
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        dividerColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        labelPadding: const EdgeInsets.symmetric(horizontal: 8),
        tabs: [
          _buildTabNode(0, "🚨 ADD RESCUE", Colors.blueAccent),
          _buildTabNode(1, "🛡️ ADD SAFETY TIP", Colors.cyanAccent),
          _buildTabNode(2, "📋 RESCUE LIST", Colors.orangeAccent),
          _buildTabNode(3, "📋 SAFETY TIPS LIST", Colors.greenAccent),
        ],
      ),
    );
  }

  Widget _buildTabNode(int index, String title, Color color) {
    final isSelected = _tabController.index == index;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isSelected ? color.withOpacity(0.25) : Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(20),
        border: isSelected ? Border.all(color: color, width: 1.5) : null,
      ),
      child: Text(
        title,
        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900),
      ),
    );
  }

  // ====================== FORM ======================
  Widget _buildForm(bool isRescue) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isRescue) ...[
            _inputLabel("Service Name"),
            TextField(controller: _nameC, decoration: _inputDeco("e.g. Edhi Foundation, Rescue 1122")),
            const SizedBox(height: 16),
           _inputLabel("Services"),
TextField(
  controller: _centerC,
  decoration: _inputDeco("e.g. list of services"),
  maxLines: null,      // auto expand
  minLines: 4,         // initial height
  keyboardType: TextInputType.multiline,
),
const SizedBox(height: 16),
            _inputLabel("Coverage"),
            TextField(controller: _locC, decoration: _inputDeco("e.g. GT Road, Wah Cantt")),
            const SizedBox(height: 16),
            _inputLabel("Contact Number"),
            TextField(controller: _phoneC, keyboardType: TextInputType.phone, decoration: _inputDeco("e.g. 051-1234567 or 1122")),
          ] else ...[
            _inputLabel("Tip Title"),
            TextField(controller: _titleC, decoration: _inputDeco("e.g. Earthquake Safety Tips")),
            const SizedBox(height: 16),
            _inputLabel("Category"),
            TextField(controller: _catC, decoration: _inputDeco("e.g. Natural Disaster, Fire Safety")),
            const SizedBox(height: 16),
            _inputLabel("What to Do"),
            TextField(controller: _doC, maxLines: 4, decoration: _inputDeco("List safety actions...")),
            const SizedBox(height: 16),
            _inputLabel("What to Avoid"),
            TextField(controller: _avoidC, maxLines: 4, decoration: _inputDeco("List dangerous actions...")),
            const SizedBox(height: 20),
            _inputLabel("Media Attachments (Optional)"),
            _buildMediaSection(),
          ],
          const SizedBox(height: 30),
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1B313B),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 6,
                    ),
                    onPressed: () => _saveData(isRescue),
                    child: Text(
                      _editingId == null ? "PUBLISH RESOURCE" : "UPDATE RESOURCE",
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildMediaSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _iconBtn(Icons.add_photo_alternate, "Images", () => _pickMedia(false)),
              _iconBtn(Icons.video_collection, "Videos", () => _pickMedia(true)),
            ],
          ),
          if (_pickedBytes.isNotEmpty)
            SizedBox(
              height: 100,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _pickedBytes.length,
                itemBuilder: (ctx, i) => Padding(
                  padding: const EdgeInsets.only(right: 12, top: 10),
                  child: Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(_pickedBytes[i], width: 80, height: 80, fit: BoxFit.cover),
                      ),
                      Positioned(
                        right: -6,
                        top: -6,
                        child: GestureDetector(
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
        ],
      ),
    );
  }

  // ====================== MANAGE LIST ======================
  Widget _buildManageList(String table, String titleField) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: supabase.from(table).stream(primaryKey: ['id']).order('created_at', ascending: false),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: Colors.white));
        }

        final items = snapshot.data!;

        if (items.isEmpty) {
          return const Center(child: Text("No records found", style: TextStyle(color: Colors.white70)));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return FadeInUp(
              duration: Duration(milliseconds: 100 + index * 60),
              child: Card(
                margin: const EdgeInsets.only(bottom: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  title: Text(item[titleField] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    table == 'rescue_contacts'
                        ? "${item['center_name'] ?? ''} • ${item['contact_number'] ?? ''}"
                        : item['category'] ?? '',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _startEdit(item, table)),
                      IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteItem(table, item['id'].toString())),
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

  // ====================== HELPER WIDGETS ======================
  Widget _inputLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text.toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF1B313B))),
      );

  InputDecoration _inputDeco(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: Colors.grey.shade50,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      );

  Widget _iconBtn(IconData icon, String label, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Icon(icon, color: const Color(0xFF1B313B), size: 32),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ],
        ),
      );
}