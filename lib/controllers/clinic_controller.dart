import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../data/clinic_repository.dart';
import '../models/appointment.dart';
import '../models/clinic_member.dart';
import '../models/clinic_settings.dart';
import '../models/patient.dart';
import '../models/payment.dart';
import '../services/whatsapp_service.dart';

/// Controlador central de estado del consultorio.
///
/// Hereda de [ChangeNotifier]: cada cambio llama a `notifyListeners()` y
/// actualiza automáticamente todas las pantallas. En modo nube (Supabase),
/// escucha cambios en tiempo real para mantener sincronizados a todos los
/// odontólogos del consultorio.
class ClinicController extends ChangeNotifier {
  ClinicController({
    required this._repository,
    Uuid? uuid,
    this._currentMemberId,
  }) : _uuid = uuid ?? const Uuid() {
    _attachRealtimeListener();
  }

  ClinicRepository _repository;
  final Uuid _uuid;
  StreamSubscription<void>? _remoteSub;
  Timer? _debounceTimer;

  List<ClinicMember> _members = [];
  List<Patient> _patients = [];
  List<Appointment> _appointments = [];
  List<Payment> _payments = [];
  ClinicSettings _settings = const ClinicSettings();
  String? _selectedDoctorFilterId;
  String? _currentMemberId;
  bool _isLoading = true;
  bool _isRefreshing = false;
  String? _storageError;

  ClinicRepository get repository => _repository;
  bool get isCloudConnected => _repository.isCloud;
  bool get isRefreshing => _isRefreshing;

  List<ClinicMember> get members => List.unmodifiable(_members);
  List<ClinicMember> get activeMembers =>
      List.unmodifiable(_members.where((m) => m.isActive).toList());
  List<Patient> get patients => List.unmodifiable(_patients);
  List<Appointment> get appointments => List.unmodifiable(_appointments);
  List<Payment> get payments => List.unmodifiable(_payments);
  ClinicSettings get settings => _settings;
  String? get selectedDoctorFilterId => _selectedDoctorFilterId;
  String? get currentMemberId => _currentMemberId;
  bool get isLoading => _isLoading;
  String? get storageError => _storageError;

  void setDoctorFilter(String? doctorId) {
    if (_selectedDoctorFilterId == doctorId) return;
    _selectedDoctorFilterId = doctorId;
    notifyListeners();
  }

  void clearStorageError() {
    if (_storageError != null) {
      _storageError = null;
      notifyListeners();
    }
  }

  void _attachRealtimeListener() {
    _remoteSub?.cancel();
    final stream = _repository.onRemoteChange;
    if (stream != null) {
      _remoteSub = stream.listen((_) {
        _debounceTimer?.cancel();
        _debounceTimer = Timer(const Duration(milliseconds: 300), () {
          refreshFromRepository();
        });
      });
    }
  }

  /// Cambia dinámicamente entre modo local y Supabase (o al cerrar sesión)
  /// sin reiniciar toda la app.
  Future<void> switchRepository(
    ClinicRepository nextRepository, {
    String? currentMemberId,
  }) async {
    _debounceTimer?.cancel();
    await _remoteSub?.cancel();
    _repository.dispose();

    _repository = nextRepository;
    _currentMemberId = currentMemberId;
    _selectedDoctorFilterId = null;
    _attachRealtimeListener();
    await init();
  }

