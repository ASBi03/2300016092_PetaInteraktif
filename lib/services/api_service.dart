// Langkah 4 — HTTP Service
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/location_model.dart';

class ApiService {
    static const String _baseUrl =
      'https://6b1ca08d7373e3cd83ecb3ad.mockapi.io/api/v1/locations';

  // GET: ambil daftar tempat makan
  Future<List<LocationModel>> getLocations() async {
    final response = await http.get(Uri.parse(_baseUrl));
    if (response.statusCode == 200) {
      final List<dynamic> jsonList = json.decode(response.body);
      return jsonList.map((e) => LocationModel.fromJson(e)).toList();
    }
    throw Exception('Gagal mengambil data (kode ${response.statusCode}).');
  }

  Future<bool> addLocation(LocationModel model) async {
    final response = await http.post(
      Uri.parse(_baseUrl),
      headers: {'Content-Type': 'application/json'},
      body: json.encode(model.toJson()),
    );
    if (response.statusCode == 201 || response.statusCode == 200) {
      return true; // 201 = Created
    }
    throw Exception('POST gagal (kode ${response.statusCode}): ${response.body}');
  }
}
