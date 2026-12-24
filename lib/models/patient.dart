/// Modelo de datos que representa a un paciente del consultorio.
///
/// En Flutter/Dart es buena práctica usar clases inmutables (`final`):
/// cuando queremos cambiar un dato, creamos una copia nueva con [copyWith]
/// en lugar de modificar el objeto original directamente.
class Patient {
  const Patient({
    required this.id,
    required this.fullName,
    required this.phone,
    this.documentId = '',
    this.allergies = '',
    this.notes = '',
    required this.createdAt,
  });

  final String id;
  final String fullName;
  final String phone;
  final String documentId;
  final String allergies;
  final String notes;
  final DateTime createdAt;

  /// Devuelve hasta 2 letras en mayúscula para el avatar circular (ej: "María Pérez" -> "MP").
  String get initials {
    final parts = fullName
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

  bool get hasAllergies => allergies.trim().isNotEmpty;

  Patient copyWith({
    String? id,
    String? fullName,
    String? phone,
    String? documentId,
    String? allergies,
    String? notes,
    DateTime? createdAt,
  }) {
    return Patient(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      documentId: documentId ?? this.documentId,
      allergies: allergies ?? this.allergies,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Convierte el paciente a un mapa JSON para guardarlo localmente o en la nube (Firebase/Supabase).
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fullName': fullName,
      'phone': phone,
      'documentId': documentId,
      'allergies': allergies,
      'notes': notes,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  /// Reconstruye un [Patient] desde un mapa JSON leído del almacenamiento.
  factory Patient.fromJson(Map<String, dynamic> json) {
    return Patient(
      id: json['id'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      documentId: json['documentId'] as String? ?? '',
      allergies: json['allergies'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  /// Convierte el paciente al formato `snake_case` de PostgreSQL en Supabase.
  Map<String, dynamic> toSupabaseRow(String clinicId, {String? createdBy}) {
    return {
      'id': id,
      'clinic_id': clinicId,
      'full_name': fullName,
      'phone': phone,
      'document_id': documentId,
      'allergies': allergies,
      'notes': notes,
      'created_by': ?createdBy,
      'created_at': createdAt.toUtc().toIso8601String(),
    };
  }

  factory Patient.fromSupabaseRow(Map<String, dynamic> row) {
    return Patient(
      id: row['id'] as String? ?? '',
      fullName: row['full_name'] as String? ?? '',
      phone: row['phone'] as String? ?? '',
      documentId: row['document_id'] as String? ?? '',
      allergies: row['allergies'] as String? ?? '',
      notes: row['notes'] as String? ?? '',
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
    );
  }
}
