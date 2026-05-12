import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:io';

// ============================================================
//  ADMIN BUS ROUTES PAGE
//  Dependencies: flutter_map, latlong2, supabase_flutter,
//                image_picker, http
// ============================================================

class AdminBusRoutesPage extends StatefulWidget {
  const AdminBusRoutesPage({super.key});
  @override
  State<AdminBusRoutesPage> createState() => _AdminBusRoutesPageState();
}

class _AdminBusRoutesPageState extends State<AdminBusRoutesPage>
    with TickerProviderStateMixin {
  // ---- Palette ----
  static const Color bg        = Color(0xFF0D2233);
  static const Color surface   = Color(0xFF132840);
  static const Color card      = Color(0xFF1A3550);
  static const Color accent    = Color(0xFF00C2FF);
  static const Color accentSoft= Color(0xFF1A4A6A);
  static const Color textPri   = Colors.white;
  static const Color textSec   = Color(0xFF8AABB8);

  // ---- Map ----
  final MapController _mapCtrl = MapController();
  List<Polyline> _polylines    = [];
  List<Marker>   _markers      = [];

  // ---- Data ----
  List<Map<String, dynamic>> _routes = [];
  bool _loading = true;

  // ---- Add-mode ----
  bool          _addingMode   = false;
  List<LatLng>  _tempPoints   = [];
  List<String>  _tempStopNames= [];
  String        _tempRouteName= '';
  String        _tempBusNumber= '';
  TimeOfDay     _tempDepart   = const TimeOfDay(hour: 8,  minute: 0);
  TimeOfDay     _tempArrive   = const TimeOfDay(hour: 10, minute: 0);
  double        _tempPrice    = 50;
  String        _tempFreq     = '';
  String        _tempDuration = '';
  String        _tempImageUrl = '';
  bool          _uploading    = false;
  bool          _geocoding    = false;

  static const List<Color> _routeColors = [
    Color(0xFF00C2FF), Color(0xFF00E676), Color(0xFFFF6D00),
    Color(0xFFE040FB), Color(0xFFFFD740), Color(0xFFFF4081),
    Color(0xFF40C4FF), Color(0xFF69F0AE),
  ];

  @override
  void initState() { super.initState(); _loadRoutes(); }

  // ==================== DATA ====================

  Future<void> _loadRoutes() async {
    setState(() => _loading = true);
    try {
      final res = await Supabase.instance.client
          .from('bus_routes').select('*').order('created_at', ascending: false);
      _routes = List<Map<String, dynamic>>.from(res);
      _buildOverlays();
    } catch (e) { _snack('Error: $e', Colors.redAccent); }
    finally { if (mounted) setState(() => _loading = false); }
  }

  void _buildOverlays() {
    _polylines = []; _markers = [];
    for (int i = 0; i < _routes.length; i++) {
      final r     = _routes[i];
      final pts   = _parsePoints(r['route_points']);
      final color = _routeColors[i % _routeColors.length];
      if (pts.isEmpty) continue;
      _polylines.add(Polyline(points: pts, color: color, strokeWidth: 4));
      _markers.add(Marker(
        point: pts.first, width: 32, height: 32,
        child: Container(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2)),
          child: const Icon(Icons.directions_bus, color: Colors.white, size: 16),
        ),
      ));
      if (pts.length > 1) {
        _markers.add(Marker(
          point: pts.last, width: 28, height: 28,
          child: Container(
            decoration: BoxDecoration(color: Colors.white24, shape: BoxShape.circle,
                border: Border.all(color: color, width: 2)),
            child: Icon(Icons.flag_rounded, color: color, size: 14),
          ),
        ));
      }
    }
    setState(() {});
  }

  List<LatLng> _parsePoints(dynamic raw) {
    if (raw == null) return [];
    try {
      final List list = raw is String ? jsonDecode(raw) : (raw is List ? raw : []);
      return list.map((p) {
        if (p is List) return LatLng(p[0].toDouble(), p[1].toDouble());
        return LatLng(
          (p['lat'] ?? p['latitude'] ?? 0).toDouble(),
          (p['lng'] ?? p['longitude'] ?? 0).toDouble(),
        );
      }).toList();
    } catch (_) { return []; }
  }

  // ==================== GEOCODING ====================

  Future<LatLng?> _addressToLatLng(String address) async {
    final url = Uri.parse(
        'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(address)}&format=json&limit=1');
    try {
      final res = await http.get(url, headers: {'User-Agent': 'BusAdminApp/1.0'});
      final data = jsonDecode(res.body) as List;
      if (data.isNotEmpty) return LatLng(double.parse(data[0]['lat']), double.parse(data[0]['lon']));
    } catch (_) {}
    return null;
  }

  Future<String> _latLngToAddress(LatLng p) async {
    final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=${p.latitude}&lon=${p.longitude}');
    try {
      final res = await http.get(url, headers: {'User-Agent': 'BusAdminApp/1.0'});
      final data = jsonDecode(res.body);
      final name = data['display_name']?.toString() ?? '';
      return name.split(',').first.trim();
    } catch (_) { return 'Stop ${_tempPoints.length}'; }
  }

  // ==================== IMAGE UPLOAD ====================

  Future<void> _pickAndUpload(StateSetter upd) async {
    final xf = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 60);
    if (xf == null) return;
    upd(() => _uploading = true);
    try {
      final bytes    = await File(xf.path).readAsBytes();
      final fileName = 'bus_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await Supabase.instance.client.storage.from('bus-image').uploadBinary(fileName, bytes);
      final url = Supabase.instance.client.storage.from('bus-image').getPublicUrl(fileName);
      upd(() { _tempImageUrl = url; _uploading = false; });
    } catch (e) { upd(() => _uploading = false); _snack('Upload failed: $e', Colors.redAccent); }
  }

  // ==================== SAVE ====================

  Future<void> _saveRoute() async {
    if (_tempPoints.length < 2) { _snack('Kam az kam 2 stop zaroor add karein', Colors.orange); return; }
    setState(() => _loading = true);
    try {
      final pointsJson = _tempPoints.map((p) => {'lat': p.latitude, 'lng': p.longitude}).toList();
      await Supabase.instance.client.from('bus_routes').insert({
        'route_name'        : _tempRouteName,
        'bus_number'        : _tempBusNumber,
        'departure_time'    : '${_tempDepart.hour.toString().padLeft(2,'0')}:${_tempDepart.minute.toString().padLeft(2,'0')}',
        'arrival_time'      : '${_tempArrive.hour.toString().padLeft(2,'0')}:${_tempArrive.minute.toString().padLeft(2,'0')}',
        'ticket_price'      : _tempPrice,
        'frequency'         : _tempFreq.isEmpty ? null : _tempFreq,
        'estimated_duration': _tempDuration.isEmpty ? null : _tempDuration,
        'bus_image_url'     : _tempImageUrl.isEmpty ? null : _tempImageUrl,
        'route_points'      : pointsJson,
        'stop_names'        : _tempStopNames,
        'total_stops'       : _tempPoints.length,
        'status'            : 'Active',
        'updated_at'        : DateTime.now().toIso8601String(),
      });
      setState(() { _addingMode = false; _tempPoints = []; _tempStopNames = []; });
      _loadRoutes();
      _snack('Route successfully save ho gai! 🚌', Colors.green);
    } catch (e) {
      setState(() => _loading = false);
      _snack('Error: $e', Colors.redAccent);
    }
  }

  // ==================== DIALOG ====================

  void _showAddDialog() {
    final nameCtrl  = TextEditingController();
    final busCtrl   = TextEditingController();
    final priceCtrl = TextEditingController(text: '50');
    final freqCtrl  = TextEditingController();
    final durCtrl   = TextEditingController();
    final stopsCtrl = TextEditingController();
    _tempImageUrl = ''; _tempPoints = []; _tempStopNames = [];
    _tempDepart = const TimeOfDay(hour: 8, minute: 0);
    _tempArrive = const TimeOfDay(hour: 10, minute: 0);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(
        builder: (ctx, upd) => Container(
          height: MediaQuery.of(context).size.height * 0.92,
          decoration: const BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              // Handle
              const SizedBox(height: 12),
              Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(10))),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    const Icon(Icons.add_road_rounded, color: accent),
                    const SizedBox(width: 10),
                    const Text('Add new Route', style: TextStyle(color: textPri, fontSize: 18, fontWeight: FontWeight.w900)),
                    const Spacer(),
                    IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close, color: textSec)),
                  ],
                ),
              ),
              const Divider(color: Colors.white10),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label('ROUTE INFORMATION'),
                      const SizedBox(height: 10),
                      _field(nameCtrl,  'Route Name *',     Icons.route),
                      const SizedBox(height: 10),
                      _field(busCtrl,   'Bus Number *',     Icons.directions_bus),
                      const SizedBox(height: 10),
                      _field(priceCtrl, 'Ticket Price (Rs) *', Icons.confirmation_number_outlined, type: TextInputType.number),
                      const SizedBox(height: 10),
                      _field(freqCtrl,  'Frequency (e.g. Har 15 min)', Icons.loop),
                      const SizedBox(height: 10),
                      _field(durCtrl,   'Estimated Duration (e.g. 45 min)', Icons.timer_outlined),
                      const SizedBox(height: 20),

                      _label('SCHEDULE'),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: _timeTile(ctx, upd, 'Departure', _tempDepart, (t) => upd(() => _tempDepart = t))),
                          const SizedBox(width: 12),
                          Expanded(child: _timeTile(ctx, upd, 'Arrival',   _tempArrive, (t) => upd(() => _tempArrive = t))),
                        ],
                      ),
                      const SizedBox(height: 20),

                      _label('STOPS (comma separated — geocoding se map par auto-place honge)'),
                      const SizedBox(height: 10),
                      _field(stopsCtrl, 'e.g. Saddar, Malir, Gulshan', Icons.location_on_outlined, maxLines: 2),
                      const SizedBox(height: 20),

                      _label('BUS IMAGE'),
                      const SizedBox(height: 10),
                      GestureDetector(
                        onTap: () => _pickAndUpload(upd),
                        child: Container(
                          height: 100,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: _tempImageUrl.isNotEmpty ? accent : Colors.white12),
                          ),
                          child: _uploading
                              ? const Center(child: CircularProgressIndicator(color: accent))
                              : _tempImageUrl.isNotEmpty
                                  ? ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.network(_tempImageUrl, fit: BoxFit.cover, width: double.infinity))
                                  : const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                      Icon(Icons.add_a_photo_outlined, color: accent, size: 30),
                                      SizedBox(height: 6),
                                      Text('upload Bus picture', style: TextStyle(color: textSec, fontSize: 12)),
                                    ]),
                        ),
                      ),
                      const SizedBox(height: 28),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _geocoding ? null : () async {
                            if (nameCtrl.text.isEmpty || busCtrl.text.isEmpty) {
                              _snack('Plz Enter Routes name', Colors.orange); return;
                            }
                            upd(() => _geocoding = true);
                            // Geocode typed stops
                            if (stopsCtrl.text.isNotEmpty) {
                              final typed = stopsCtrl.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
                              for (final s in typed) {
                                final coords = await _addressToLatLng('$s, Pakistan');
                                if (coords != null) { _tempPoints.add(coords); _tempStopNames.add(s); }
                              }
                            }
                            _tempRouteName = nameCtrl.text.trim();
                            _tempBusNumber = busCtrl.text.trim();
                            _tempPrice     = double.tryParse(priceCtrl.text) ?? 50;
                            _tempFreq      = freqCtrl.text.trim();
                            _tempDuration  = durCtrl.text.trim();
                            upd(() => _geocoding = false);
                            Navigator.pop(ctx);
                            setState(() => _addingMode = true);
                            _snack('Tap On Map to add more stops', const Color(0xFF00C2FF));
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: accent, foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: _geocoding
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                              : const Icon(Icons.map_rounded),
                          label: Text(_geocoding ? 'Locating a stops...' : 'Continue on Maps',
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== BUILD ====================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        iconTheme: const IconThemeData(color: textPri),
        title: Text(
          _addingMode ? '📍 Stops Marking ' : 'BUS ROUTES CONTROL',
          style: const TextStyle(color: textPri, fontWeight: FontWeight.w900, letterSpacing: 1.2, fontSize: 16),
        ),
        centerTitle: true,
        actions: [
          if (_addingMode) ...[
            IconButton(
              onPressed: _tempPoints.isNotEmpty ? () {
                setState(() { _tempPoints.removeLast(); _tempStopNames.removeLast(); });
              } : null,
              icon: const Icon(Icons.undo_rounded, color: Colors.orangeAccent),
              tooltip: 'Undo last stop',
            ),
            IconButton(
              onPressed: _saveRoute,
              icon: const Icon(Icons.check_circle_rounded, color: Colors.greenAccent),
              tooltip: ' Save your Route ',
            ),
            IconButton(
              onPressed: () { setState(() { _addingMode = false; _tempPoints = []; _tempStopNames = []; }); },
              icon: const Icon(Icons.cancel, color: Colors.redAccent),
              tooltip: 'Cancel',
            ),
          ],
          if (!_addingMode)
            IconButton(onPressed: _loadRoutes, icon: const Icon(Icons.refresh, color: textSec)),
        ],
      ),
      floatingActionButton: !_addingMode
          ? FloatingActionButton.extended(
              onPressed: _showAddDialog,
              backgroundColor: accent,
              foregroundColor: Colors.black,
              icon: const Icon(Icons.add_road_rounded),
              label: const Text('New Route', style: TextStyle(fontWeight: FontWeight.w900)),
            )
          : null,
      body: Column(
        children: [
          // ---- MAP ----
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.42,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
              child: FlutterMap(
                mapController: _mapCtrl,
                options: MapOptions(
                  initialCenter: const LatLng(33.6844, 73.0479),
                  initialZoom: 12,
                  onTap: (tapPos, point) async {
                    if (!_addingMode) return;
                    setState(() {
                      _tempPoints.add(point);
                      _tempStopNames.add('Stop ${_tempPoints.length}');
                    });
                    // Reverse geocode in background
                    final name = await _latLngToAddress(point);
                    if (mounted) setState(() {
                      if (_tempStopNames.isNotEmpty) _tempStopNames[_tempStopNames.length - 1] = name;
                    });
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.app.busadmin',
                  ),
                  PolylineLayer(polylines: [
                    ..._polylines,
                    if (_addingMode && _tempPoints.length > 1)
                      Polyline(points: _tempPoints, color: accent, strokeWidth: 4),
                  ]),
                  MarkerLayer(markers: [
                    ..._markers,
                    if (_addingMode) ..._tempPoints.asMap().entries.map((e) => Marker(
                      point: e.value, width: 30, height: 30,
                      child: Container(
                        decoration: BoxDecoration(color: e.key == 0 ? Colors.greenAccent : accent, shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2)),
                        child: Center(child: Text('${e.key + 1}', style: const TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold))),
                      ),
                    )).toList(),
                  ]),
                ],
              ),
            ),
          ),

          // ---- ADD MODE HINT ----
          if (_addingMode)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: accent.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.touch_app, color: accent, size: 18),
                  const SizedBox(width: 10),
                  Expanded(child: Text(
                    'Tap on map to add routes •  ${_tempPoints.length} stops added',
                    style: const TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w600),
                  )),
                ],
              ),
            ),

          // ---- ROUTES LIST ----
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: accent))
                : _routes.isEmpty
                    ? Center(child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.directions_bus_outlined, color: Colors.white12, size: 60),
                          const SizedBox(height: 12),
                          const Text('No Routes available yet', style: TextStyle(color: textSec)),
                        ],
                      ))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 90),
                        itemCount: _routes.length,
                        itemBuilder: (_, i) => _routeTile(_routes[i], i),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _routeTile(Map<String, dynamic> r, int i) {
    final color    = _routeColors[i % _routeColors.length];
    final isActive = r['status'] == 'Active';
    final pts      = _parsePoints(r['route_points']);
    List stopNames = [];
    try { stopNames = r['stop_names'] is List ? r['stop_names'] : (r['stop_names'] != null ? jsonDecode(r['stop_names']) : []); } catch (_) {}

    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => AdminRouteDetailPage(route: r, color: color, reloadCallback: _loadRoutes))),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.2)),
          boxShadow: [BoxShadow(color: Colors.black38, blurRadius: 8, offset: const Offset(0, 3))],
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  // Bus image or icon
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: (r['bus_image_url'] != null && r['bus_image_url'].toString().isNotEmpty)
                        ? Image.network(r['bus_image_url'], width: 56, height: 56, fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _busIconBox(color))
                        : _busIconBox(color),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r['route_name'] ?? '', style: const TextStyle(color: textPri, fontWeight: FontWeight.bold, fontSize: 15)),
                        const SizedBox(height: 3),
                        Text('Bus #${r['bus_number'] ?? 'N/A'}  •  ${pts.length} stops',
                            style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        Wrap(spacing: 6, children: [
                          if (r['departure_time'] != null) _chip(Icons.schedule, r['departure_time'].toString()),
                          if (r['ticket_price'] != null)   _chip(Icons.confirmation_number_outlined, 'Rs. ${r['ticket_price']}'),
                          if (r['frequency'] != null)      _chip(Icons.loop, r['frequency']),
                        ]),
                      ],
                    ),
                  ),
                  Column(
                    children: [
                      GestureDetector(
                        onTap: () async {
                          final ns = isActive ? 'Inactive' : 'Active';
                          await Supabase.instance.client.from('bus_routes')
                              .update({'status': ns, 'updated_at': DateTime.now().toIso8601String()}).eq('id', r['id']);
                          _loadRoutes();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: isActive ? Colors.green.withOpacity(0.15) : Colors.red.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: isActive ? Colors.greenAccent.withOpacity(0.4) : Colors.redAccent.withOpacity(0.4)),
                          ),
                          child: Text(isActive ? 'ACTIVE' : 'OFF',
                              style: TextStyle(color: isActive ? Colors.greenAccent : Colors.redAccent, fontSize: 9, fontWeight: FontWeight.w900)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Icon(Icons.chevron_right, color: Colors.white24, size: 18),
                    ],
                  ),
                ],
              ),
            ),
            // Stop names bar
            if (stopNames.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Wrap(
                  spacing: 6, runSpacing: 4,
                  children: stopNames.take(5).map<Widget>((s) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: color.withOpacity(0.2)),
                    ),
                    child: Text(s.toString(), style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w600)),
                  )).toList()
                    ..addAll(stopNames.length > 5 ? [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(6)),
                        child: Text('+${stopNames.length - 5} more', style: const TextStyle(color: Colors.white38, fontSize: 10)),
                      )
                    ] : []),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _busIconBox(Color color) => Container(
    width: 56, height: 56,
    decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
    child: Icon(Icons.directions_bus, color: color, size: 28),
  );

  Widget _chip(IconData icon, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(color: Colors.white.withOpacity(0.07), borderRadius: BorderRadius.circular(6)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: const Color(0xFF8AABB8), size: 11), const SizedBox(width: 3),
      Text(label, style: const TextStyle(color: Color(0xFF8AABB8), fontSize: 10)),
    ]),
  );

  Widget _label(String t) => Text(t, style: const TextStyle(color: textSec, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1));

  Widget _field(TextEditingController ctrl, String hint, IconData icon,
      {TextInputType type = TextInputType.text, int maxLines = 1}) {
    return TextFormField(
      controller: ctrl, style: const TextStyle(color: textPri), keyboardType: type, maxLines: maxLines,
      decoration: InputDecoration(
        hintText: hint, hintStyle: const TextStyle(color: textSec, fontSize: 13),
        prefixIcon: Icon(icon, color: accent, size: 18),
        filled: true, fillColor: Colors.white.withOpacity(0.06),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: accent, width: 1.5)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      ),
    );
  }

  Widget _timeTile(BuildContext ctx, StateSetter upd, String label, TimeOfDay time, Function(TimeOfDay) onPick) {
    return GestureDetector(
      onTap: () async {
        final t = await showTimePicker(
          context: ctx, initialTime: time,
          builder: (c, child) => Theme(
            data: ThemeData.dark().copyWith(colorScheme: const ColorScheme.dark(primary: accent)),
            child: child!,
          ),
        );
        if (t != null) onPick(t);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.06), borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withOpacity(0.3)),
        ),
        child: Row(children: [
          const Icon(Icons.access_time, color: accent, size: 16), const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: textSec, fontSize: 9, fontWeight: FontWeight.bold)),
            Text(time.format(ctx), style: const TextStyle(color: textPri, fontSize: 13, fontWeight: FontWeight.bold)),
          ]),
        ]),
      ),
    );
  }

  void _snack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg), backgroundColor: color, behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }
}

