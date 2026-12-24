import 'package:flutter/material.dart';

/// Rol de un integrante dentro del consultorio compartido.
enum ClinicRole {
  owner,
  dentist,
  assistant,
}

extension ClinicRoleX on ClinicRole {
  String get label {
    switch (this) {
      case ClinicRole.owner:
        return 'Titular';
      case ClinicRole.dentist:
        return 'Odontólogo/a';
      case ClinicRole.assistant:
        return 'Asistente';
    }
  }
}

/// Paleta de colores distinguibles para identificar rápidamente cada odontólogo en la agenda.
const List<int> kDoctorPaletteColors = [
  0xFF0D7C7B, // Teal clínico
  0xFF4F46E5, // Índigo
  0xFFEA580C, // Naranja cálido
  0xFF7C3AED, // Violeta
  0xFF0284C7, // Azul cielo
  0xFFBE185D, // Frambuesa
];

/// Representa a un odontólogo o miembro del equipo que comparte el consultorio.
class ClinicMember {
  const ClinicMember({
    required this.id,
    this.clinicId = 'local-clinic',
    this.userId,
    required this.displayName,
    this.role = ClinicRole.dentist,
    this.colorValue = 0xFF0D7C7B,
    this.isActive = true,
  });

  final String id;
  final String clinicId;
  final String? userId;
  final String displayName;
  final ClinicRole role;
  final int colorValue;
  final bool isActive;

  Color get color => Color(colorValue);

  String get initials {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
        .toUpperCase();
  }

  ClinicMember copyWith({
    String? id,
    String? clinicId,
    String? userId,
    String? displayName,
    ClinicRole? role,
    int? colorValue,
    bool? isActive,
  }) {
    return ClinicMember(
      id: id ?? this.id,
      clinicId: clinicId ?? this.clinicId,
      userId: userId ?? this.userId,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      colorValue: colorValue ?? this.colorValue,
      isActive: isActive ?? this.isActive,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'clinicId': clinicId,
      'userId': userId,
      'displayName': displayName,
      'role': role.name,
      'colorValue': colorValue,
      'isActive': isActive,
    };
  }

  factory ClinicMember.fromJson(Map<String, dynamic> json) {
    final roleName = json['role'] as String?;
    final parsedRole = ClinicRole.values.firstWhere(
      (r) => r.name == roleName,
      orElse: () => ClinicRole.dentist,
    );
    return ClinicMember(
      id: json['id'] as String? ?? '',
      clinicId: json['clinicId'] as String? ?? 'local-clinic',
      userId: json['userId'] as String?,
      displayName: json['displayName'] as String? ?? '',
      role: parsedRole,
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF0D7C7B,
      isActive: json['isActive'] as bool? ?? true,
    );
  }

  /// Convierte al formato snake_case de PostgreSQL / Supabase.
  Map<String, dynamic> toSupabaseRow(String targetClinicId) {
    return {
      'id': id,
      'clinic_id': targetClinicId,
      if (userId != null) 'user_id': userId,
      'display_name': displayName,
      'role': role.name,
      'color_value': colorValue,
      'is_active': isActive,
    };
  }

  factory ClinicMember.fromSupabaseRow(Map<String, dynamic> row) {
    final roleName = row['role'] as String?;
    final parsedRole = ClinicRole.values.firstWhere(
      (r) => r.name == roleName,
      orElse: () => ClinicRole.dentist,
    );
    return ClinicMember(
      id: row['id'] as String? ?? '',
      clinicId: row['clinic_id'] as String? ?? '',
      userId: row['user_id'] as String?,
      displayName: row['display_name'] as String? ?? '',
      role: parsedRole,
      colorValue: (row['color_value'] as num?)?.toInt() ?? 0xFF0D7C7B,
      isActive: row['is_active'] as bool? ?? true,
    );
  }
}
