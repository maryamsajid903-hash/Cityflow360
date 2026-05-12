import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PostEducationAdPage extends StatefulWidget {
  final bool isAdmin;
  const PostEducationAdPage({super.key, this.isAdmin = false});

  @override
  State<PostEducationAdPage> createState() => _PostEducationAdPageState();
}

class _PostEducationAdPageState extends State<PostEducationAdPage> {
  final _formKey = GlobalKey<FormState>();
  final _supabase = Supabase.instance.client;
  bool _isLoading = false;
  File? _mediaFile;
  String _adType = 'institute';
  String _tutorType = 'Home Tuition';

  final _nameCtrl = TextEditingController();
  final _locCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _feesCtrl = TextEditingController();
  final _facCtrl = TextEditingController();
  final _waCtrl = TextEditingController();
  final _phCtrl = TextEditingController();

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (picked != null) setState(() => _mediaFile = File(picked.path));
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      String? imageUrl;
      if (_mediaFile != null) {
        final fileName = 'edu_${DateTime.now().millisecondsSinceEpoch}.jpg';
        await _supabase.storage.from('ads-media').upload(fileName, _mediaFile!);
        imageUrl = _supabase.storage.from('ads-media').getPublicUrl(fileName);
      }

      await _supabase.from('education_ads').insert({
        'provider_id': _supabase.auth.currentUser!.id,
        'type': _adType,
        'name': _nameCtrl.text,
        'location': _locCtrl.text,
        'description': _descCtrl.text,
        'fees_structure': _feesCtrl.text,
        'facilities': _facCtrl.text,
        'whatsapp_number': _waCtrl.text,
        'telephone_number': _phCtrl.text,
        'media_url': imageUrl,
        'tutor_category': _adType == 'tutor' ? _tutorType : null,
      });

      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F2027),
      appBar: AppBar(title: Text(widget.isAdmin ? "ADMIN: ADD AD" : "POST EDUCATION AD"), backgroundColor: Colors.transparent),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              DropdownButtonFormField<String>(
                value: _adType,
                dropdownColor: const Color(0xFF203A43),
                style: const TextStyle(color: Colors.white),
                items: ['institute', 'tutor'].map((e) => DropdownMenuItem(value: e, child: Text(e.toUpperCase()))).toList(),
                onChanged: (v) => setState(() => _adType = v!),
                decoration: const InputDecoration(labelText: "Category", labelStyle: TextStyle(color: Colors.cyanAccent)),
              ),
              if (_adType == 'tutor') 
                DropdownButtonFormField<String>(
                  value: _tutorType,
                  dropdownColor: const Color(0xFF203A43),
                  items: ['Home Tuition', 'Online', 'Academy'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                  onChanged: (v) => _tutorType = v!,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: "Tuition Type", labelStyle: TextStyle(color: Colors.cyanAccent)),
                ),
              _buildInput(_nameCtrl, "Name", Icons.business),
              _buildInput(_locCtrl, "Location", Icons.map),
              _buildInput(_descCtrl, "Description", Icons.info, lines: 3),
              _buildInput(_waCtrl, "WhatsApp", Icons.chat),
              _buildInput(_phCtrl, "Telephone", Icons.phone),
              const SizedBox(height: 20),
              GestureDetector(
                onTap: _pickImage,
                child: Container(
                  height: 150, width: double.infinity,
                  decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(15)),
                  child: _mediaFile == null ? const Icon(Icons.camera_alt, color: Colors.white54) : Image.file(_mediaFile!, fit: BoxFit.cover),
                ),
              ),
              const SizedBox(height: 30),
              _isLoading ? const CircularProgressIndicator() : ElevatedButton(
                onPressed: _submit,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.cyanAccent, minimumSize: const Size(double.infinity, 50)),
                child: const Text("SAVE AD", style: TextStyle(color: Colors.black)),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInput(TextEditingController c, String l, IconData i, {int lines = 1}) {
    return TextFormField(
      controller: c, maxLines: lines, style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(labelText: l, prefixIcon: Icon(i, color: Colors.cyanAccent), labelStyle: const TextStyle(color: Colors.white60)),
    );
  }
}