// ============================================================
//  ADMIN ROUTE DETAIL PAGE
// ============================================================
class AdminRouteDetailPage extends StatefulWidget {
  final Map<String, dynamic> route;
  final Color color;
  final VoidCallback reloadCallback;
  const AdminRouteDetailPage({super.key, required this.route, required this.color, required this.reloadCallback});

  @override
  State<AdminRouteDetailPage> createState() => _AdminRouteDetailPageState();
}

class _AdminRouteDetailPageState extends State<AdminRouteDetailPage> {
  static const Color bg      = Color(0xFF0D2233);
  static const Color surface = Color(0xFF132840);
  static const Color card    = Color(0xFF1A3550);
  static const Color accent  = Color(0xFF00C2FF);
  static const Color textPri = Colors.white;
  static const Color textSec = Color(0xFF8AABB8);

  late Map<String, dynamic> _route;
  List<LatLng> _points = [];
  List<String> _stops  = [];
  bool _editMode = false;

  late TextEditingController _nameCtrl;
  late TextEditingController _busCtrl;
  late TextEditingController _priceCtrl;
  late TextEditingController _freqCtrl;
  late TextEditingController _durCtrl;
  TimeOfDay _depart = const TimeOfDay(hour: 8,  minute: 0);
  TimeOfDay _arrive = const TimeOfDay(hour: 10, minute: 0);
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _route = Map<String, dynamic>.from(widget.route);
    _parseData();
    _nameCtrl  = TextEditingController(text: _route['route_name']?.toString() ?? '');
    _busCtrl   = TextEditingController(text: _route['bus_number']?.toString() ?? '');
    _priceCtrl = TextEditingController(text: _route['ticket_price']?.toString() ?? '');
    _freqCtrl  = TextEditingController(text: _route['frequency']?.toString() ?? '');
    _durCtrl   = TextEditingController(text: _route['estimated_duration']?.toString() ?? '');
    _parseTime('departure_time', (t) => _depart = t);
    _parseTime('arrival_time',   (t) => _arrive = t);
  }

  void _parseTime(String key, Function(TimeOfDay) set) {
    try {
      final raw = _route[key]?.toString() ?? '';
      final parts = raw.split(':');
      if (parts.length >= 2) set(TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])));
    } catch (_) {}
  }

  void _parseData() {
    final raw = _route['route_points'];
    _points = [];
    try {
      final list = raw is String ? jsonDecode(raw) as List : (raw is List ? raw : []);
      _points = list.map<LatLng>((p) {
        if (p is List) return LatLng(p[0].toDouble(), p[1].toDouble());
        return LatLng((p['lat'] ?? 0).toDouble(), (p['lng'] ?? 0).toDouble());
      }).toList();
    } catch (_) {}
    try {
      final sn = _route['stop_names'];
      _stops = sn is List ? List<String>.from(sn) : (sn is String ? List<String>.from(jsonDecode(sn)) : []);
    } catch (_) { _stops = []; }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await Supabase.instance.client.from('bus_routes').update({
        'route_name'        : _nameCtrl.text.trim(),
        'bus_number'        : _busCtrl.text.trim(),
        'ticket_price'      : double.tryParse(_priceCtrl.text) ?? _route['ticket_price'],
        'frequency'         : _freqCtrl.text.trim().isEmpty ? null : _freqCtrl.text.trim(),
        'estimated_duration': _durCtrl.text.trim().isEmpty ? null : _durCtrl.text.trim(),
        'departure_time'    : '${_depart.hour.toString().padLeft(2,'0')}:${_depart.minute.toString().padLeft(2,'0')}',
        'arrival_time'      : '${_arrive.hour.toString().padLeft(2,'0')}:${_arrive.minute.toString().padLeft(2,'0')}',
        'updated_at'        : DateTime.now().toIso8601String(),
      }).eq('id', _route['id']);
      widget.reloadCallback();
      setState(() => _editMode = false);
      _snack('Route updated✓', Colors.greenAccent);
    } catch (e) { _snack('Error: $e', Colors.redAccent); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: surface,
        title: const Text('Do You Want To Delete Route?', style: TextStyle(color: textPri, fontWeight: FontWeight.bold)),
        content: const Text('Undo is not possible.', style: TextStyle(color: textSec)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel', style: TextStyle(color: textSec))),
          TextButton(onPressed: () => Navigator.pop(context, true),  child: const Text('Delete', style: TextStyle(color: Colors.redAccent))),
        ],
      ),
    );
    if (ok != true) return;
    await Supabase.instance.client.from('bus_routes').delete().eq('id', _route['id']);
    widget.reloadCallback();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isActive = _route['status'] == 'Active';

    return Scaffold(
      backgroundColor: bg,
      body: CustomScrollView(
        slivers: [
          // ---- Map AppBar ----
          SliverAppBar(
            expandedHeight: 260,
            pinned: true,
            backgroundColor: bg,
            iconTheme: const IconThemeData(color: textPri),
            title: Text(_route['route_name'] ?? '', style: const TextStyle(color: textPri, fontWeight: FontWeight.w900, fontSize: 15)),
            actions: [
              if (!_editMode) IconButton(
                onPressed: () => setState(() => _editMode = true),
                icon: const Icon(Icons.edit_rounded, color: accent),
              ),
              if (_editMode) ...[
                IconButton(onPressed: _saving ? null : _save, icon: const Icon(Icons.check_circle, color: Colors.greenAccent)),
                IconButton(onPressed: () => setState(() => _editMode = false), icon: const Icon(Icons.close, color: textSec)),
              ],
              IconButton(onPressed: _delete, icon: const Icon(Icons.delete_outline, color: Colors.redAccent)),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: ClipRRect(
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
                child: _points.isEmpty
                    ? Container(color: surface, child: const Center(child: Icon(Icons.map_outlined, color: Colors.white24, size: 60)))
                    : FlutterMap(
                        options: MapOptions(initialCenter: _points.first, initialZoom: 13),
                        children: [
                          TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.app.busadmin'),
                          PolylineLayer(polylines: [Polyline(points: _points, color: widget.color, strokeWidth: 5)]),
                          MarkerLayer(markers: [
                            Marker(point: _points.first, width: 30, height: 30,
                                child: Container(decoration: BoxDecoration(color: Colors.greenAccent, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                                    child: const Icon(Icons.directions_bus, color: Colors.black, size: 16))),
                            if (_points.length > 1)
                              Marker(point: _points.last, width: 28, height: 28,
                                  child: Container(decoration: BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                                      child: const Icon(Icons.flag_rounded, color: Colors.white, size: 14))),
                          ]),
                        ],
                      ),
              ),
            ),
          ),

          // ---- Content ----
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status + image row
                  Row(
                    children: [
                      if (_route['bus_image_url'] != null && _route['bus_image_url'].toString().isNotEmpty)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.network(_route['bus_image_url'], width: 80, height: 60, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const SizedBox()),
                        ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(_route['route_name'] ?? '', style: const TextStyle(color: textPri, fontSize: 20, fontWeight: FontWeight.w900)),
                          Text('Bus #${_route['bus_number'] ?? ''}', style: TextStyle(color: widget.color, fontSize: 14)),
                        ]),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: isActive ? Colors.green.withOpacity(0.15) : Colors.red.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: isActive ? Colors.greenAccent.withOpacity(0.4) : Colors.redAccent.withOpacity(0.4)),
                        ),
                        child: Text(isActive ? '🟢 ACTIVE' : '🔴 INACTIVE',
                            style: TextStyle(color: isActive ? Colors.greenAccent : Colors.redAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Edit / View fields
                  if (_editMode) ...[
                    _sLabel('EDIT DETAILS'),
                    const SizedBox(height: 12),
                    _eField(_nameCtrl,  'Route Name',     Icons.route),
                    const SizedBox(height: 10),
                    _eField(_busCtrl,   'Bus Number',     Icons.directions_bus),
                    const SizedBox(height: 10),
                    _eField(_priceCtrl, 'Ticket Price',   Icons.confirmation_number_outlined, type: TextInputType.number),
                    const SizedBox(height: 10),
                    _eField(_freqCtrl,  'Frequency',      Icons.loop),
                    const SizedBox(height: 10),
                    _eField(_durCtrl,   'Duration',       Icons.timer_outlined),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(child: _timeEditTile('Departure', _depart, (t) => setState(() => _depart = t))),
                      const SizedBox(width: 12),
                      Expanded(child: _timeEditTile('Arrival',   _arrive, (t) => setState(() => _arrive = t))),
                    ]),
                    const SizedBox(height: 20),
                  ] else ...[
                    _sLabel('ROUTE DETAILS'),
                    const SizedBox(height: 12),
                    _grid([
                      _infoCard('Ticket Price',  'Rs. ${_route['ticket_price'] ?? 'N/A'}', Icons.confirmation_number_outlined),
                      _infoCard('Departure',     _route['departure_time']?.toString() ?? 'N/A', Icons.schedule),
                      _infoCard('Arrival',       _route['arrival_time']?.toString() ?? 'N/A',   Icons.schedule_send),
                      _infoCard('Duration',      _route['estimated_duration']?.toString() ?? 'N/A', Icons.timer_outlined),
                      _infoCard('Frequency',     _route['frequency']?.toString() ?? 'N/A', Icons.loop),
                      _infoCard('Total Stops',   '${_points.length}', Icons.location_on_outlined),
                    ]),
                    const SizedBox(height: 24),
                  ],

                  // Stops timeline
                  if (_stops.isNotEmpty) ...[
                    _sLabel('STOPS / STATIONS (${_stops.length})'),
                    const SizedBox(height: 12),
                    ..._stops.asMap().entries.map((e) => _stopTile(e.key, e.value)),
                    const SizedBox(height: 40),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stopTile(int i, String name) {
    final isFirst = i == 0;
    final isLast  = i == _stops.length - 1;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 28, child: Column(children: [
          Container(width: 20, height: 20, decoration: BoxDecoration(
            color: isFirst ? Colors.greenAccent : isLast ? Colors.redAccent : widget.color,
            shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5),
          ), child: Center(child: Text('${i+1}', style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)))),
          if (!isLast) Container(width: 2, height: 36, color: Colors.white12),
        ])),
        const SizedBox(width: 12),
        Expanded(child: Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withOpacity(0.07))),
            child: Text(name, style: const TextStyle(color: textPri, fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        )),
      ],
    );
  }

  Widget _grid(List<Widget> children) => GridView.count(
    crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10,
    shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), childAspectRatio: 4.8,
    children: children,
  );

  Widget _infoCard(String label, String value, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white10)),
    child: Row(children: [
      Icon(icon, color: accent, size: 18), const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(label, style: const TextStyle(color: textSec, fontSize: 9, fontWeight: FontWeight.bold)),
        Text(value, style: const TextStyle(color: textPri, fontSize: 13, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
      ])),
    ]),
  );

  Widget _sLabel(String t) => Text(t, style: const TextStyle(color: textSec, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.2));

  Widget _eField(TextEditingController ctrl, String hint, IconData icon, {TextInputType type = TextInputType.text}) =>
    TextFormField(
      controller: ctrl, style: const TextStyle(color: textPri), keyboardType: type,
      decoration: InputDecoration(
        hintText: hint, hintStyle: const TextStyle(color: textSec, fontSize: 13),
        prefixIcon: Icon(icon, color: accent, size: 18),
        filled: true, fillColor: Colors.white.withOpacity(0.06),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: accent)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );

  Widget _timeEditTile(String label, TimeOfDay time, Function(TimeOfDay) onPick) => GestureDetector(
    onTap: () async {
      final t = await showTimePicker(
        context: context, initialTime: time,
        builder: (c, child) => Theme(data: ThemeData.dark().copyWith(colorScheme: const ColorScheme.dark(primary: accent)), child: child!),
      );
      if (t != null) onPick(t);
    },
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.06), borderRadius: BorderRadius.circular(12), border: Border.all(color: accent.withOpacity(0.3))),
      child: Row(children: [
        const Icon(Icons.access_time, color: accent, size: 16), const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: textSec, fontSize: 9, fontWeight: FontWeight.bold)),
          Text(time.format(context), style: const TextStyle(color: textPri, fontSize: 13, fontWeight: FontWeight.bold)),
        ]),
      ]),
    ),
  );

  void _snack(String msg, Color color) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg), backgroundColor: color, behavior: SnackBarBehavior.floating,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  ));
}