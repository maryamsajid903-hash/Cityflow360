import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:animate_do/animate_do.dart';

class AdminNotificationPage extends StatefulWidget {
  const AdminNotificationPage({super.key});

  @override
  State<AdminNotificationPage> createState() => _AdminNotificationPageState();
}

class _AdminNotificationPageState extends State<AdminNotificationPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _dateController = TextEditingController();
  final _timeController = TextEditingController();
  final _venueController = TextEditingController();

  String _targetAudience = 'All'; // Default value

  List<XFile> _pickedFiles = [];
  List<Uint8List> _pickedBytes = [];
  bool _isLoading = false;
  String? _editingId;

  final supabase = Supabase.instance.client;

  final List<String> audienceOptions = ['All', 'Residents', 'Service Providers', 'Vendors'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _titleController.dispose();
    _descController.dispose();
    _dateController.dispose();
    _timeController.dispose();
    _venueController.dispose();
    super.dispose();
  }

  // ====================== DIALOG ======================
  void _showStatusDialog({required String title, required String message, bool isError = false}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title, style: TextStyle(color: isError ? Colors.redAccent : Colors.green, fontWeight: FontWeight.bold)),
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

  // ====================== SAVE / UPDATE ======================
  Future<void> _saveNotification() async {
    if (_titleController.text.trim().isEmpty) {
      _showStatusDialog(title: "Missing Title", message: "Please enter announcement title.", isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      List<String> mediaUrls = [];

      for (int i = 0; i < _pickedFiles.length; i++) {
        final fileName = "notifications/${DateTime.now().millisecondsSinceEpoch}_${_pickedFiles[i].name}";
        await supabase.storage.from('notification-media').uploadBinary(fileName, _pickedBytes[i]);
        final url = supabase.storage.from('notification-media').getPublicUrl(fileName);
        mediaUrls.add(url);
      }

      final data = {
        'title': _titleController.text.trim(),
        'description': _descController.text.trim(),
        'date': _dateController.text.trim(),
        'time': _timeController.text.trim(),
        'venue': _venueController.text.trim(),
        'target_audience': _targetAudience,
        'media_urls': mediaUrls.isNotEmpty ? mediaUrls : null,
      };

      if (_editingId != null) {
        await supabase.from('notifications').update(data).eq('id', _editingId!);
        _showStatusDialog(title: "Success", message: "Announcement updated successfully.");
      } else {
        await supabase.from('notifications').insert(data);
        _showStatusDialog(title: "Published", message: "Announcement has been published successfully.");
      }

      _clearForm();
      _tabController.animateTo(1); // Go to History tab
    } catch (e) {
      _showStatusDialog(title: "Error", message: "Something went wrong.\n$e", isError: true);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _clearForm() {
    _titleController.clear();
    _descController.clear();
    _dateController.clear();
    _timeController.clear();
    _venueController.clear();
    setState(() {
      _targetAudience = 'All';
      _pickedFiles.clear();
      _pickedBytes.clear();
      _editingId = null;
    });
  }

  void _startEdit(Map<String, dynamic> item) {
    setState(() {
      _editingId = item['id'].toString();
      _titleController.text = item['title'] ?? '';
      _descController.text = item['description'] ?? '';
      _dateController.text = item['date'] ?? '';
      _timeController.text = item['time'] ?? '';
      _venueController.text = item['venue'] ?? '';
      _targetAudience = item['target_audience'] ?? 'All';
    });
    _tabController.animateTo(0);
  }

  Future<void> _deleteAnnouncement(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete Announcement?"),
        content: const Text("This action cannot be undone."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await supabase.from('notifications').delete().eq('id', id);
      _showStatusDialog(title: "Deleted", message: "Announcement has been removed.");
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
        title: const Text("BROADCAST CENTER", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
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
                    _buildFormView(),
                    _buildManageList(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderStats() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text("ANNOUNCEMENTS", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildModernTabBar() {
    return Container(
      height: 45,
      margin: const EdgeInsets.symmetric(horizontal: 20),
      child: TabBar(
        controller: _tabController,
        dividerColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        tabs: [
          _buildTabNode(0, "✍️ CREATE NEW", Colors.cyanAccent),
          _buildTabNode(1, "📜 HISTORY", Colors.orangeAccent),
        ],
      ),
    );
  }

  Widget _buildTabNode(int index, String title, Color color) {
    final isSelected = _tabController.index == index;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
      decoration: BoxDecoration(
        color: isSelected ? color.withOpacity(0.25) : Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(20),
        border: isSelected ? Border.all(color: color, width: 1.5) : null,
      ),
      child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900)),
    );
  }

  // ====================== FORM VIEW (with Target Audience) ======================
  Widget _buildFormView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Container(
        padding: const EdgeInsets.all(25),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.95),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _inputLabel("Announcement Title"),
            TextField(controller: _titleController, decoration: _inputDeco("e.g. Major Road Repair Work")),

            const SizedBox(height: 20),

            _inputLabel("Description"),
            TextField(controller: _descController, minLines: 4, maxLines: 6, decoration: _inputDeco("Write full details here...")),

            const SizedBox(height: 20),

            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _inputLabel("Date"),
                      TextField(controller: _dateController, decoration: _inputDeco("27-April-2026")),
                    ],
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _inputLabel("Time"),
                      TextField(controller: _timeController, decoration: _inputDeco("10:00 AM")),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            _inputLabel("Venue / Location"),
            TextField(controller: _venueController, decoration: _inputDeco("e.g. Sector 4, Wah Cantt")),

            const SizedBox(height: 20),

            // Target Audience Dropdown
            _inputLabel("Target Audience"),
            DropdownButtonFormField<String>(
              value: _targetAudience,
              decoration: _inputDeco("Select Audience"),
              items: audienceOptions.map((String value) {
                return DropdownMenuItem<String>(value: value, child: Text(value));
              }).toList(),
              onChanged: (newValue) {
                setState(() => _targetAudience = newValue!);
              },
            ),

            const SizedBox(height: 25),

            _inputLabel("Attachments (Images / Video)"),
            _buildMediaPickers(),

            const SizedBox(height: 35),

            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1B313B),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                        elevation: 5,
                      ),
                      onPressed: _saveNotification,
                      child: Text(_editingId != null ? "UPDATE ANNOUNCEMENT" : "PUBLISH BROADCAST", 
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaPickers() {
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
              _mediaBtn(Icons.add_photo_alternate_rounded, "Images", () => _pickMedia(false)),
              _mediaBtn(Icons.video_library_rounded, "Videos", () => _pickMedia(true)),
            ],
          ),
          if (_pickedBytes.isNotEmpty)
            SizedBox(
              height: 100,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _pickedBytes.length,
                itemBuilder: (context, i) => Padding(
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

  // ====================== HISTORY LIST ======================
  Widget _buildManageList() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: supabase.from('notifications').stream(primaryKey: ['id']).order('created_at', ascending: false),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: Colors.white));
        }

        final items = snapshot.data!;

        if (items.isEmpty) {
          return const Center(child: Text("No announcements yet", style: TextStyle(color: Colors.white70, fontSize: 16)));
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
                  title: Text(item['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("${item['date'] ?? ''} • ${item['time'] ?? ''}"),
                      Text("${item['venue'] ?? ''} • ${item['target_audience'] ?? 'All'}"),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _startEdit(item)),
                      IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteAnnouncement(item['id'].toString())),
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

  // ====================== HELPERS ======================
  Widget _inputLabel(String label) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(label.toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF1B313B))),
      );

  Widget _mediaBtn(IconData icon, String label, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Icon(icon, color: const Color(0xFF1B313B), size: 32),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ],
        ),
      );

  InputDecoration _inputDeco(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: Colors.grey.shade50,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      );
}