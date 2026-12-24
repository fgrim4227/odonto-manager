import 'dart:async';
import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/appointment.dart';
import '../models/clinic_member.dart';
import '../models/clinic_settings.dart';
import '../models/patient.dart';
import '../models/payment.dart';
import '../services/whatsapp_service.dart';
import 'clinic_repository.dart';

/// Implementación en la nube de [ClinicRepository] conectada a Supabase.
///
/// Características:
/// - **Multi-odontólogo compartido:** todos los registros llevan `clinic_id`
///   y están protegidos por políticas RLS en PostgreSQL.
/// - **Sincronización en tiempo real:** escucha cambios en `patients`,
///   `appointments`, `payments`, `clinic_members` y `clinics` mediante WebSockets.
/// - **Capturas en Storage privado:** sube las fotos a `payment-receipts`
///   y genera URLs firmadas temporales para mostrarlas de forma segura.
/// - **Automatización WhatsApp:** invoca la Edge Function `send-whatsapp-reminders`.
class SupabaseClinicRepository implements ClinicRepository {
  SupabaseClinicRepository({
    required this.client,
    required this.clinicId,
    this.currentUserId,
  }) {
    _subscribeRealtime();
  }

  static const String receiptsBucket = 'payment-receipts';

  final SupabaseClient client;
  final String clinicId;
  final String? currentUserId;

  final _remoteChangeController = StreamController<void>.broadcast();
  RealtimeChannel? _channel;

  @override
  bool get isCloud => true;

  @override
  Stream<void>? get onRemoteChange => _remoteChangeController.stream;

  void _emitChange() {
    if (!_remoteChangeController.isClosed) {
      _remoteChangeController.add(null);
    }
  }

