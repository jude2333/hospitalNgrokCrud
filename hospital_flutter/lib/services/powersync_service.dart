import 'dart:async';
import 'package:flutter/material.dart';
import 'package:powersync/powersync.dart' hide Table, Column, Index;
import 'package:powersync/powersync.dart' as ps;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart';
import '../models/patient.dart';
import 'backend_connector.dart';

class PowerSyncService {
  static PowerSyncService? _instance;
  late PowerSyncDatabase db;
  late BackendConnector _connector;
  bool _initialized = false;

  PowerSyncService._();

  static PowerSyncService get instance {
    _instance ??= PowerSyncService._();
    return _instance!;
  }

  // ============================================
  // INITIALIZATION
  // ============================================

  Future<void> initialize() async {
    if (_initialized) return;

    debugPrint('🚀 Initializing PowerSync...');

    // Get database path
    final dir = await getApplicationDocumentsDirectory();
    final path = join(dir.path, 'powersync.db');

    // Define schema - MUST match PowerSync Cloud sync rules
    final schema = Schema([
      ps.Table(
        'patients',
        [
          ps.Column.text('name'),
          ps.Column.integer('age'),
          ps.Column.text('gender'),
          ps.Column.text('contact'),
          ps.Column.text('address'),
          ps.Column.text('created_at'),
          ps.Column.text('updated_at'),
        ],
        indexes: [
          ps.Index('idx_name', [IndexedColumn('name')]),
        ],
      ),
    ]);

    // Create PowerSync database
    db = PowerSyncDatabase(schema: schema, path: path);
    await db.initialize();

    // Create backend connector
    _connector = BackendConnector();

    // ✅ CONNECT TO POWERSYNC CLOUD - This is the magic!
    await db.connect(connector: _connector);

    _initialized = true;
    debugPrint('✅ PowerSync initialized and connected');
  }

  // ============================================
  // REACTIVE QUERIES (PowerSync auto-updates these)
  // ============================================

  // Watch all patients - Updates automatically when data changes!
  Stream<List<Patient>> watchPatients() {
    return db.watch('SELECT * FROM patients ORDER BY created_at DESC').map((
      results,
    ) {
      return results.map((row) => Patient.fromRow(row)).toList();
    });
  }

  // Watch single patient
  Stream<Patient?> watchPatient(String id) {
    return db
        .watch('SELECT * FROM patients WHERE id = ?', parameters: [id])
        .map((results) {
          if (results.isEmpty) return null;
          return Patient.fromRow(results.first);
        });
  }

  // Search patients reactively
  Stream<List<Patient>> searchPatients(String query) {
    return db
        .watch(
          'SELECT * FROM patients WHERE name LIKE ? OR contact LIKE ? ORDER BY name',
          parameters: ['%$query%', '%$query%'],
        )
        .map((results) {
          return results.map((row) => Patient.fromRow(row)).toList();
        });
  }

  // ============================================
  // WRITE OPERATIONS (PowerSync uploads automatically)
  // ============================================

  // Create patient
  Future<void> createPatient(Patient patient) async {
    // Write to local database
    await db.execute(
      '''INSERT INTO patients (id, name, age, gender, contact, address, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)''',
      [
        patient.id,
        patient.name,
        patient.age,
        patient.gender,
        patient.contact,
        patient.address,
        DateTime.now().toIso8601String(),
        DateTime.now().toIso8601String(),
      ],
    );

    debugPrint('✅ Patient created locally: ${patient.id}');
    // PowerSync automatically uploads this to backend
  }

  // Update patient
  Future<void> updatePatient(Patient patient) async {
    await db.execute(
      '''UPDATE patients 
         SET name = ?, age = ?, gender = ?, contact = ?, address = ?, updated_at = ?
         WHERE id = ?''',
      [
        patient.name,
        patient.age,
        patient.gender,
        patient.contact,
        patient.address,
        DateTime.now().toIso8601String(),
        patient.id,
      ],
    );

    debugPrint('✅ Patient updated locally: ${patient.id}');
    // PowerSync automatically uploads changes
  }

  // Delete patient
  Future<void> deletePatient(String id) async {
    await db.execute('DELETE FROM patients WHERE id = ?', [id]);

    debugPrint('✅ Patient deleted locally: $id');
    // PowerSync automatically syncs deletion
  }

  // ============================================
  // SYNC STATUS
  // ============================================

  // Watch connection status
  Stream<SyncStatus> watchStatus() {
    return db.statusStream;
  }

  // Get current status
  SyncStatus get currentStatus {
    return db.currentStatus;
  }

  // Check if connected
  bool get isConnected {
    return db.currentStatus.connected;
  }

  // Get pending upload count
  Future<int> getPendingUploads() async {
    final batch = await db.getCrudBatch(limit: 1000);
    return batch?.crud.length ?? 0;
  }

  // ============================================
  // UTILITY
  // ============================================

  // Get single patient (one-time query)
  Future<Patient?> getPatient(String id) async {
    final results = await db.getAll('SELECT * FROM patients WHERE id = ?', [
      id,
    ]);

    if (results.isEmpty) return null;
    return Patient.fromRow(results.first);
  }

  // Get all patients (one-time query)
  Future<List<Patient>> getAllPatients() async {
    final results = await db.getAll(
      'SELECT * FROM patients ORDER BY created_at DESC',
    );
    return results.map((row) => Patient.fromRow(row)).toList();
  }

  // Wait for sync to complete
  Future<void> waitForSync() async {
    // Wait for initial connection
    await Future.delayed(const Duration(seconds: 2));
  }

  // ============================================
  // CLEANUP
  // ============================================

  Future<void> dispose() async {
    await db.disconnect();
    await db.close();
    _initialized = false;
    debugPrint('🔌 PowerSync disconnected');
  }
}
