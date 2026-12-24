import 'package:flutter/material.dart';

/// Lista de tratamientos frecuentes para agilizar el agendamiento con un toque.
const List<String> kCommonTreatments = [
  'Consulta general',
  'Limpieza dental',
  'Resina / Caries',
  'Control de ortodoncia',
  'Endodoncia',
  'Extracción',
  'Blanqueamiento',
  'Prótesis / Corona',
];

/// Posibles estados de una cita odontológica.
enum AppointmentStatus {
  pending,
  reminderSent,
  confirmed,
  completed,
  cancelled,
  noShow,
}

/// Extensión que añade texto en español, ícono y colores a cada [AppointmentStatus].
/// En Dart, las `extension` permiten agregar utilidades a tipos existentes sin ensuciar el modelo.
extension AppointmentStatusX on AppointmentStatus {
  String get label {
    switch (this) {
      case AppointmentStatus.pending:
        return 'Pendiente';
      case AppointmentStatus.reminderSent:
        return 'Recordatorio enviado';
      case AppointmentStatus.confirmed:
        return 'Confirmada';
      case AppointmentStatus.completed:
        return 'Completada';
      case AppointmentStatus.cancelled:
        return 'Cancelada';
      case AppointmentStatus.noShow:
        return 'No asistió';
    }
  }

  IconData get icon {
    switch (this) {
      case AppointmentStatus.pending:
        return Icons.schedule_rounded;
      case AppointmentStatus.reminderSent:
        return Icons.mark_chat_read_rounded;
      case AppointmentStatus.confirmed:
        return Icons.check_circle_rounded;
      case AppointmentStatus.completed:
        return Icons.task_alt_rounded;
      case AppointmentStatus.cancelled:
        return Icons.cancel_rounded;
      case AppointmentStatus.noShow:
        return Icons.person_off_rounded;
    }
  }

  Color get color {
    switch (this) {
      case AppointmentStatus.pending:
        return const Color(0xFFB45309); // Ámbar oscuro
      case AppointmentStatus.reminderSent:
        return const Color(0xFF0369A1); // Azul informativo
      case AppointmentStatus.confirmed:
        return const Color(0xFF15803D); // Verde confirmación
      case AppointmentStatus.completed:
        return const Color(0xFF0D7C7B); // Teal consultorio
      case AppointmentStatus.cancelled:
        return const Color(0xFF64748B); // Gris pizarra
      case AppointmentStatus.noShow:
        return const Color(0xFFB91C1C); // Rojo alerta
    }
  }

  Color get backgroundColor {
    switch (this) {
      case AppointmentStatus.pending:
        return const Color(0xFFFEF3C7);
      case AppointmentStatus.reminderSent:
        return const Color(0xFFE0F2FE);
      case AppointmentStatus.confirmed:
        return const Color(0xFFDCFCE7);
      case AppointmentStatus.completed:
        return const Color(0xFFCCFBF1);
      case AppointmentStatus.cancelled:
        return const Color(0xFFF1F5F9);
      case AppointmentStatus.noShow:
        return const Color(0xFFFEE2E2);
    }
  }

  bool get isActiveForSchedule =>
      this != AppointmentStatus.cancelled && this != AppointmentStatus.noShow;
}

/// Modelo que representa una cita en la agenda del consultorio.
class Appointment {
  const Appointment({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.patientPhone,
    required this.startTime,
    this.durationMinutes = 45,
    required this.treatment,
    this.estimatedCost = 0,
    this.notes = '',
    this.status = AppointmentStatus.pending,
    this.reminderSentAt,
    this.doctorId = '',
    this.doctorName = '',
    this.whatsappMessageId,
    this.confirmedViaWhatsAppAt,
  });

  final String id;
  final String patientId;
  final String patientName;
  final String patientPhone;
  final DateTime startTime;
  final int durationMinutes;
  final String treatment;
  final double estimatedCost;
  final String notes;
  final AppointmentStatus status;
  final DateTime? reminderSentAt;
  final String doctorId;
  final String doctorName;
  final String? whatsappMessageId;
  final DateTime? confirmedViaWhatsAppAt;

  /// Hora calculada de finalización sumando la duración en minutos.
  DateTime get endTime => startTime.add(Duration(minutes: durationMinutes));

  /// Verifica si esta cita se cruza en horario con [other].
  /// Las citas canceladas o de inasistencia no bloquean el horario.
  bool overlapsWith(Appointment other) {
    if (!status.isActiveForSchedule || !other.status.isActiveForSchedule) {
      return false;
    }
    return startTime.isBefore(other.endTime) &&
        endTime.isAfter(other.startTime);
  }

  /// Verifica choque de horario considerando el odontólogo asignado.
  /// Si ambos tienen un odontólogo diferente, pueden atender en paralelo sin conflicto.
  bool conflictsWith(Appointment other) {
    if (doctorId.isNotEmpty &&
        other.doctorId.isNotEmpty &&
        doctorId != other.doctorId) {
      return false;
    }
    return overlapsWith(other);
  }

