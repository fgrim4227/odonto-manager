import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/appointment.dart';
import '../models/clinic_settings.dart';

/// Resultado de un envío automático mediante la API Cloud de WhatsApp Business
/// ejecutada en una Supabase Edge Function.
class WhatsAppApiResult {
  const WhatsAppApiResult({
    required this.success,
    required this.message,
    this.messageId,
  });

  final bool success;
  final String message;
  final String? messageId;
}

/// Servicio encargado de preparar y abrir recordatorios de cita por WhatsApp.
///
/// **Fase 1 (actual):** Genera un enlace oficial `https://wa.me/...` con el
/// mensaje listo para que la doctora solo presione "Enviar" (100% gratis).
///
/// **Fase 2 (futura):** Aquí mismo podremos añadir una función que envíe
/// el mensaje automáticamente usando la API Cloud de WhatsApp Business
/// desde un servidor seguro (Firebase Cloud Functions / Supabase Edge Function).
class WhatsAppService {
  const WhatsAppService();

  /// Normaliza un número telefónico al formato internacional solo con dígitos.
  /// Ejemplos con `defaultCountryCode = '58'` (Venezuela):
  /// - `'0414-1234567'` -> `'584141234567'`
  /// - `'+58 412 555 6677'` -> `'584125556677'`
  /// - `'4241112233'` -> `'584241112233'`
  /// - `'+1 (305) 555-0199'` -> `'13055550199'`
  static String normalizePhone(
    String rawPhone, {
    String defaultCountryCode = ClinicSettings.defaultCountry,
  }) {
    final trimmed = rawPhone.trim();
    final hasPlus = trimmed.startsWith('+');
    var digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    final country = defaultCountryCode.replaceAll(RegExp(r'[^0-9]'), '');

    if (digits.isEmpty) return '';

    // Si el usuario escribió "+" explícito, respetamos el código internacional tal cual.
    if (hasPlus) {
      return digits;
    }

    // Número local con cero inicial (ej: 04141234567 -> 4141234567 -> 584141234567).
    if (digits.startsWith('0')) {
      digits = digits.substring(1);
      return '$country$digits';
    }

    // Número local de 10 dígitos sin código de país (ej: 4241112233 -> 584241112233).
    if (digits.length == 10 && country.isNotEmpty) {
      return '$country$digits';
    }

    return digits;
  }

  /// Reemplaza las variables de la plantilla de recordatorio con los datos reales de la cita.
  static String buildReminderMessage({
    required Appointment appointment,
    required ClinicSettings settings,
  }) {
    final dateText =
        DateFormat("EEEE d 'de' MMMM", 'es_ES').format(appointment.startTime);
    final timeText = DateFormat('h:mm a', 'es_ES').format(appointment.startTime);

    final firstName = appointment.patientName.trim().split(RegExp(r'\s+')).first;
    final displayName =
        firstName.isNotEmpty ? firstName : appointment.patientName.trim();

    return settings.reminderTemplate
        .replaceAll('{paciente}', displayName)
        .replaceAll('{tratamiento}', appointment.treatment)
        .replaceAll('{fecha}', dateText)
        .replaceAll('{hora}', timeText)
        .replaceAll('{consultorio}', settings.clinicName);
  }

  /// Construye el enlace oficial de WhatsApp `wa.me` con el mensaje codificado.
  static Uri buildWhatsAppUri({
    required String phone,
    required String message,
    String defaultCountryCode = ClinicSettings.defaultCountry,
  }) {
    final normalized = normalizePhone(
      phone,
      defaultCountryCode: defaultCountryCode,
    );
    return Uri.https(
      'wa.me',
      '/$normalized',
      message.isNotEmpty ? {'text': message} : null,
    );
  }

  /// Abre el chat de WhatsApp con el mensaje de confirmación ya redactado.
  Future<bool> openReminderChat({
    required Appointment appointment,
    required ClinicSettings settings,
  }) async {
    final message = buildReminderMessage(
      appointment: appointment,
      settings: settings,
    );
    return openDirectChat(
      phone: appointment.patientPhone,
      defaultCountryCode: settings.defaultCountryCode,
      message: message,
    );
  }

  /// Abre un chat directo de WhatsApp con cualquier paciente.
  Future<bool> openDirectChat({
    required String phone,
    required String defaultCountryCode,
    String message = '',
  }) async {
    final normalized = normalizePhone(
      phone,
      defaultCountryCode: defaultCountryCode,
    );
    if (normalized.isEmpty) return false;

    final uri = Uri.https(
      'wa.me',
      '/$normalized',
      message.isNotEmpty ? {'text': message} : null,
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
