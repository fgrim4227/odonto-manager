/// Configuración personalizable del consultorio, plantilla de WhatsApp
/// y parámetros de sincronización / automatización en la nube.
class ClinicSettings {
  const ClinicSettings({
    this.clinicId = 'local-clinic',
    this.clinicName = defaultClinicName,
    this.doctorName = defaultDoctorName,
    this.defaultCountryCode = defaultCountry,
    this.reminderTemplate = defaultTemplate,
    this.inviteCode = '',
    this.whatsappAutomationEnabled = false,
    this.whatsappHoursBefore = 24,
    this.whatsappTemplateName = 'cita_recordatorio',
  });

  static const String defaultClinicName = 'Consultorio Odontológico';
  static const String defaultDoctorName = 'Dra.';
  static const String defaultCountry = '58';
  static const String defaultTemplate =
      'Hola {paciente}, te escribimos de {consultorio} para confirmar tu cita '
      'de *{tratamiento}* el día *{fecha}* a las *{hora}*. '
      '¿Nos confirmas tu asistencia respondiendo SÍ o NO? ¡Gracias!';

  final String clinicId;
  final String clinicName;
  final String doctorName;
  final String defaultCountryCode;
  final String reminderTemplate;
  final String inviteCode;
  final bool whatsappAutomationEnabled;
  final int whatsappHoursBefore;
  final String whatsappTemplateName;

  ClinicSettings copyWith({
    String? clinicId,
    String? clinicName,
    String? doctorName,
    String? defaultCountryCode,
    String? reminderTemplate,
    String? inviteCode,
    bool? whatsappAutomationEnabled,
    int? whatsappHoursBefore,
    String? whatsappTemplateName,
  }) {
    return ClinicSettings(
      clinicId: clinicId ?? this.clinicId,
      clinicName: clinicName ?? this.clinicName,
      doctorName: doctorName ?? this.doctorName,
      defaultCountryCode: defaultCountryCode ?? this.defaultCountryCode,
      reminderTemplate: reminderTemplate ?? this.reminderTemplate,
      inviteCode: inviteCode ?? this.inviteCode,
      whatsappAutomationEnabled:
          whatsappAutomationEnabled ?? this.whatsappAutomationEnabled,
      whatsappHoursBefore: whatsappHoursBefore ?? this.whatsappHoursBefore,
      whatsappTemplateName: whatsappTemplateName ?? this.whatsappTemplateName,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'clinicId': clinicId,
      'clinicName': clinicName,
      'doctorName': doctorName,
      'defaultCountryCode': defaultCountryCode,
      'reminderTemplate': reminderTemplate,
      'inviteCode': inviteCode,
      'whatsappAutomationEnabled': whatsappAutomationEnabled,
      'whatsappHoursBefore': whatsappHoursBefore,
      'whatsappTemplateName': whatsappTemplateName,
    };
  }

  factory ClinicSettings.fromJson(Map<String, dynamic> json) {
    return ClinicSettings(
      clinicId: json['clinicId'] as String? ?? 'local-clinic',
      clinicName: json['clinicName'] as String? ?? defaultClinicName,
      doctorName: json['doctorName'] as String? ?? defaultDoctorName,
      defaultCountryCode: json['defaultCountryCode'] as String? ?? defaultCountry,
      reminderTemplate: json['reminderTemplate'] as String? ?? defaultTemplate,
      inviteCode: json['inviteCode'] as String? ?? '',
      whatsappAutomationEnabled:
          json['whatsappAutomationEnabled'] as bool? ?? false,
      whatsappHoursBefore:
          (json['whatsappHoursBefore'] as num?)?.toInt() ?? 24,
      whatsappTemplateName:
          json['whatsappTemplateName'] as String? ?? 'cita_recordatorio',
    );
  }

  /// Campos actualizables en la tabla `clinics` de Supabase.
  Map<String, dynamic> toSupabaseUpdate() {
    return {
      'name': clinicName,
      'default_country_code': defaultCountryCode,
      'reminder_template': reminderTemplate,
      'whatsapp_automation_enabled': whatsappAutomationEnabled,
      'whatsapp_hours_before': whatsappHoursBefore,
      'whatsapp_template_name': whatsappTemplateName,
    };
  }

  factory ClinicSettings.fromSupabaseRow(Map<String, dynamic> row) {
    return ClinicSettings(
      clinicId: row['id'] as String? ?? '',
      clinicName: row['name'] as String? ?? defaultClinicName,
      doctorName: defaultDoctorName,
      defaultCountryCode:
          row['default_country_code'] as String? ?? defaultCountry,
      reminderTemplate: row['reminder_template'] as String? ?? defaultTemplate,
      inviteCode: row['invite_code'] as String? ?? '',
      whatsappAutomationEnabled:
          row['whatsapp_automation_enabled'] as bool? ?? false,
      whatsappHoursBefore:
          (row['whatsapp_hours_before'] as num?)?.toInt() ?? 24,
      whatsappTemplateName:
          row['whatsapp_template_name'] as String? ?? 'cita_recordatorio',
    );
  }
}
