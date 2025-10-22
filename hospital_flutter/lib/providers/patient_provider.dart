// providers/patient_provider.dart

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:powersync/powersync.dart';
import '../models/patient.dart';
import '../services/powersync_service.dart';

class PatientProvider with ChangeNotifier {
  final PowerSyncService _powerSync = PowerSyncService.instance;

  List<Patient> _patients = [];
  SyncStatus? _syncStatus;
  bool _isInitializing = true;
  String? _errorMessage;

  StreamSubscription<List<Patient>>? _patientsSubscription;
  StreamSubscription<SyncStatus>? _statusSubscription;

  // Getters
  List<Patient> get patients => _patients;
  bool get isInitializing => _isInitializing;
  bool get isConnected => _syncStatus?.connected ?? false;
  bool get isSyncing =>
      (_syncStatus?.downloading ?? false) || (_syncStatus?.uploading ?? false);

  // --- CORRECT FIX FOR POWERSYNC ^1.6.0 ---
  // The SyncStatus object in this version uses a boolean 'uploading' flag.
  // We rename the getter to 'hasPendingUploads' to be more descriptive.
  bool get hasPendingUploads => _syncStatus?.uploading ?? false;

  String? get errorMessage => _errorMessage;
  SyncStatus? get syncStatus => _syncStatus;

  // ============================================
  // INITIALIZATION
  // ============================================

  Future<void> initialize() async {
    try {
      debugPrint('🚀 Initializing PatientProvider...');

      // Initialize PowerSync
      await _powerSync.initialize();

      // ✅ Watch patients - Auto-updates from PowerSync!
      _patientsSubscription = _powerSync.watchPatients().listen(
        (patients) {
          _patients = patients;
          notifyListeners();
          debugPrint('📊 Patients updated: ${patients.length}');
        },
        onError: (error) {
          _errorMessage = error.toString();
          notifyListeners();
          debugPrint('❌ Patients stream error: $error');
        },
      );

      // ✅ Watch sync status
      _statusSubscription = _powerSync.watchStatus().listen(
        (status) {
          _syncStatus = status;
          notifyListeners();

          if (status.connected) {
            debugPrint('✅ Connected to PowerSync Cloud');
          } else {
            debugPrint('📴 Offline mode');
          }
        },
        onError: (error) {
          debugPrint('❌ Status stream error: $error');
        },
      );

      // Wait for initial sync
      await _powerSync.waitForSync();

      _isInitializing = false;
      _errorMessage = null;
      notifyListeners();

      debugPrint('✅ PatientProvider ready');
    } catch (e) {
      _errorMessage = 'Initialization failed: $e';
      _isInitializing = false;
      notifyListeners();
      debugPrint('❌ Initialization error: $e');
    }
  }

  // ============================================
  // CRUD OPERATIONS
  // ============================================

  // Create patient
  Future<bool> createPatient(Patient patient) async {
    if (!patient.isValid()) {
      _errorMessage = 'Invalid patient data';
      notifyListeners();
      return false;
    }

    try {
      // Write to local PowerSync DB
      await _powerSync.createPatient(patient);

      _errorMessage = null;
      notifyListeners();

      debugPrint('✅ Patient created: ${patient.name}');
      return true;
    } catch (e) {
      _errorMessage = 'Failed to create patient: $e';
      notifyListeners();
      debugPrint('❌ Create error: $e');
      return false;
    }
  }

  // Update patient
  Future<bool> updatePatient(Patient patient) async {
    if (!patient.isValid()) {
      _errorMessage = 'Invalid patient data';
      notifyListeners();
      return false;
    }

    try {
      await _powerSync.updatePatient(patient);

      _errorMessage = null;
      notifyListeners();

      debugPrint('✅ Patient updated: ${patient.name}');
      return true;
    } catch (e) {
      _errorMessage = 'Failed to update patient: $e';
      notifyListeners();
      debugPrint('❌ Update error: $e');
      return false;
    }
  }

  // Delete patient
  Future<bool> deletePatient(String id) async {
    try {
      await _powerSync.deletePatient(id);

      _errorMessage = null;
      notifyListeners();

      debugPrint('✅ Patient deleted: $id');
      return true;
    } catch (e) {
      _errorMessage = 'Failed to delete patient: $e';
      notifyListeners();
      debugPrint('❌ Delete error: $e');
      return false;
    }
  }

  // Get single patient
  Future<Patient?> getPatient(String id) async {
    try {
      return await _powerSync.getPatient(id);
    } catch (e) {
      debugPrint('❌ Get patient error: $e');
      return null;
    }
  }

  // ============================================
  // SEARCH & FILTER
  // ============================================

  // Search patients (in-memory)
  List<Patient> searchPatients(String query) {
    if (query.isEmpty) return _patients;

    final lowercaseQuery = query.toLowerCase();
    return _patients.where((patient) {
      return patient.name.toLowerCase().contains(lowercaseQuery) ||
          patient.contact.contains(query) ||
          patient.address.toLowerCase().contains(lowercaseQuery);
    }).toList();
  }

  // ============================================
  // CLEANUP
  // ============================================

  @override
  void dispose() {
    _patientsSubscription?.cancel();
    _statusSubscription?.cancel();
    super.dispose();
    debugPrint('🔌 PatientProvider disposed');
  }
}