  Appointment copyWith({
    String? id,
    String? patientId,
    String? patientName,
    String? patientPhone,
    DateTime? startTime,
    int? durationMinutes,
    String? treatment,
    double? estimatedCost,
    String? notes,
    AppointmentStatus? status,
    DateTime? reminderSentAt,
    bool clearReminderSentAt = false,
    String? doctorId,
    String? doctorName,
    String? whatsappMessageId,
    DateTime? confirmedViaWhatsAppAt,
  }) {
    return Appointment(
      id: id ?? this.id,
      patientId: patientId ?? this.patientId,
      patientName: patientName ?? this.patientName,
      patientPhone: patientPhone ?? this.patientPhone,
      startTime: startTime ?? this.startTime,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      treatment: treatment ?? this.treatment,
      estimatedCost: estimatedCost ?? this.estimatedCost,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      reminderSentAt:
          clearReminderSentAt ? null : (reminderSentAt ?? this.reminderSentAt),
      doctorId: doctorId ?? this.doctorId,
      doctorName: doctorName ?? this.doctorName,
      whatsappMessageId: whatsappMessageId ?? this.whatsappMessageId,
      confirmedViaWhatsAppAt:
          confirmedViaWhatsAppAt ?? this.confirmedViaWhatsAppAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'patientId': patientId,
      'patientName': patientName,
      'patientPhone': patientPhone,
      'startTime': startTime.toIso8601String(),
      'durationMinutes': durationMinutes,
      'treatment': treatment,
      'estimatedCost': estimatedCost,
      'notes': notes,
      'status': status.name,
      'reminderSentAt': reminderSentAt?.toIso8601String(),
      'doctorId': doctorId,
      'doctorName': doctorName,
      'whatsappMessageId': whatsappMessageId,
      'confirmedViaWhatsAppAt': confirmedViaWhatsAppAt?.toIso8601String(),
    };
  }

  factory Appointment.fromJson(Map<String, dynamic> json) {
    final statusName = json['status'] as String?;
    final parsedStatus = AppointmentStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => AppointmentStatus.pending,
    );
    return Appointment(
      id: json['id'] as String? ?? '',
      patientId: json['patientId'] as String? ?? '',
      patientName: json['patientName'] as String? ?? '',
      patientPhone: json['patientPhone'] as String? ?? '',
      startTime: DateTime.tryParse(json['startTime'] as String? ?? '') ??
          DateTime.now(),
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 45,
      treatment: json['treatment'] as String? ?? 'Consulta general',
      estimatedCost: (json['estimatedCost'] as num?)?.toDouble() ?? 0,
      notes: json['notes'] as String? ?? '',
      status: parsedStatus,
      reminderSentAt: json['reminderSentAt'] != null
          ? DateTime.tryParse(json['reminderSentAt'] as String)
          : null,
      doctorId: json['doctorId'] as String? ?? '',
      doctorName: json['doctorName'] as String? ?? '',
      whatsappMessageId: json['whatsappMessageId'] as String?,
      confirmedViaWhatsAppAt: json['confirmedViaWhatsAppAt'] != null
          ? DateTime.tryParse(json['confirmedViaWhatsAppAt'] as String)
          : null,
    );
  }

  /// Convierte la cita al formato `snake_case` de PostgreSQL en Supabase.
  Map<String, dynamic> toSupabaseRow(String clinicId) {
    return {
      'id': id,
      'clinic_id': clinicId,
      'patient_id': patientId,
      'patient_name': patientName,
      'patient_phone': patientPhone,
      'doctor_id': doctorId.isNotEmpty ? doctorId : null,
      'doctor_name': doctorName,
      'start_time': startTime.toUtc().toIso8601String(),
      'duration_minutes': durationMinutes,
      'treatment': treatment,
      'estimated_cost': estimatedCost,
      'notes': notes,
      'status': status.name,
      'reminder_sent_at': reminderSentAt?.toUtc().toIso8601String(),
      'whatsapp_message_id': whatsappMessageId,
      'confirmed_via_whatsapp_at':
          confirmedViaWhatsAppAt?.toUtc().toIso8601String(),
    };
  }

  factory Appointment.fromSupabaseRow(Map<String, dynamic> row) {
    final statusName = row['status'] as String?;
    final parsedStatus = AppointmentStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => AppointmentStatus.pending,
    );
    return Appointment(
      id: row['id'] as String? ?? '',
      patientId: row['patient_id'] as String? ?? '',
      patientName: row['patient_name'] as String? ?? '',
      patientPhone: row['patient_phone'] as String? ?? '',
      doctorId: row['doctor_id'] as String? ?? '',
      doctorName: row['doctor_name'] as String? ?? '',
      startTime: DateTime.tryParse(row['start_time'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
      durationMinutes: (row['duration_minutes'] as num?)?.toInt() ?? 45,
      treatment: row['treatment'] as String? ?? 'Consulta general',
      estimatedCost: (row['estimated_cost'] as num?)?.toDouble() ?? 0,
      notes: row['notes'] as String? ?? '',
      status: parsedStatus,
      reminderSentAt: row['reminder_sent_at'] != null
          ? DateTime.tryParse(row['reminder_sent_at'] as String)?.toLocal()
          : null,
      whatsappMessageId: row['whatsapp_message_id'] as String?,
      confirmedViaWhatsAppAt: row['confirmed_via_whatsapp_at'] != null
          ? DateTime.tryParse(row['confirmed_via_whatsapp_at'] as String)
              ?.toLocal()
          : null,
    );
  }
}
