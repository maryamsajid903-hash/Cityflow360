import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';

class AdminBackgroundSettingsPage extends StatefulWidget {
  const AdminBackgroundSettingsPage({super.key});

  @override
  State<AdminBackgroundSettingsPage> createState() => _AdminBackgroundSettingsPageState();
}

class _AdminBackgroundSettingsPageState extends State<AdminBackgroundSettingsPage>
    with SingleTickerProviderStateMixin {
  // ---- Palette (same as other pages) ----
  static const Color bg1     = Color(0xFF27576C);
  static const Color bg2     = Color(0xFF025875);
  static const Color bg3     = Color(0xFF136E95);
  static const Color accent  = Color(0xFF00C2FF);
  static const Color textPri = Colors.white;
  static const Color textSec = Color(0xFF8AABB8);
  static const Color cardBg  = Color(0x14FFFFFF);

  String? _currentUrl;
  bool _loading    = false;
  bool _uploading  = false;

  late AnimationController _pulseCtrl;
  late Animation<double>   _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.6, end: 1.0).animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));
    _loadBackground();
  }

  @override
  void dispose() { _pulseCtrl.dispose(); super.dispose(); }

  Future<void> _loadBackground() async {
    setState(() => _loading = true);
    try {
      final data = await Supabase.instance.client
          .from('app_settings')
          .select('background_image_url')
          .eq('id', 1)
          .maybeSingle();
      setState(() => _currentUrl = data?['background_image_url']);
    } catch (e) { debugPrint('Load error: $e'); }
    finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _uploadBackground() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1920, imageQuality: 85);
    if (picked == null) return;

    setState(() => _uploading = true);
    try {
      String ext = picked.name.split('.').last.toLowerCase();
      if (!['png', 'jpg', 'jpeg'].contains(ext)) ext = 'jpg';
      final fileName = 'auth_bg_${DateTime.now().millisecondsSinceEpoch}.$ext';
      final bytes    = await picked.readAsBytes();

      await Supabase.instance.client.storage
          .from('setting-media')
          .uploadBinary(fileName, bytes, fileOptions: FileOptions(contentType: 'image/$ext', upsert: true));

      final url = Supabase.instance.client.storage.from('setting-media').getPublicUrl(fileName);

      await Supabase.instance.client.from('app_settings').upsert({
        'id': 1,
        'auth_background_url': url,
        'updated_at': DateTime.now().toIso8601String(),
      });

      setState(() => _currentUrl = url);
      _snack('✅ Background successfully update ho gaya!', Colors.green);
    } catch (e) {
      debugPrint('Upload error: $e');
      _snack('❌ Upload failed: $e', Colors.redAccent);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _snack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w600)),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.all(16),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: textPri),
        title: const Text(
          'BACKGROUND SETTINGS',
          style: TextStyle(color: textPri, fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 16),
        ),
        centerTitle: true,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [bg1, bg2, bg3],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ---- INFO CARD ----
                _glassCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: accent.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.wallpaper_rounded, color: accent, size: 26),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Auth Screen Background', style: TextStyle(color: textPri, fontWeight: FontWeight.w900, fontSize: 15)),
                              SizedBox(height: 3),
                              Text('Login/Signup screen par dikhne wali image manage karein', style: TextStyle(color: textSec, fontSize: 11)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // ---- LABEL ----
                const Text(
                  'CURRENT BACKGROUND',
                  style: TextStyle(color: textSec, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.5),
                ),
                const SizedBox(height: 12),

                // ---- IMAGE PREVIEW ----
                _glassCard(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: SizedBox(
                      height: 300,
                      width: double.infinity,
                      child: _loading
                          ? _shimmer()
                          : _currentUrl != null
                              ? Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Image.network(
                                      _currentUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => _emptyState(),
                                    ),
                                    // Overlay gradient
                                    Container(
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [Colors.transparent, Color(0x88000000)],
                                        ),
                                      ),
                                    ),
                                    // Active badge
                                    Positioned(
                                      bottom: 14, left: 14,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: Colors.green.withOpacity(0.85),
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: const Row(children: [
                                          Icon(Icons.check_circle, color: Colors.white, size: 14),
                                          SizedBox(width: 6),
                                          Text('Active Background', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                                        ]),
                                      ),
                                    ),
                                    // Change overlay button
                                    Positioned(
                                      top: 12, right: 12,
                                      child: GestureDetector(
                                        onTap: _uploading ? null : _uploadBackground,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                          decoration: BoxDecoration(
                                            color: Colors.black54,
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: const Row(children: [
                                            Icon(Icons.edit_rounded, color: Colors.white, size: 14),
                                            SizedBox(width: 5),
                                            Text('Change', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                                          ]),
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : _emptyState(),
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // ---- UPLOAD TIPS ----
                _glassCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(children: [
                          Icon(Icons.tips_and_updates_rounded, color: accent, size: 16),
                          SizedBox(width: 8),
                          Text('Best Practices', style: TextStyle(color: accent, fontWeight: FontWeight.bold, fontSize: 13)),
                        ]),
                        const SizedBox(height: 12),
                        _tipRow('📐', 'Resolution: 1080×1920 ya usse zyada'),
                        _tipRow('📁', 'Format: JPG, PNG (max 5MB recommended)'),
                        _tipRow('🎨', 'Dark images better dikhti hain text ke saath'),
                        _tipRow('⚡', 'Lower quality = faster app load time'),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                // ---- UPLOAD BUTTON ----
                _uploading
                    ? _uploadingWidget()
                    : _uploadButton(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==================== WIDGETS ====================

  Widget _glassCard({required Widget child}) => Container(
    width: double.infinity,
    decoration: BoxDecoration(
      color: cardBg,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white.withOpacity(0.12)),
      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 12, offset: const Offset(0, 4))],
    ),
    child: child,
  );

  Widget _emptyState() => Container(
    color: Colors.white.withOpacity(0.05),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      AnimatedBuilder(
        animation: _pulseAnim,
        builder: (_, __) => Opacity(
          opacity: _pulseAnim.value,
          child: const Icon(Icons.image_outlined, color: Colors.white38, size: 64),
        ),
      ),
      const SizedBox(height: 14),
      const Text('Abhi tak koi background set nahi', style: TextStyle(color: Colors.white38, fontSize: 13)),
      const SizedBox(height: 6),
      const Text('Neeche se upload karein', style: TextStyle(color: Colors.white24, fontSize: 11)),
    ]),
  );

  Widget _shimmer() => Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [Colors.white.withOpacity(0.05), Colors.white.withOpacity(0.12), Colors.white.withOpacity(0.05)],
      ),
    ),
    child: const Center(child: CircularProgressIndicator(color: accent, strokeWidth: 2)),
  );

  Widget _tipRow(String emoji, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(children: [
      Text(emoji, style: const TextStyle(fontSize: 14)),
      const SizedBox(width: 10),
      Expanded(child: Text(text, style: const TextStyle(color: textSec, fontSize: 12))),
    ]),
  );

  Widget _uploadingWidget() => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(vertical: 22),
    decoration: BoxDecoration(
      color: accent.withOpacity(0.1),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: accent.withOpacity(0.3)),
    ),
    child: Column(children: [
      const SizedBox(
        width: 28, height: 28,
        child: CircularProgressIndicator(color: accent, strokeWidth: 2.5),
      ),
      const SizedBox(height: 12),
      const Text('Uploading...', style: TextStyle(color: accent, fontWeight: FontWeight.bold, fontSize: 14)),
      const SizedBox(height: 4),
      const Text('Please wait, image upload ho rahi hai', style: TextStyle(color: textSec, fontSize: 11)),
    ]),
  );

  Widget _uploadButton() => GestureDetector(
    onTap: _uploadBackground,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF007A9E), Color(0xFF00C2FF)]),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: accent.withOpacity(0.35), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.cloud_upload_rounded, color: Colors.white, size: 22),
        SizedBox(width: 12),
        Text('UPLOAD NEW BACKGROUND', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 1)),
      ]),
    ),
  );
}