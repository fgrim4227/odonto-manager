import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/clinic_repository.dart';
import '../models/clinic_member.dart';

/// Información de la membresía del usuario autenticado en un consultorio compartido.
class ClinicMembershipInfo {
  const ClinicMembershipInfo({
    required this.clinicId,
    required this.clinicName,
    required this.inviteCode,
    required this.memberId,
    required this.displayName,
    required this.role,
  });

  final String clinicId;
  final String clinicName;
  final String inviteCode;
  final String memberId;
  final String displayName;
  final ClinicRole role;
}

/// Servicio de autenticación, creación/unión a consultorios compartidos
/// y migración segura de datos locales hacia Supabase.
class CloudSyncService {
  CloudSyncService(this.client);

  final SupabaseClient client;

  User? get currentUser => client.auth.currentUser;

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) {
    return client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String displayName,
  }) {
    return client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'display_name': displayName.trim()},
    );
  }

  Future<void> signOut() => client.auth.signOut();

  /// Busca si el usuario actual ya pertenece a un consultorio compartido.
  Future<ClinicMembershipInfo?> fetchMyMembership() async {
    final user = currentUser;
    if (user == null) return null;

    final row = await client
        .from('clinic_members')
        .select('id, clinic_id, display_name, role, clinics(name, invite_code)')
        .eq('user_id', user.id)
        .eq('is_active', true)
        .limit(1)
        .maybeSingle();

    if (row == null) return null;

    final clinicData = row['clinics'] as Map<String, dynamic>?;
    final roleName = row['role'] as String?;
    final role = ClinicRole.values.firstWhere(
      (r) => r.name == roleName,
      orElse: () => ClinicRole.dentist,
    );

    return ClinicMembershipInfo(
      clinicId: row['clinic_id'] as String? ?? '',
      clinicName: clinicData?['name'] as String? ?? 'Consultorio Odontológico',
      inviteCode: clinicData?['invite_code'] as String? ?? '',
      memberId: row['id'] as String? ?? '',
      displayName: row['display_name'] as String? ?? '',
      role: role,
    );
  }

  /// Crea un consultorio nuevo en Supabase y registra al usuario como Titular (`owner`).
  Future<ClinicMembershipInfo> createSharedClinic({
    required String clinicName,
    required String doctorName,
  }) async {
    final response = await client.rpc(
      'create_clinic_with_owner',
      params: {
        'p_clinic_name': clinicName.trim(),
        'p_doctor_name': doctorName.trim(),
      },
    );

    if (response is Map<String, dynamic>) {
      return ClinicMembershipInfo(
        clinicId: response['clinic_id'] as String? ?? '',
        clinicName: response['clinic_name'] as String? ?? clinicName.trim(),
        inviteCode: response['invite_code'] as String? ?? '',
        memberId: response['member_id'] as String? ?? '',
        displayName: doctorName.trim(),
        role: ClinicRole.owner,
      );
    }

    final fetched = await fetchMyMembership();
    if (fetched != null) return fetched;
    throw Exception('No se pudo obtener el consultorio recién creado.');
  }

  /// Une al segundo odontólogo a un consultorio existente mediante su código de invitación.
  Future<ClinicMembershipInfo> joinSharedClinic({
    required String inviteCode,
    required String doctorName,
  }) async {
    final response = await client.rpc(
      'join_clinic_by_invite_code',
      params: {
        'p_invite_code': inviteCode.trim().toUpperCase(),
        'p_doctor_name': doctorName.trim(),
      },
    );

    if (response is Map<String, dynamic>) {
      return ClinicMembershipInfo(
        clinicId: response['clinic_id'] as String? ?? '',
        clinicName:
            response['clinic_name'] as String? ?? 'Consultorio Odontológico',
        inviteCode:
            response['invite_code'] as String? ?? inviteCode.trim().toUpperCase(),
        memberId: response['member_id'] as String? ?? '',
        displayName: doctorName.trim(),
        role: ClinicRole.dentist,
      );
    }

    final fetched = await fetchMyMembership();
    if (fetched != null) return fetched;
    throw Exception('No se pudo unir al consultorio con ese código.');
  }

  /// Sube los pacientes, citas y pagos locales (incluyendo capturas) hacia Supabase.
  /// Reasigna automáticamente los `doctorId` locales inexistentes al odontólogo
  /// activo en la nube para evitar errores de clave foránea (`23503`).
  Future<int> migrateLocalDataToCloud({
    required ClinicRepository localRepo,
    required ClinicRepository cloudRepo,
    String? fallbackDoctorId,
    String? fallbackDoctorName,
  }) {
    return migrateBetweenRepositories(
      localRepo: localRepo,
      cloudRepo: cloudRepo,
      fallbackDoctorId: fallbackDoctorId,
      fallbackDoctorName: fallbackDoctorName,
    );
  }

  /// Lógica pura de migración entre dos [ClinicRepository] (facilita pruebas unitarias).
  static Future<int> migrateBetweenRepositories({
    required ClinicRepository localRepo,
    required ClinicRepository cloudRepo,
    String? fallbackDoctorId,
    String? fallbackDoctorName,
  }) async {
    final cloudMembers = await cloudRepo.loadMembers();
    final validMemberIds = cloudMembers.map((m) => m.id).toSet();

    String resolvedDoctorId = '';
    String resolvedDoctorName = '';
    if (fallbackDoctorId != null && validMemberIds.contains(fallbackDoctorId)) {
      resolvedDoctorId = fallbackDoctorId;
      resolvedDoctorName = fallbackDoctorName ??
          cloudMembers
              .firstWhere((m) => m.id == fallbackDoctorId)
              .displayName;
    } else if (cloudMembers.isNotEmpty) {
      resolvedDoctorId = cloudMembers.first.id;
      resolvedDoctorName = cloudMembers.first.displayName;
    }

    final localPatients = await localRepo.loadPatients();
    final localAppointments = await localRepo.loadAppointments();
    final localPayments = await localRepo.loadPayments();

    final existingCloudPatients = await cloudRepo.loadPatients();
    final validPatientIds = existingCloudPatients.map((p) => p.id).toSet();

    var migrated = 0;
    if (localPatients.isNotEmpty) {
      await cloudRepo.savePatients(localPatients);
      validPatientIds.addAll(localPatients.map((p) => p.id));
      migrated += localPatients.length;
    }

    final existingCloudAppointments = await cloudRepo.loadAppointments();
    final validAppointmentIds =
        existingCloudAppointments.map((a) => a.id).toSet();

    final remappedAppointments = localAppointments
        .where((a) => validPatientIds.contains(a.patientId))
        .map((a) {
      if (a.doctorId.isEmpty || !validMemberIds.contains(a.doctorId)) {
        return a.copyWith(
          doctorId: resolvedDoctorId,
          doctorName: resolvedDoctorName,
        );
      }
      return a;
    }).toList();

    if (remappedAppointments.isNotEmpty) {
      await cloudRepo.saveAppointments(remappedAppointments);
      validAppointmentIds.addAll(remappedAppointments.map((a) => a.id));
      migrated += remappedAppointments.length;
    }

    for (final payment in localPayments) {
      if (!validPatientIds.contains(payment.patientId)) continue;
      var remapped = payment;
      if (remapped.doctorId.isEmpty ||
          !validMemberIds.contains(remapped.doctorId)) {
        remapped = remapped.copyWith(
          doctorId: resolvedDoctorId,
          doctorName: resolvedDoctorName,
        );
      }
      if (remapped.appointmentId != null &&
          !validAppointmentIds.contains(remapped.appointmentId)) {
        remapped = remapped.copyWith(clearAppointmentId: true);
      }
      await cloudRepo.upsertPayment(remapped);
      migrated += 1;
    }

    return migrated;
  }
}