  void _subscribeRealtime() {
    final filter = PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'clinic_id',
      value: clinicId,
    );
    final clinicFilter = PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'id',
      value: clinicId,
    );

    _channel = client
        .channel('clinic_sync_$clinicId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'patients',
          filter: filter,
          callback: (_) => _emitChange(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'appointments',
          filter: filter,
          callback: (_) => _emitChange(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'payments',
          filter: filter,
          callback: (_) => _emitChange(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'clinic_members',
          filter: filter,
          callback: (_) => _emitChange(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'clinics',
          filter: clinicFilter,
          callback: (_) => _emitChange(),
        )
        .subscribe();
  }

  // ---------------------------------------------------------------------------
  // MIEMBROS (ODONTÓLOGOS)
  // ---------------------------------------------------------------------------

  @override
  Future<List<ClinicMember>> loadMembers() async {
    final rows = await client
        .from('clinic_members')
        .select()
        .eq('clinic_id', clinicId)
        .order('created_at', ascending: true);
    return (rows as List<dynamic>)
        .map((r) => ClinicMember.fromSupabaseRow(r as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> saveMembers(List<ClinicMember> members) async {
    for (final member in members) {
      await upsertMember(member);
    }
  }

  @override
  Future<void> upsertMember(ClinicMember member) async {
    await client
        .from('clinic_members')
        .upsert(member.toSupabaseRow(clinicId));
  }

  @override
  Future<void> deleteMember(String memberId) async {
    await client
        .from('clinic_members')
        .delete()
        .eq('id', memberId)
        .eq('clinic_id', clinicId);
  }

  // ---------------------------------------------------------------------------
  // PACIENTES
  // ---------------------------------------------------------------------------

  @override
  Future<List<Patient>> loadPatients() async {
    final rows = await client
        .from('patients')
        .select()
        .eq('clinic_id', clinicId)
        .order('full_name', ascending: true);
    return (rows as List<dynamic>)
        .map((r) => Patient.fromSupabaseRow(r as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> savePatients(List<Patient> patients) async {
    if (patients.isEmpty) return;
    await client.from('patients').upsert(
          patients
              .map((p) => p.toSupabaseRow(clinicId, createdBy: currentUserId))
              .toList(),
        );
  }

  @override
  Future<void> upsertPatient(Patient patient) async {
    await client
        .from('patients')
        .upsert(patient.toSupabaseRow(clinicId, createdBy: currentUserId));
  }

  @override
  Future<void> deletePatient(String patientId) async {
    await client
        .from('patients')
        .delete()
        .eq('id', patientId)
        .eq('clinic_id', clinicId);
  }

  // ---------------------------------------------------------------------------
  // CITAS
  // ---------------------------------------------------------------------------

  @override
  Future<List<Appointment>> loadAppointments() async {
    final rows = await client
        .from('appointments')
        .select()
        .eq('clinic_id', clinicId)
        .order('start_time', ascending: true);
    return (rows as List<dynamic>)
        .map((r) => Appointment.fromSupabaseRow(r as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> saveAppointments(List<Appointment> appointments) async {
    if (appointments.isEmpty) return;
    await client.from('appointments').upsert(
          appointments.map((a) => a.toSupabaseRow(clinicId)).toList(),
        );
  }

  @override
  Future<void> upsertAppointment(Appointment appointment) async {
    await client
        .from('appointments')
        .upsert(appointment.toSupabaseRow(clinicId));
  }

  @override
  Future<void> deleteAppointment(String appointmentId) async {
    await client
        .from('appointments')
        .delete()
        .eq('id', appointmentId)
        .eq('clinic_id', clinicId);
  }

  // ---------------------------------------------------------------------------
  // PAGOS Y CAPTURAS EN STORAGE
  // ---------------------------------------------------------------------------

  @override
  Future<List<Payment>> loadPayments() async {
    final rows = await client
        .from('payments')
        .select()
        .eq('clinic_id', clinicId)
        .order('paid_at', ascending: false);

    final rawList = (rows as List<dynamic>).cast<Map<String, dynamic>>();
    final paths = rawList
        .map((r) => r['receipt_storage_path'] as String?)
        .where((p) => p != null && p.trim().isNotEmpty)
        .cast<String>()
        .toList();

    final signedByPath = <String, String>{};
    if (paths.isNotEmpty) {
      try {
        final results = await client.storage
            .from(receiptsBucket)
            .createSignedUrlsResult(paths, 60 * 60);
        for (final entry in results) {
          switch (entry) {
            case SignedUrlSuccess(:final path, :final signedUrl):
              if (signedUrl.isNotEmpty) {
                signedByPath[path] = signedUrl;
              }
            case SignedUrlFailure():
              break;
          }
        }
      } catch (_) {
        // Si un archivo ya no existe en Storage, cargamos los pagos igual.
      }
    }

    return rawList.map((row) {
      final path = row['receipt_storage_path'] as String?;
      return Payment.fromSupabaseRow(
        row,
        signedUrl: path != null ? signedByPath[path] : null,
      );
    }).toList();
  }

  @override
  Future<void> savePayments(List<Payment> payments) async {
    for (final payment in payments) {
      await upsertPayment(payment);
    }
  }

  @override
  Future<Payment> upsertPayment(Payment payment) async {
    var updated = payment;

    if (payment.receiptImageBase64 != null &&
        payment.receiptImageBase64!.trim().isNotEmpty &&
        (payment.receiptStoragePath == null ||
            payment.receiptStoragePath!.trim().isEmpty)) {
      final bytes = base64Decode(payment.receiptImageBase64!);
      final storagePath = '$clinicId/${payment.id}.jpg';
      await client.storage.from(receiptsBucket).uploadBinary(
            storagePath,
            bytes,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: true,
            ),
          );
      String? signedUrl;
      try {
        signedUrl = await client.storage
            .from(receiptsBucket)
            .createSignedUrl(storagePath, 60 * 60);
      } catch (_) {
        signedUrl = null;
      }
      updated = updated.copyWith(
        receiptStoragePath: storagePath,
        receiptUrl: signedUrl,
      );
    }

    await client.from('payments').upsert(updated.toSupabaseRow(clinicId));
    return updated;
  }

  @override
  Future<void> deletePayment(Payment payment) async {
    await client
        .from('payments')
        .delete()
        .eq('id', payment.id)
        .eq('clinic_id', clinicId);
    if (payment.receiptStoragePath != null &&
        payment.receiptStoragePath!.trim().isNotEmpty) {
      try {
        await client.storage
            .from(receiptsBucket)
            .remove([payment.receiptStoragePath!]);
      } catch (_) {
        // Ignoramos si el comprobante ya había sido eliminado.
      }
    }
  }

  // ---------------------------------------------------------------------------
  // CONFIGURACIÓN DEL CONSULTORIO
  // ---------------------------------------------------------------------------

  @override
  Future<ClinicSettings> loadSettings() async {
    final row = await client
        .from('clinics')
        .select()
        .eq('id', clinicId)
        .maybeSingle();
    if (row == null) return ClinicSettings(clinicId: clinicId);
    return ClinicSettings.fromSupabaseRow(row);
  }

  @override
  Future<void> saveSettings(ClinicSettings settings) async {
    await client
        .from('clinics')
        .update(settings.toSupabaseUpdate())
        .eq('id', clinicId);
  }

  @override
  Future<bool> hasInitializedDemo() async => true;

  @override
  Future<void> markInitializedDemo() async {}

  @override
  Future<void> clearAll() async {
    await client.from('payments').delete().eq('clinic_id', clinicId);
    await client.from('appointments').delete().eq('clinic_id', clinicId);
    await client.from('patients').delete().eq('clinic_id', clinicId);
  }

  // ---------------------------------------------------------------------------
  // WHATSAPP BUSINESS CLOUD API (EDGE FUNCTION)
  // ---------------------------------------------------------------------------

  @override
  Future<WhatsAppApiResult?> triggerAutomatedReminder(
    String appointmentId,
  ) async {
    try {
      final response = await client.functions.invoke(
        'send-whatsapp-reminders',
        body: {
          'appointment_id': appointmentId,
          'clinic_id': clinicId,
        },
      );
      final data = response.data;
      if (data is Map<String, dynamic>) {
        final success = data['success'] as bool? ??
            (response.status >= 200 && response.status < 300);
        return WhatsAppApiResult(
          success: success,
          message: data['message'] as String? ??
              (success
                  ? 'Recordatorio enviado automáticamente por WhatsApp.'
                  : 'No se pudo enviar el recordatorio.'),
          messageId: data['message_id'] as String?,
        );
      }
      final ok = response.status >= 200 && response.status < 300;
      return WhatsAppApiResult(
        success: ok,
        message: ok
            ? 'Recordatorio enviado automáticamente por WhatsApp.'
            : 'Error HTTP ${response.status} al invocar WhatsApp API.',
      );
    } on FunctionException catch (e) {
      return WhatsAppApiResult(
        success: false,
        message: 'Error de Edge Function (${e.status}): ${e.details ?? e.reasonPhrase}',
      );
    } catch (e) {
      return WhatsAppApiResult(
        success: false,
        message: 'No se pudo conectar con la Edge Function de WhatsApp: $e',
      );
    }
  }

  @override
  void dispose() {
    if (_channel != null) {
      client.removeChannel(_channel!);
      _channel = null;
    }
    _remoteChangeController.close();
  }
}
