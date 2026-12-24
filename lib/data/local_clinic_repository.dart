import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/appointment.dart';
import '../models/clinic_member.dart';
import '../models/clinic_settings.dart';
import '../models/patient.dart';
import '../models/payment.dart';
import '../services/whatsapp_service.dart';
import 'clinic_repository.dart';

/// Excepción legible cuando el almacenamiento local falla (por ejemplo,
/// si el `localStorage` del navegador se llena con muchas capturas grandes).
class StorageQuotaException implements Exception {
  const StorageQuotaException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Implementación local de [ClinicRepository] usando `SharedPreferences`.
///
/// Funciona tanto en Android/iOS como en Web (Chrome usa `localStorage`).
/// Las claves incluyen versión (`dental_v1_...`) para facilitar futuras migraciones.
class LocalClinicRepository implements ClinicRepository {
  static const _membersKey = 'dental_v1_members';
  static const _patientsKey = 'dental_v1_patients';
  static const _appointmentsKey = 'dental_v1_appointments';
  static const _paymentsKey = 'dental_v1_payments';
  static const _settingsKey = 'dental_v1_settings';
  static const _demoSeededKey = 'dental_v1_demo_seeded';

  @override
  bool get isCloud => false;

  @override
  Stream<void>? get onRemoteChange => null;

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<void> _writeString(String key, String value) async {
    try {
      final prefs = await _prefs;
      final ok = await prefs.setString(key, value);
      if (!ok) {
        throw const StorageQuotaException(
          'No se pudo guardar localmente. Si guardaste muchas capturas, '
          'libera espacio o activa la sincronización en la nube.',
        );
      }
    } on StorageQuotaException {
      rethrow;
    } catch (e) {
      throw StorageQuotaException(
        'Error al guardar en el dispositivo (posible límite de espacio '
        'alcanzado en el navegador): $e',
      );
    }
  }

  @override
  Future<List<ClinicMember>> loadMembers() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_membersKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((item) => ClinicMember.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> saveMembers(List<ClinicMember> members) async {
    final encoded = jsonEncode(members.map((m) => m.toJson()).toList());
    await _writeString(_membersKey, encoded);
  }

  @override
  Future<void> upsertMember(ClinicMember member) async {
    final list = await loadMembers();
    final idx = list.indexWhere((m) => m.id == member.id);
    if (idx >= 0) {
      list[idx] = member;
    } else {
      list.add(member);
    }
    await saveMembers(list);
  }

  @override
  Future<void> deleteMember(String memberId) async {
    final list = await loadMembers();
    list.removeWhere((m) => m.id == memberId);
    await saveMembers(list);
  }

  @override
  Future<List<Patient>> loadPatients() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_patientsKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((item) => Patient.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> savePatients(List<Patient> patients) async {
    final encoded = jsonEncode(patients.map((p) => p.toJson()).toList());
    await _writeString(_patientsKey, encoded);
  }

  @override
  Future<void> upsertPatient(Patient patient) async {
    final list = await loadPatients();
    final idx = list.indexWhere((p) => p.id == patient.id);
    if (idx >= 0) {
      list[idx] = patient;
    } else {
      list.add(patient);
    }
    await savePatients(list);
  }

  @override
  Future<void> deletePatient(String patientId) async {
    final list = await loadPatients();
    list.removeWhere((p) => p.id == patientId);
    await savePatients(list);
  }

  @override
  Future<List<Appointment>> loadAppointments() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_appointmentsKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((item) => Appointment.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> saveAppointments(List<Appointment> appointments) async {
    final encoded = jsonEncode(appointments.map((a) => a.toJson()).toList());
    await _writeString(_appointmentsKey, encoded);
  }

  @override
  Future<void> upsertAppointment(Appointment appointment) async {
    final list = await loadAppointments();
    final idx = list.indexWhere((a) => a.id == appointment.id);
    if (idx >= 0) {
      list[idx] = appointment;
    } else {
      list.add(appointment);
    }
    await saveAppointments(list);
  }

  @override
  Future<void> deleteAppointment(String appointmentId) async {
    final list = await loadAppointments();
    list.removeWhere((a) => a.id == appointmentId);
    await saveAppointments(list);
  }

  @override
  Future<List<Payment>> loadPayments() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_paymentsKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((item) => Payment.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> savePayments(List<Payment> payments) async {
    final encoded = jsonEncode(payments.map((p) => p.toJson()).toList());
    await _writeString(_paymentsKey, encoded);
  }

  @override
  Future<Payment> upsertPayment(Payment payment) async {
    final list = await loadPayments();
    final idx = list.indexWhere((p) => p.id == payment.id);
    if (idx >= 0) {
      list[idx] = payment;
    } else {
      list.insert(0, payment);
    }
    await savePayments(list);
    return payment;
  }

  @override
  Future<void> deletePayment(Payment payment) async {
    final list = await loadPayments();
    list.removeWhere((p) => p.id == payment.id);
    await savePayments(list);
  }

  @override
  Future<ClinicSettings> loadSettings() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_settingsKey);
    if (raw == null || raw.isEmpty) return const ClinicSettings();
    return ClinicSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> saveSettings(ClinicSettings settings) async {
    await _writeString(_settingsKey, jsonEncode(settings.toJson()));
  }

  @override
  Future<bool> hasInitializedDemo() async {
    final prefs = await _prefs;
    return prefs.getBool(_demoSeededKey) ?? false;
  }

  @override
  Future<void> markInitializedDemo() async {
    final prefs = await _prefs;
    await prefs.setBool(_demoSeededKey, true);
  }

  @override
  Future<void> clearAll() async {
    final prefs = await _prefs;
    await prefs.remove(_membersKey);
    await prefs.remove(_patientsKey);
    await prefs.remove(_appointmentsKey);
    await prefs.remove(_paymentsKey);
    await prefs.remove(_settingsKey);
  }

  @override
  Future<WhatsAppApiResult?> triggerAutomatedReminder(
    String appointmentId,
  ) async =>
      null;

  @override
  void dispose() {}
}
