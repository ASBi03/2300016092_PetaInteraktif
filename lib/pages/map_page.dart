import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/location_model.dart';
import '../services/api_service.dart';

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  final ApiService _apiService = ApiService();
  final MapController _mapController = MapController();

  // Titik awal peta: perkiraan koordinat UAD Yogyakarta.
  // Sesuaikan dengan kampus kamu jika perlu.
  static const LatLng _initialCenter = LatLng(-7.8236, 110.3880);

  List<LocationModel> _locations = [];

  // Tugas 1: state untuk fitur "Pin Point".
  bool _isPicking = false; // sedang mode "Pilih di Peta"?
  LatLng? _pickedPoint; // posisi marker sementara

  @override
  void initState() {
    super.initState();
    _fetchLocations();
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _fetchLocations() async {
    try {
      final data = await _apiService.getLocations();
      if (!mounted) return;
      setState(() => _locations = data);
    } catch (e) {
      if (!mounted) return;
      _showMessage('Error: $e');
    }
  }

  // Alur izin GPS yang disarankan geolocator
  Future<Position?> _getPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      _showMessage('Aktifkan GPS terlebih dahulu.');
      return null;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      _showMessage('Izin lokasi ditolak.');
      return null;
    }
    if (permission == LocationPermission.deniedForever) {
      _showMessage('Izin lokasi diblokir. Buka pengaturan aplikasi.');
      await Geolocator.openAppSettings();
      return null;
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
  }

  // Tugas 1: tombol tambah menampilkan pilihan "Gunakan GPS" / "Pilih di Peta".
  Future<void> _addRecommendation() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Tandai lokasi dengan...',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFFFE0D2),
                child: Icon(Icons.my_location, color: Colors.deepOrange),
              ),
              title: const Text('Gunakan GPS'),
              subtitle: const Text('Pakai posisi kamu saat ini'),
              onTap: () => Navigator.pop(sheetContext, 'gps'),
            ),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFFFE0D2),
                child: Icon(Icons.push_pin, color: Colors.deepOrange),
              ),
              title: const Text('Pilih di Peta'),
              subtitle: const Text('Ketuk titik di peta'),
              onTap: () => Navigator.pop(sheetContext, 'map'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;

    if (choice == 'gps') {
      final position = await _getPosition();
      if (position == null || !mounted) return;
      await _saveRecommendation(LatLng(position.latitude, position.longitude));
    } else {
      // Mode "Pilih di Peta": marker sementara dimulai dari tengah peta.
      setState(() {
        _isPicking = true;
        _pickedPoint = _mapController.camera.center;
      });
    }
  }

  void _cancelPicking() {
    setState(() {
      _isPicking = false;
      _pickedPoint = null;
    });
  }

  // Tombol konfirmasi pada mode "Pilih di Peta": baru di sini data disimpan.
  Future<void> _confirmPickedPoint() async {
    final point = _pickedPoint;
    if (point == null) return;
    final saved = await _saveRecommendation(point);
    if (saved && mounted) _cancelPicking();
  }

  // Bagian "isi form + simpan", dipakai oleh GPS maupun Pilih di Peta.
  // Mengembalikan true jika data berhasil disimpan.
  Future<bool> _saveRecommendation(LatLng point) async {
    // Tugas 2: form memakai bottom sheet agar peta tetap terlihat.
    final result = await showModalBottomSheet<({String name, String description})>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => const _RecommendationForm(),
    );
    if (result == null || result.name.isEmpty) return false;

    bool success = false;
    try {
      success = await _apiService.addLocation(LocationModel(
        id: '',
        name: result.name,
        description: result.description,
        latitude: point.latitude,
        longitude: point.longitude,
      ));
    } catch (e) {
      if (!mounted) return false;
      _showMessage('Gagal menyimpan: $e');
      return false;
    }
    if (!mounted) return false;
    if (success) {
      await _fetchLocations();
      _mapController.move(point, 16);
      _showMessage('Rekomendasi berhasil disimpan!');
      return true;
    }
    _showMessage('Gagal menyimpan data.');
    return false;
  }

  // Tugas 3: detail tempat saat marker diketuk.
  void _showDetail(LocationModel loc) {
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                    child: Icon(_iconFor(loc.name), size: 30),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      loc.name,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Text(
                  loc.description.isEmpty
                      ? 'Belum ada deskripsi.'
                      : loc.description,
                  style: const TextStyle(fontSize: 15, height: 1.4),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.place_outlined, size: 18, color: scheme.outline),
                  const SizedBox(width: 6),
                  Text(
                    '${loc.latitude.toStringAsFixed(5)}, '
                    '${loc.longitude.toStringAsFixed(5)}',
                    style: TextStyle(color: scheme.outline, fontSize: 13),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Nilai tambahan: ikon marker berbeda per jenis makanan (berdasarkan nama).
  IconData _iconFor(String name) {
    final n = name.toLowerCase();
    if (n.contains('kopi') || n.contains('cafe') || n.contains('kafe')) {
      return Icons.local_cafe;
    }
    if (n.contains('bakso') || n.contains('soto') || n.contains('mie') ||
        n.contains('mi ') || n.contains('ramen')) {
      return Icons.ramen_dining;
    }
    if (n.contains('es ') || n.contains('jus') || n.contains('minum')) {
      return Icons.local_drink;
    }
    if (n.contains('pizza')) return Icons.local_pizza;
    if (n.contains('burger')) return Icons.lunch_dining;
    if (n.contains('roti') || n.contains('kue') || n.contains('bakery')) {
      return Icons.bakery_dining;
    }
    return Icons.restaurant;
  }

  Marker _buildMarker(LocationModel loc) {
    return Marker(
      point: LatLng(loc.latitude, loc.longitude),
      width: 100,
      height: 80,
      child: GestureDetector(
        onTap: () => _showDetail(loc),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.deepOrange,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: const [
                  BoxShadow(
                      blurRadius: 6,
                      offset: Offset(0, 2),
                      color: Colors.black38),
                ],
              ),
              child: Icon(_iconFor(loc.name), color: Colors.white, size: 22),
            ),
            const SizedBox(height: 3),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [
                  BoxShadow(blurRadius: 3, color: Colors.black26)
                ],
              ),
              child: Text(
                loc.name,
                style:
                    const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Nilai tambahan: pindahkan peta ke posisi GPS.
  Future<void> _goToMyLocation() async {
    final position = await _getPosition();
    if (position == null || !mounted) return;
    _mapController.move(LatLng(position.latitude, position.longitude), 16);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isPicking ? 'Ketuk peta untuk memilih titik' : 'KulinerHunt'),
        actions: [
          IconButton(
            icon: const Icon(Icons.my_location),
            tooltip: 'Lokasi saya',
            onPressed: _goToMyLocation,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
            onPressed: _fetchLocations,
          ),
        ],
      ),
      body: FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: _initialCenter,
          initialZoom: 14,
          // Tugas 1: saat mode "Pilih di Peta", pindahkan marker sementara.
          onTap: (tapPosition, point) {
            if (_isPicking) setState(() => _pickedPoint = point);
          },
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.kuliner_hunt', // ganti dengan ID aplikasi
          ),
          MarkerLayer(markers: _locations.map(_buildMarker).toList()),
          // Tugas 1: marker pin sementara (hanya saat mode "Pilih di Peta").
          if (_isPicking && _pickedPoint != null)
            MarkerLayer(
              markers: [
                Marker(
                  point: _pickedPoint!,
                  width: 50,
                  height: 50,
                  alignment: Alignment.topCenter, // ujung pin tepat di titik
                  child: const Icon(Icons.location_pin,
                      color: Colors.red, size: 50),
                ),
              ],
            ),
          RichAttributionWidget(
            attributions: [TextSourceAttribution('OpenStreetMap contributors')],
          ),
        ],
      ),
      // Tugas 1: saat mode "Pilih di Peta", tampilkan tombol konfirmasi dan batal.
      floatingActionButton: _isPicking
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FloatingActionButton.extended(
                  heroTag: 'batal',
                  onPressed: _cancelPicking,
                  backgroundColor: Colors.white,
                  icon: const Icon(Icons.close),
                  label: const Text('Batal'),
                ),
                const SizedBox(width: 12),
                FloatingActionButton.extended(
                  heroTag: 'konfirmasi',
                  onPressed: _confirmPickedPoint,
                  icon: const Icon(Icons.check),
                  label: const Text('Simpan Titik Ini'),
                ),
              ],
            )
          : FloatingActionButton.extended(
              heroTag: 'tambah',
              onPressed: _addRecommendation,
              icon: const Icon(Icons.add_location_alt),
              label: const Text('Rekomendasiin!'),
            ),
    );
  }
}

// Tugas 2: form bottom sheet (nama + deskripsi).
// Dibuat sebagai widget sendiri agar controller bisa di-dispose dengan benar.
class _RecommendationForm extends StatefulWidget {
  const _RecommendationForm();

  @override
  State<_RecommendationForm> createState() => _RecommendationFormState();
}

class _RecommendationFormState extends State<_RecommendationForm> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.pop(context, (
      name: _nameController.text.trim(),
      description: _descController.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // viewInsets.bottom agar form tidak tertutup keyboard
      padding: EdgeInsets.fromLTRB(
          24, 0, 24, MediaQuery.of(context).viewInsets.bottom + 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Rekomendasi Kuliner',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameController,
              autofocus: true,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: 'Misal: Nasi Goreng Pak Kumis',
                labelText: 'Nama Tempat / Menu',
                icon: Icon(Icons.fastfood, color: Colors.deepOrange),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _descController,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'Misal: Porsi besar, sekitar Rp 15.000',
                labelText: 'Deskripsi (menu andalan / kisaran harga)',
                icon: Icon(Icons.notes, color: Colors.deepOrange),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Batal'),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: _submit, child: const Text('Simpan')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
