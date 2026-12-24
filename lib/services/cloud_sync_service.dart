import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/local_clinic_repository.dart';
import '../data/supabase_clinic_repository.dart';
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
/// y migración de datos locales hacia Supabase.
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
  /// Devuelve el total de registros migrados.
  Future<int> migrateLocalDataToCloud({
    required LocalClinicRepository localRepo,
    required SupabaseClinicRepository cloudRepo,
  }) async {
    final patients = await localRepo.loadPatients();
    final appointments = await localRepo.loadAppointments();
    final payments = await localRepo.loadPayments();

    var migrated = 0;
    if (patients.isNotEmpty) {
      await cloudRepo.savePatients(patients);
      migrated += patients.length;
    }
    if (appointments.isNotEmpty) {
      await cloudRepo.saveAppointments(appointments);
      migrated += appointments.length;
    }
    for (final payment in payments) {
      await cloudRepo.upsertPayment(payment);
      migrated += 1;
    }
    return migrated;
  }
}
