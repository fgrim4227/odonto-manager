import '../models/appointment.dart';
import '../models/clinic_member.dart';
import '../models/clinic_settings.dart';
import '../models/patient.dart';
import '../models/payment.dart';
import '../services/whatsapp_service.dart';

/// Contrato (interfaz) de almacenamiento del consultorio.
///
/// Gracias al **Patrón Repositorio**, la misma app funciona:
/// - En **Modo Local** ([LocalClinicRepository], `SharedPreferences`).
/// - En **Modo Nube** ([SupabaseClinicRepository], PostgreSQL + Realtime + Storage).
/// - En **Pruebas** ([InMemoryClinicRepository]).
abstract class ClinicRepository {
  bool get isCloud => false;

  /// Flujo que avisa cuando otro odontólogo (o el webhook de WhatsApp)
  /// modificó datos en la nube. En modo local es `null`.
  Stream<void>? get onRemoteChange => null;

  Future<List<ClinicMember>> loadMembers();
  Future<void> saveMembers(List<ClinicMember> members);
  Future<void> upsertMember(ClinicMember member);
  Future<void> deleteMember(String memberId);

  Future<List<Patient>> loadPatients();
  Future<void> savePatients(List<Patient> patients);
  Future<void> upsertPatient(Patient patient);
  Future<void> deletePatient(String patientId);

  Future<List<Appointment>> loadAppointments();
  Future<void> saveAppointments(List<Appointment> appointments);
  Future<void> upsertAppointment(Appointment appointment);
  Future<void> deleteAppointment(String appointmentId);

  Future<List<Payment>> loadPayments();
  Future<void> savePayments(List<Payment> payments);
  Future<Payment> upsertPayment(Payment payment);
  Future<void> deletePayment(Payment payment);

  Future<ClinicSettings> loadSettings();
  Future<void> saveSettings(ClinicSettings settings);

  Future<bool> hasInitializedDemo();
  Future<void> markInitializedDemo();

  Future<void> clearAll();

  /// Invoca la Edge Function `send-whatsapp-reminders` para una cita puntual.
  /// Devuelve `null` cuando el repositorio está en modo local.
  Future<WhatsAppApiResult?> triggerAutomatedReminder(
    String appointmentId,
  ) async =>
      null;

  void dispose() {}
}

/// Implementación en memoria útil para pruebas automatizadas (unit/widget tests).
class InMemoryClinicRepository implements ClinicRepository {
  List<ClinicMember> _members = [];
  List<Patient> _patients = [];
  List<Appointment> _appointments = [];
  List<Payment> _payments = [];
  ClinicSettings _settings = const ClinicSettings();
  bool _demoInitialized = false;

  @override
  bool get isCloud => false;

  @override
  Stream<void>? get onRemoteChange => null;

  @override
  Future<List<ClinicMember>> loadMembers() async => List.of(_members);

  @override
  Future<void> saveMembers(List<ClinicMember> members) async {
    _members = List.of(members);
  }

  @override
  Future<void> upsertMember(ClinicMember member) async {
    final idx = _members.indexWhere((m) => m.id == member.id);
    if (idx >= 0) {
      _members[idx] = member;
    } else {
      _members.add(member);
    }
  }

  @override
  Future<void> deleteMember(String memberId) async {
    _members.removeWhere((m) => m.id == memberId);
  }

  @override
  Future<List<Patient>> loadPatients() async => List.of(_patients);

  @override
  Future<void> savePatients(List<Patient> patients) async {
    _patients = List.of(patients);
  }

  @override
  Future<void> upsertPatient(Patient patient) async {
    final idx = _patients.indexWhere((p) => p.id == patient.id);
    if (idx >= 0) {
      _patients[idx] = patient;
    } else {
      _patients.add(patient);
    }
  }

  @override
  Future<void> deletePatient(String patientId) async {
    _patients.removeWhere((p) => p.id == patientId);
  }

  @override
  Future<List<Appointment>> loadAppointments() async => List.of(_appointments);

  @override
  Future<void> saveAppointments(List<Appointment> appointments) async {
    _appointments = List.of(appointments);
  }

  @override
  Future<void> upsertAppointment(Appointment appointment) async {
    final idx = _appointments.indexWhere((a) => a.id == appointment.id);
    if (idx >= 0) {
      _appointments[idx] = appointment;
    } else {
      _appointments.add(appointment);
    }
  }

  @override
  Future<void> deleteAppointment(String appointmentId) async {
    _appointments.removeWhere((a) => a.id == appointmentId);
  }

  @override
  Future<List<Payment>> loadPayments() async => List.of(_payments);

  @override
  Future<void> savePayments(List<Payment> payments) async {
    _payments = List.of(payments);
  }

  @override
  Future<Payment> upsertPayment(Payment payment) async {
    final idx = _payments.indexWhere((p) => p.id == payment.id);
    if (idx >= 0) {
      _payments[idx] = payment;
    } else {
      _payments.insert(0, payment);
    }
    return payment;
  }

  @override
  Future<void> deletePayment(Payment payment) async {
    _payments.removeWhere((p) => p.id == payment.id);
  }

  @override
  Future<ClinicSettings> loadSettings() async => _settings;

  @override
  Future<void> saveSettings(ClinicSettings settings) async {
    _settings = settings;
  }

  @override
  Future<bool> hasInitializedDemo() async => _demoInitialized;

  @override
  Future<void> markInitializedDemo() async {
    _demoInitialized = true;
  }

  @override
  Future<void> clearAll() async {
    _members = [];
    _patients = [];
    _appointments = [];
    _payments = [];
    _settings = const ClinicSettings();
  }

  @override
  Future<WhatsAppApiResult?> triggerAutomatedReminder(
    String appointmentId,
  ) async =>
      null;

  @override
  void dispose() {}
}