  /// Carga los datos guardados al iniciar la app y, en modo local la primera vez,
  /// agrega ejemplos realistas con 2 odontólogos para explorar la agenda compartida.
  Future<void> init() async {
    _isLoading = true;
    notifyListeners();

    try {
      await _loadAllFromRepository();

      final seeded = await _repository.hasInitializedDemo();
      if (!_repository.isCloud &&
          !seeded &&
          _members.isEmpty &&
          _patients.isEmpty &&
          _appointments.isEmpty &&
          _payments.isEmpty) {
        await _seedDemoData();
        await _repository.markInitializedDemo();
      }
      _sortAll();
      _storageError = null;
    } catch (e) {
      _storageError = 'Error al cargar los datos: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadAllFromRepository() async {
    final results = await Future.wait([
      _repository.loadMembers(),
      _repository.loadPatients(),
      _repository.loadAppointments(),
      _repository.loadPayments(),
      _repository.loadSettings(),
    ]);
    _members = results[0] as List<ClinicMember>;
    _patients = results[1] as List<Patient>;
    _appointments = results[2] as List<Appointment>;
    _payments = results[3] as List<Payment>;
    _settings = results[4] as ClinicSettings;
  }

  /// Recarga datos desde el repositorio activo (usado por Realtime y refresco manual).
  Future<void> refreshFromRepository() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    try {
      await _loadAllFromRepository();
      _sortAll();
      _storageError = null;
    } catch (e) {
      _storageError = 'Error al sincronizar: $e';
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  void _sortAll() {
    _members.sort((a, b) {
      if (a.role != b.role) {
        return a.role.index.compareTo(b.role.index);
      }
      return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
    });
    _patients.sort(
      (a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()),
    );
    _appointments.sort((a, b) => a.startTime.compareTo(b.startTime));
    _payments.sort((a, b) => b.paidAt.compareTo(a.paidAt));
  }

  Future<bool> _persist(Future<void> Function() action) async {
    try {
      await action();
      _storageError = null;
      return true;
    } catch (e) {
      _storageError = e.toString();
      notifyListeners();
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // EQUIPO DEL CONSULTORIO (ODONTÓLOGOS)
  // ---------------------------------------------------------------------------

  ClinicMember? findMemberById(String id) {
    for (final m in _members) {
      if (m.id == id) return m;
    }
    return null;
  }

  Future<ClinicMember> addMember({
    required String displayName,
    ClinicRole role = ClinicRole.dentist,
    int? colorValue,
  }) async {
    final fallbackColor =
        kDoctorPaletteColors[_members.length % kDoctorPaletteColors.length];
    final member = ClinicMember(
      id: _uuid.v4(),
      clinicId: _settings.clinicId,
      displayName: displayName.trim(),
      role: role,
      colorValue: colorValue ?? fallbackColor,
    );
    _members = [..._members, member];
    _sortAll();
    await _persist(() => _repository.upsertMember(member));
    notifyListeners();
    return member;
  }

  Future<void> updateMember(ClinicMember updated) async {
    _members = _members.map((m) => m.id == updated.id ? updated : m).toList();
    // Sincronizamos el nombre visible en citas y pagos asignados a este doctor.
    _appointments = _appointments.map((a) {
      if (a.doctorId == updated.id) {
        return a.copyWith(doctorName: updated.displayName);
      }
      return a;
    }).toList();
    _payments = _payments.map((p) {
      if (p.doctorId == updated.id) {
        return p.copyWith(doctorName: updated.displayName);
      }
      return p;
    }).toList();
    _sortAll();
    await _persist(() => _repository.upsertMember(updated));
    notifyListeners();
  }

  Future<void> deleteMember(String memberId) async {
    _members = _members.where((m) => m.id != memberId).toList();
    if (_selectedDoctorFilterId == memberId) {
      _selectedDoctorFilterId = null;
    }
    _sortAll();
    await _persist(() => _repository.deleteMember(memberId));
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // PACIENTES
  // ---------------------------------------------------------------------------

  Patient? findPatientById(String id) {
    for (final p in _patients) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Busca pacientes por nombre, teléfono o cédula (sin importar mayúsculas).
  List<Patient> searchPatients(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return List.unmodifiable(_patients);
    return _patients.where((p) {
      return p.fullName.toLowerCase().contains(normalized) ||
          p.phone.toLowerCase().contains(normalized) ||
          p.documentId.toLowerCase().contains(normalized);
    }).toList();
  }

  Future<Patient> addPatient({
    required String fullName,
    required String phone,
    String documentId = '',
    String allergies = '',
    String notes = '',
  }) async {
    final patient = Patient(
      id: _uuid.v4(),
      fullName: fullName.trim(),
      phone: phone.trim(),
      documentId: documentId.trim(),
      allergies: allergies.trim(),
      notes: notes.trim(),
      createdAt: DateTime.now(),
    );
    _patients = [..._patients, patient];
    _sortAll();
    await _persist(() => _repository.upsertPatient(patient));
    notifyListeners();
    return patient;
  }

  Future<void> updatePatient(Patient updated) async {
    _patients = _patients.map((p) => p.id == updated.id ? updated : p).toList();
    final touchedAppointments = <Appointment>[];
    _appointments = _appointments.map((a) {
      if (a.patientId == updated.id) {
        final next = a.copyWith(
          patientName: updated.fullName,
          patientPhone: updated.phone,
        );
        touchedAppointments.add(next);
        return next;
      }
      return a;
    }).toList();
    final touchedPayments = <Payment>[];
    _payments = _payments.map((pay) {
      if (pay.patientId == updated.id) {
        final next = pay.copyWith(patientName: updated.fullName);
        touchedPayments.add(next);
        return next;
      }
      return pay;
    }).toList();
    _sortAll();
    await _persist(() async {
      await _repository.upsertPatient(updated);
      for (final a in touchedAppointments) {
        await _repository.upsertAppointment(a);
      }
      for (final p in touchedPayments) {
        await _repository.upsertPayment(p);
      }
    });
    notifyListeners();
  }

  Future<void> deletePatient(String patientId) async {
    _patients = _patients.where((p) => p.id != patientId).toList();
    _sortAll();
    await _persist(() => _repository.deletePatient(patientId));
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // CITAS (AGENDA)
  // ---------------------------------------------------------------------------

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  List<Appointment> appointmentsForDay(DateTime day, {String? doctorId}) {
    return _appointments.where((a) {
      if (!_isSameDay(a.startTime, day)) return false;
      if (doctorId != null && doctorId.isNotEmpty && a.doctorId != doctorId) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
  }

  List<Appointment> appointmentsForPatient(String patientId) {
    return _appointments
        .where((a) => a.patientId == patientId)
        .toList()
      ..sort((a, b) => b.startTime.compareTo(a.startTime));
  }

  /// Devuelve las citas activas que chocan con [start] + [durationMinutes]
  /// considerando el odontólogo asignado (dos odontólogos pueden atender en paralelo).
  List<Appointment> findConflicts(
    DateTime start,
    int durationMinutes, {
    String? doctorId,
    String? excludeAppointmentId,
  }) {
    final probe = Appointment(
      id: '__probe__',
      patientId: '',
      patientName: '',
      patientPhone: '',
      startTime: start,
      durationMinutes: durationMinutes,
      treatment: '',
      status: AppointmentStatus.pending,
      doctorId: doctorId ?? '',
    );
    return _appointments.where((existing) {
      if (existing.id == excludeAppointmentId) return false;
      return probe.conflictsWith(existing);
    }).toList();
  }

  /// Citas de hoy o mañana que aún están pendientes de enviar recordatorio/confirmación.
  List<Appointment> pendingRemindersForUpcomingDays({String? doctorId}) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    return _appointments.where((a) {
      if (a.status != AppointmentStatus.pending) return false;
      if (doctorId != null && doctorId.isNotEmpty && a.doctorId != doctorId) {
        return false;
      }
      return _isSameDay(a.startTime, today) || _isSameDay(a.startTime, tomorrow);
    }).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
  }

  Future<Appointment> addAppointment({
    required String patientId,
    required String patientName,
    required String patientPhone,
    required DateTime startTime,
    required int durationMinutes,
    required String treatment,
    double estimatedCost = 0,
    String notes = '',
    AppointmentStatus status = AppointmentStatus.pending,
    String doctorId = '',
    String doctorName = '',
  }) async {
    final appointment = Appointment(
      id: _uuid.v4(),
      patientId: patientId,
      patientName: patientName.trim(),
      patientPhone: patientPhone.trim(),
      startTime: startTime,
      durationMinutes: durationMinutes,
      treatment: treatment.trim(),
      estimatedCost: estimatedCost,
      notes: notes.trim(),
      status: status,
      doctorId: doctorId,
      doctorName: doctorName.trim(),
    );
    _appointments = [..._appointments, appointment];
    _sortAll();
    await _persist(() => _repository.upsertAppointment(appointment));
    notifyListeners();
    return appointment;
  }

  Future<void> updateAppointment(Appointment updated) async {
    _appointments =
        _appointments.map((a) => a.id == updated.id ? updated : a).toList();
    _sortAll();
    await _persist(() => _repository.upsertAppointment(updated));
    notifyListeners();
  }

  Future<void> updateAppointmentStatus(
    String appointmentId,
    AppointmentStatus status,
  ) async {
    Appointment? changed;
    _appointments = _appointments.map((a) {
      if (a.id != appointmentId) return a;
      changed = a.copyWith(status: status);
      return changed!;
    }).toList();
    if (changed != null) {
      await _persist(() => _repository.upsertAppointment(changed!));
    }
    notifyListeners();
  }

  Future<void> markReminderSent(String appointmentId) async {
    Appointment? changed;
    _appointments = _appointments.map((a) {
      if (a.id != appointmentId) return a;
      final nextStatus = a.status == AppointmentStatus.pending
          ? AppointmentStatus.reminderSent
          : a.status;
      changed = a.copyWith(
        status: nextStatus,
        reminderSentAt: DateTime.now(),
      );
      return changed!;
    }).toList();
    if (changed != null) {
      await _persist(() => _repository.upsertAppointment(changed!));
    }
    notifyListeners();
  }

  /// Dispara el envío automático de recordatorio a través de la API Cloud de WhatsApp
  /// ejecutada en Supabase Edge Functions.
  Future<WhatsAppApiResult?> sendAutomatedWhatsAppReminder(
    Appointment appointment,
  ) async {
    final result = await _repository.triggerAutomatedReminder(appointment.id);
    if (result != null && result.success) {
      await refreshFromRepository();
    }
    return result;
  }

  Future<void> deleteAppointment(String appointmentId) async {
    _appointments =
        _appointments.where((a) => a.id != appointmentId).toList();
    await _persist(() => _repository.deleteAppointment(appointmentId));
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // PAGOS Y CUENTAS
  // ---------------------------------------------------------------------------

  List<Payment> paymentsForPatient(String patientId) {
    return _payments
        .where((p) => p.patientId == patientId)
        .toList()
      ..sort((a, b) => b.paidAt.compareTo(a.paidAt));
  }

  double totalPaidForAppointment(String appointmentId) {
    return _payments
        .where((p) => p.appointmentId == appointmentId)
        .fold(0.0, (sum, p) => sum + p.amountUsd);
  }

  double get totalIncomeToday {
    final now = DateTime.now();
    return _payments
        .where((p) => _isSameDay(p.paidAt, now))
        .fold(0.0, (sum, p) => sum + p.amountUsd);
  }

  double get totalIncomeThisWeek {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final weekEnd = weekStart.add(const Duration(days: 7));
    return _payments
        .where(
          (p) => !p.paidAt.isBefore(weekStart) && p.paidAt.isBefore(weekEnd),
        )
        .fold(0.0, (sum, p) => sum + p.amountUsd);
  }

  double get totalIncomeThisMonth {
    final now = DateTime.now();
    return _payments
        .where((p) => p.paidAt.year == now.year && p.paidAt.month == now.month)
        .fold(0.0, (sum, p) => sum + p.amountUsd);
  }

  /// Suma de saldos pendientes en todas las citas activas (ni canceladas ni inasistencias).
  double get totalPendingReceivables {
    double total = 0;
    for (final appt in _appointments) {
      if (!appt.status.isActiveForSchedule) continue;
      if (appt.estimatedCost <= 0) continue;
      final paid = totalPaidForAppointment(appt.id);
      final remaining = appt.estimatedCost - paid;
      if (remaining > 0) total += remaining;
    }
    return total;
  }

  Future<bool> addPayment({
    required String patientId,
    required String patientName,
    String? appointmentId,
    required double amountUsd,
    required PaymentMethod method,
    String reference = '',
    required DateTime paidAt,
    String notes = '',
    String? receiptImageBase64,
    String doctorId = '',
    String doctorName = '',
  }) async {
    final payment = Payment(
      id: _uuid.v4(),
      patientId: patientId,
      patientName: patientName.trim(),
      appointmentId: appointmentId,
      amountUsd: amountUsd,
      method: method,
      reference: reference.trim(),
      paidAt: paidAt,
      notes: notes.trim(),
      receiptImageBase64: receiptImageBase64,
      doctorId: doctorId,
      doctorName: doctorName.trim(),
    );

    Payment storedPayment = payment;
    final saved = await _persist(() async {
      storedPayment = await _repository.upsertPayment(payment);
    });
    if (!saved) {
      return false;
    }
    _payments = [storedPayment, ..._payments];
    _sortAll();
    notifyListeners();
    return true;
  }

  Future<void> deletePayment(String paymentId) async {
    Payment? target;
    for (final p in _payments) {
      if (p.id == paymentId) {
        target = p;
        break;
      }
    }
    _payments = _payments.where((p) => p.id != paymentId).toList();
    if (target != null) {
      await _persist(() => _repository.deletePayment(target!));
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // AJUSTES Y DATOS DE EJEMPLO
  // ---------------------------------------------------------------------------

  Future<void> updateSettings(ClinicSettings nextSettings) async {
    _settings = nextSettings;
    await _persist(() => _repository.saveSettings(_settings));
    notifyListeners();
  }

  Future<void> resetWithDemoData() async {
    await _repository.clearAll();
    _members = [];
    _patients = [];
    _appointments = [];
    _payments = [];
    if (!_repository.isCloud) {
      _settings = const ClinicSettings();
    }
    await _seedDemoData();
    await _repository.markInitializedDemo();
    _sortAll();
    notifyListeners();
  }

  Future<void> clearAllData() async {
    await _repository.clearAll();
    await _repository.markInitializedDemo();
    if (!_repository.isCloud) {
      _members = [];
    }
    _patients = [];
    _appointments = [];
    _payments = [];
    _storageError = null;
    notifyListeners();
  }

  Future<void> _seedDemoData() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));

    final d1 = ClinicMember(
      id: _uuid.v4(),
      clinicId: _settings.clinicId,
      displayName: 'Dra. Titular',
      role: ClinicRole.owner,
      colorValue: kDoctorPaletteColors[0],
    );
    final d2 = ClinicMember(
      id: _uuid.v4(),
      clinicId: _settings.clinicId,
      displayName: 'Dr. Odontólogo Asociado',
      role: ClinicRole.dentist,
      colorValue: kDoctorPaletteColors[1],
    );

    final p1 = Patient(
      id: _uuid.v4(),
      fullName: 'María González',
      phone: '0414-5551234',
      documentId: 'V-18456789',
      allergies: 'Penicilina',
      notes: 'Prefiere citas en la mañana.',
      createdAt: today.subtract(const Duration(days: 30)),
    );
    final p2 = Patient(
      id: _uuid.v4(),
      fullName: 'Carlos Mendoza',
      phone: '0424-5559876',
      documentId: 'V-22334455',
      notes: 'Tratamiento de ortodoncia activo.',
      createdAt: today.subtract(const Duration(days: 14)),
    );
    final p3 = Patient(
      id: _uuid.v4(),
      fullName: 'Elena Rodríguez',
      phone: '0412-5554321',
      documentId: 'V-16998877',
      notes: 'Paciente frecuente de limpieza semestral.',
      createdAt: today.subtract(const Duration(days: 7)),
    );

    final a1 = Appointment(
      id: _uuid.v4(),
      patientId: p1.id,
      patientName: p1.fullName,
      patientPhone: p1.phone,
      startTime: DateTime(today.year, today.month, today.day, 9, 30),
      durationMinutes: 45,
      treatment: 'Limpieza dental',
      estimatedCost: 35,
      notes: 'Recordar sensibilidad en molares superiores.',
      status: AppointmentStatus.confirmed,
      doctorId: d1.id,
      doctorName: d1.displayName,
    );
    final a2 = Appointment(
      id: _uuid.v4(),
      patientId: p2.id,
      patientName: p2.fullName,
      patientPhone: p2.phone,
      startTime: DateTime(today.year, today.month, today.day, 9, 30),
      durationMinutes: 60,
      treatment: 'Control de ortodoncia',
      estimatedCost: 50,
      notes: 'Cambio de ligas y revisión de arcos.',
      status: AppointmentStatus.pending,
      doctorId: d2.id,
      doctorName: d2.displayName,
    );
    final a3 = Appointment(
      id: _uuid.v4(),
      patientId: p3.id,
      patientName: p3.fullName,
      patientPhone: p3.phone,
      startTime: DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 10, 0),
      durationMinutes: 45,
      treatment: 'Resina / Caries',
      estimatedCost: 45,
      notes: 'Pieza 16, oclusal.',
      status: AppointmentStatus.pending,
      doctorId: d1.id,
      doctorName: d1.displayName,
    );

    final pay1 = Payment(
      id: _uuid.v4(),
      patientId: p1.id,
      patientName: p1.fullName,
      appointmentId: a1.id,
      amountUsd: 35,
      method: PaymentMethod.pagoMovil,
      reference: '849201',
      paidAt: DateTime(today.year, today.month, today.day, 10, 20),
      notes: 'Pago completo de limpieza.',
      doctorId: d1.id,
      doctorName: d1.displayName,
    );
    final pay2 = Payment(
      id: _uuid.v4(),
      patientId: p2.id,
      patientName: p2.fullName,
      appointmentId: a2.id,
      amountUsd: 20,
      method: PaymentMethod.zelle,
      reference: 'ZL-33019',
      paidAt: today.subtract(const Duration(days: 2)),
      notes: 'Abono inicial de control.',
      doctorId: d2.id,
      doctorName: d2.displayName,
    );

    _members = [d1, d2];
    _patients = [p1, p2, p3];
    _appointments = [a1, a2, a3];
    _payments = [pay2, pay1];

    await _repository.saveMembers(_members);
    await _repository.savePatients(_patients);
    await _repository.saveAppointments(_appointments);
    await _repository.savePayments(_payments);
    await _repository.saveSettings(_settings);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _remoteSub?.cancel();
    _repository.dispose();
    super.dispose();
  }
}
