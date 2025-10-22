// models/patient.dart

import 'package:uuid/uuid.dart';

class Patient {
  final String id; // UUID from PostgreSQL/PowerSync
  final String name;
  final int age;
  final String gender;
  final String contact;
  final String address;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Patient({
    String? id,
    required this.name,
    required this.age,
    required this.gender,
    required this.contact,
    required this.address,
    this.createdAt,
    this.updatedAt,
  }) : id = id ?? const Uuid().v4();

  // From PowerSync SQLite row
  factory Patient.fromRow(Map<String, dynamic> row) {
    return Patient(
      id: row['id'] as String,
      name: row['name'] as String? ?? '',
      age: row['age'] as int? ?? 0,
      gender: row['gender'] as String? ?? '',
      contact: row['contact'] as String? ?? '',
      address: row['address'] as String? ?? '',
      createdAt: row['created_at'] != null
          ? DateTime.parse(row['created_at'] as String)
          : null,
      updatedAt: row['updated_at'] != null
          ? DateTime.parse(row['updated_at'] as String)
          : null,
    );
  }

  // To JSON for API upload
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'age': age,
      'gender': gender,
      'contact': contact,
      'address': address,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  // Copy with
  Patient copyWith({
    String? id,
    String? name,
    int? age,
    String? gender,
    String? contact,
    String? address,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Patient(
      id: id ?? this.id,
      name: name ?? this.name,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      contact: contact ?? this.contact,
      address: address ?? this.address,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // Validation
  bool isValid() {
    return name.trim().isNotEmpty &&
        age > 0 &&
        age <= 150 &&
        gender.trim().isNotEmpty &&
        contact.trim().isNotEmpty;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Patient && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Patient(id: $id, name: $name, age: $age)';
}
