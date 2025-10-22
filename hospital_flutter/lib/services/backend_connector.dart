// services/backend_connector.dart

import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:powersync/powersync.dart';

class BackendConnector extends PowerSyncBackendConnector {
  // ============================================
  // CONFIGURATION
  // ============================================

  // ✅ YOUR POWERSYNC CLOUD INSTANCE URL
  static const String powerSyncUrl =
      'https://68f7aec2b5d9c7719ad744f1.powersync.journeyapps.com';

  // Your backend API for write operations
  static const String apiUrl = 'http://10.0.2.2:5000'; // Android emulator
  // For iOS: 'http://localhost:5000'
  // For device: 'http://YOUR_IP:5000'

  // ============================================
  // AUTHENTICATION
  // ============================================

  @override
  Future<PowerSyncCredentials?> fetchCredentials() async {
    try {
      final token = await _getAuthToken();

      if (token == null) {
        debugPrint('❌ Failed to get auth token');
        return null;
      }

      debugPrint('✅ Got PowerSync credentials');

      return PowerSyncCredentials(endpoint: powerSyncUrl, token: token);
    } catch (e) {
      debugPrint('❌ fetchCredentials error: $e');
      return null;
    }
  }

  // Get authentication token
  Future<String?> _getAuthToken() async {
    try {
      // ✅ YOUR DEVELOPMENT TOKEN
      return 'eyJhbGciOiJSUzI1NiIsImtpZCI6InBvd2Vyc3luYy1kZXYtMzIyM2Q0ZTMifQ.eyJzdWIiOiJ1c2VyLWFuZGVyc29uIiwiaWF0IjoxNzYxMTIxNDM0LCJpc3MiOiJodHRwczovL3Bvd2Vyc3luYy1hcGkuam91cm5leWFwcHMuY29tIiwiYXVkIjoiaHR0cHM6Ly82OGY3YWVjMmI1ZDljNzcxOWFkNzQ0ZjEucG93ZXJzeW5jLmpvdXJuZXlhcHBzLmNvbSIsImV4cCI6MTc2MTE2NDYzNH0.HE0kdF26b1Dy7FFPHww5WmIdjPPrwoRhzaRuUjVbttsFsBMAPwEhZBkHbX28Gih67kuowKochXHWufcfVjltyC-uZ30hyJ0GkRpemg33csmtgyBiw7cub-itkyyzNuW74VeDkYx_EEcFJmsUBRKdcfKoHHmrVYaMYki3khS-lh5l2A0GHJiF2hKjwEcwldcfMfly_oS2w4pLbeFoPiyA_W8Iqa1uFd-2z3mttNGKAyDfS19Z460rwy0cQ0gsCNluaUX27G9J_424jQIL8se8tPP3eJX-uJus7ieBUff7hRu2yD17XALUVy5tTMb4vmBti_ejr-GhYjOrQvSIthqchQ';
    } catch (e) {
      debugPrint('❌ Auth token error: $e');
      return null;
    }
  }

  // ============================================
  // UPLOAD DATA (Local changes → Backend)
  // ============================================

  @override
  Future<void> uploadData(PowerSyncDatabase database) async {
    final transaction = await database.getCrudBatch(limit: 100);

    if (transaction == null || transaction.crud.isEmpty) {
      return;
    }

    try {
      debugPrint('📤 Uploading ${transaction.crud.length} changes...');

      for (final operation in transaction.crud) {
        await _processOperation(operation);
      }

      await transaction.complete();

      debugPrint('✅ Upload complete');
    } catch (e) {
      debugPrint('❌ Upload failed: $e');
      rethrow;
    }
  }

  Future<void> _processOperation(CrudEntry operation) async {
    final table = operation.table;
    final opType = operation.op;
    final data = operation.opData;

    // Check if data is null
    if (data == null) {
      debugPrint('⚠️  Operation data is null');
      return;
    }

    if (table != 'patients') {
      debugPrint('⚠️  Unknown table: $table');
      return;
    }

    try {
      switch (opType) {
        case UpdateType.put:
          await _upsertPatient(data);
          break;

        case UpdateType.patch:
          await _updatePatient(data);
          break;

        case UpdateType.delete:
          // Safely get ID from data
          final id = data['id'];
          if (id != null) {
            await _deletePatient(id.toString());
          }
          break;
      }
    } catch (e) {
      debugPrint('❌ Operation failed: $opType on $table - $e');
      rethrow;
    }
  }

  // ============================================
  // API CALLS
  // ============================================

  Future<void> _upsertPatient(Map<String, dynamic> data) async {
    final response = await http.post(
      Uri.parse('$apiUrl/api/patients'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(data),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('Upsert failed: ${response.statusCode}');
    }
  }

  Future<void> _updatePatient(Map<String, dynamic> data) async {
    final id = data['id'];
    final response = await http.put(
      Uri.parse('$apiUrl/api/patients/$id'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(data),
    );

    if (response.statusCode != 200) {
      throw Exception('Update failed: ${response.statusCode}');
    }
  }

  Future<void> _deletePatient(String id) async {
    final response = await http.delete(
      Uri.parse('$apiUrl/api/patients/$id'),
      headers: {'Content-Type': 'application/json'},
    );

    if (response.statusCode != 200) {
      throw Exception('Delete failed: ${response.statusCode}');
    }
  }

  // ============================================
  // CONNECTION CHECK
  // ============================================

  Future<bool> checkConnection() async {
    try {
      final response = await http
          .get(Uri.parse('$apiUrl/health'))
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}
