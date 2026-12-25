import 'package:client_manager/config/supabase_config.dart';
import 'package:client_manager/controllers/clinic_controller.dart';
import 'package:client_manager/controllers/theme_controller.dart';
import 'package:client_manager/data/clinic_repository.dart';
import 'package:client_manager/main.dart';
import 'package:client_manager/models/appointment.dart';
import 'package:client_manager/models/clinic_member.dart';
import 'package:client_manager/models/clinic_settings.dart';
import 'package:client_manager/models/patient.dart';
import 'package:client_manager/models/payment.dart';
import 'package:client_manager/services/cloud_sync_service.dart';
import 'package:client_manager/services/whatsapp_service.dart';
import 'package:client_manager/theme/app_theme.dart';
import 'package:client_manager/widgets/patient_autocomplete_field.dart';
import 'package:client_manager/widgets/time_picker_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_ES', null);
    SharedPreferences.setMockInitialValues({});
    SupabaseBootstrap.disableForTests = true;
  });

  group('WhatsAppService', () {
    test('normalizes Venezuelan and international phone numbers', () {
      expect(
        WhatsAppService.normalizePhone('0414-1234567'),
        '584141234567',
      );
      expect(
        WhatsAppService.normalizePhone('+58 412 555 6677'),
        '584125556677',
      );
      expect(
        WhatsAppService.normalizePhone('4241112233'),
        '584241112233',
      );
      expect(
        WhatsAppService.normalizePhone('+1 (305) 555-0199'),
        '13055550199',
      );
    });

    test('builds reminder message replacing all template placeholders', () {
      final appointment = Appointment(
        id: 'a1',
        patientId: 'p1',
        patientName: 'María González',
        patientPhone: '0414-5551234',
        startTime: DateTime(2026, 12, 28, 10, 30),
        treatment: 'Limpieza dental',
      );
      const settings = ClinicSettings(
        clinicName: 'Clínica Sonrisas',
        reminderTemplate:
            'Hola {paciente} en {consultorio}: {tratamiento} el {fecha} a las {hora}.',
      );

      final message = WhatsAppService.buildReminderMessage(
        appointment: appointment,
        settings: settings,
      );

      expect(message, contains('Hola María en Clínica Sonrisas:'));
      expect(message, contains('Limpieza dental'));
      expect(message, contains('28'));
      expect(message, isNot(contains('{paciente}')));
      expect(message, isNot(contains('{tratamiento}')));
      expect(message, isNot(contains('{fecha}')));
      expect(message, isNot(contains('{hora}')));
      expect(message, isNot(contains('{consultorio}')));
    });
  });

  group('Payment receipt handling', () {
    test('detects receipt from either local base64 or cloud signed URL', () {
      final base = Payment(
        id: 'pay1',
        patientId: 'p1',
        patientName: 'Ana',
        amountUsd: 25,
        method: PaymentMethod.pagoMovil,
        paidAt: DateTime(2026, 12, 24),
      );
      expect(base.hasReceipt, isFalse);

      final withBase64 = base.copyWith(receiptImageBase64: 'YWJj');
      expect(withBase64.hasReceipt, isTrue);

      final withCloudUrl = base.copyWith(
        receiptUrl: 'https://example.supabase.co/signed/receipt.jpg',
      );
      expect(withCloudUrl.hasReceipt, isTrue);
    });
  });

  group('ClinicController', () {
    test('supports CRUD, search, conflict detection, and receivables', () async {
      final repo = InMemoryClinicRepository();
      await repo.markInitializedDemo();
      final controller = ClinicController(repository: repo);
      await controller.init();

      final patient = await controller.addPatient(
        fullName: 'Lucía Herrera',
        phone: '0414-9998877',
        documentId: 'V-20111222',
        allergies: 'Látex',
      );
      expect(controller.patients.length, 1);
      expect(controller.searchPatients('lucía').length, 1);
      expect(controller.searchPatients('20111222').length, 1);
      expect(controller.searchPatients('inexistente'), isEmpty);

      final start = DateTime(2026, 12, 25, 10, 0);
      final appt = await controller.addAppointment(
        patientId: patient.id,
        patientName: patient.fullName,
        patientPhone: patient.phone,
        startTime: start,
        durationMinutes: 60,
        treatment: 'Limpieza dental',
        estimatedCost: 50,
      );

      // Solapamiento parcial (10:30 - 11:15) debe detectarse como conflicto.
      final conflicts = controller.findConflicts(
        DateTime(2026, 12, 25, 10, 30),
        45,
      );
      expect(conflicts.length, 1);
      expect(conflicts.first.id, appt.id);

      // Excluyendo la misma cita (al editarla) no debe dar conflicto.
      final noSelfConflict = controller.findConflicts(
        DateTime(2026, 12, 25, 10, 30),
        45,
        excludeAppointmentId: appt.id,
      );
      expect(noSelfConflict, isEmpty);

      // Saldo por cobrar inicial = $50.
      expect(controller.totalPendingReceivables, 50);

      // Abono de $20 deja $30 por cobrar.
      await controller.addPayment(
        patientId: patient.id,
        patientName: patient.fullName,
        appointmentId: appt.id,
        amountUsd: 20,
        method: PaymentMethod.pagoMovil,
        reference: '123456',
        paidAt: DateTime.now(),
      );
      expect(controller.totalPaidForAppointment(appt.id), 20);
      expect(controller.totalPendingReceivables, 30);

      // Al cancelar la cita ya no suma al saldo por cobrar ni bloquea horario.
      await controller.updateAppointmentStatus(
        appt.id,
        AppointmentStatus.cancelled,
      );
      expect(controller.totalPendingReceivables, 0);
      expect(
        controller.findConflicts(DateTime(2026, 12, 25, 10, 30), 45),
        isEmpty,
      );
    });

    test('supports multi-doctor CRUD, filtering, and parallel scheduling',
        () async {
      final repo = InMemoryClinicRepository();
      await repo.markInitializedDemo();
      final controller = ClinicController(repository: repo);
      await controller.init();

      final doc1 = await controller.addMember(
        displayName: 'Dra. Ana',
        role: ClinicRole.owner,
        colorValue: kDoctorPaletteColors[0],
      );
      final doc2 = await controller.addMember(
        displayName: 'Dr. Luis',
        role: ClinicRole.dentist,
        colorValue: kDoctorPaletteColors[1],
      );
      expect(controller.members.length, 2);

      final patient = await controller.addPatient(
        fullName: 'Pedro Silva',
        phone: '0412-1112233',
      );
      final start = DateTime(2026, 12, 29, 11, 0);
      await controller.addAppointment(
        patientId: patient.id,
        patientName: patient.fullName,
        patientPhone: patient.phone,
        startTime: start,
        durationMinutes: 45,
        treatment: 'Limpieza dental',
        doctorId: doc1.id,
        doctorName: doc1.displayName,
      );

      // Mismo horario con el MISMO odontólogo -> conflicto.
      expect(
        controller.findConflicts(start, 45, doctorId: doc1.id).length,
        1,
      );
      // Mismo horario con OTRO odontólogo -> sin conflicto (sillones paralelos).
      expect(
        controller.findConflicts(start, 45, doctorId: doc2.id),
        isEmpty,
      );

      // Filtro por odontólogo en agenda.
      expect(controller.appointmentsForDay(start, doctorId: doc1.id).length, 1);
      expect(controller.appointmentsForDay(start, doctorId: doc2.id), isEmpty);

      // Renombrar miembro actualiza citas asociadas.
      await controller.updateMember(doc1.copyWith(displayName: 'Dra. Ana M.'));
      expect(
        controller.appointments.first.doctorName,
        'Dra. Ana M.',
      );

      await controller.deleteMember(doc2.id);
      expect(controller.members.length, 1);
    });
  });

  group('CloudSyncService migration', () {
    test('remaps unknown local doctor IDs and clears dangling appointment refs',
        () async {
      final localRepo = InMemoryClinicRepository();
      final cloudRepo = InMemoryClinicRepository();

      // En la nube solo existe "Dr Francisco" con id cloud-doc-1.
      const cloudDoctor = ClinicMember(
        id: 'cloud-doc-1',
        clinicId: 'clinic-1',
        displayName: 'Dr Francisco',
        role: ClinicRole.owner,
      );
      await cloudRepo.upsertMember(cloudDoctor);

      // En local hay un paciente, una cita con un doctor local viejo,
      // y un pago apuntando a un doctor viejo y a una cita inexistente.
      final patient = Patient(
        id: 'pat-1',
        fullName: 'Elena Rodríguez',
        phone: '0412-5554321',
        createdAt: DateTime(2026, 12, 20),
      );
      await localRepo.upsertPatient(patient);

      final appt = Appointment(
        id: 'appt-1',
        patientId: 'pat-1',
        patientName: 'Elena Rodríguez',
        patientPhone: '0412-5554321',
        startTime: DateTime(2026, 12, 26, 10, 0),
        treatment: 'Resina / Caries',
        doctorId: 'local-demo-doc-999',
        doctorName: 'Dra. Titular',
      );
      await localRepo.upsertAppointment(appt);

      final payment = Payment(
        id: 'pay-1',
        patientId: 'pat-1',
        patientName: 'Elena Rodríguez',
        appointmentId: 'missing-appt-id',
        amountUsd: 45,
        method: PaymentMethod.pagoMovil,
        paidAt: DateTime(2026, 12, 25),
        doctorId: 'local-demo-doc-999',
        doctorName: 'Dra. Titular',
      );
      await localRepo.upsertPayment(payment);

      final migrated = await CloudSyncService.migrateBetweenRepositories(
        localRepo: localRepo,
        cloudRepo: cloudRepo,
        fallbackDoctorId: cloudDoctor.id,
        fallbackDoctorName: cloudDoctor.displayName,
      );

      expect(migrated, 3);
      final cloudAppts = await cloudRepo.loadAppointments();
      expect(cloudAppts.length, 1);
      expect(cloudAppts.first.doctorId, 'cloud-doc-1');
      expect(cloudAppts.first.doctorName, 'Dr Francisco');

      final cloudPayments = await cloudRepo.loadPayments();
      expect(cloudPayments.length, 1);
      expect(cloudPayments.first.doctorId, 'cloud-doc-1');
      expect(cloudPayments.first.doctorName, 'Dr Francisco');
      expect(cloudPayments.first.appointmentId, isNull);
    });
  });

  group('Theme and contrast', () {
    test('ThemeController toggles cleanly between light and dark modes',
        () async {
      final themeCtrl = ThemeController(initialMode: ThemeMode.light);
      expect(themeCtrl.themeMode, ThemeMode.light);

      await themeCtrl.toggleLightDark(Brightness.light);
      expect(themeCtrl.themeMode, ThemeMode.dark);

      await themeCtrl.toggleLightDark(Brightness.dark);
      expect(themeCtrl.themeMode, ThemeMode.light);
    });

    test('Chip labels have explicit high-contrast colors in light and dark themes',
        () {
      expect(
        AppTheme.lightTheme.chipTheme.labelStyle?.color,
        AppTheme.textPrimary,
      );
      expect(
        AppTheme.lightTheme.chipTheme.secondaryLabelStyle?.color,
        AppTheme.primaryTealDark,
      );
      expect(
        AppTheme.darkTheme.chipTheme.labelStyle?.color,
        AppTheme.darkTextPrimary,
      );
    });
  });

  group('DentalAgendaApp Widget', () {
    testWidgets(
        'renders 4 tabs, doctor filter chips, autocomplete, 12h time picker, and cloud sync screen',
        (WidgetTester tester) async {
      final repo = InMemoryClinicRepository();
      final controller = ClinicController(repository: repo);
      await controller.init();

      await tester.pumpWidget(DentalAgendaApp(controller: controller));
      await tester.pumpAndSettle();

      // Las 4 pestañas principales deben estar visibles.
      expect(find.text('Agenda'), findsOneWidget);
      expect(find.text('Pacientes'), findsOneWidget);
      expect(find.text('Cuentas'), findsOneWidget);
      expect(find.text('Ajustes'), findsOneWidget);

      // Los chips de filtro por odontólogo aparecen en la Agenda (2 doctores de ejemplo).
      expect(find.text('Dra. Titular'), findsWidgets);
      expect(find.text('Dr. Odontólogo Asociado'), findsWidgets);

      // Abrir hoja modal de Nueva cita y confirmar que existe el autocompletado.
      await tester.tap(find.text('Nueva cita'));
      await tester.pumpAndSettle();
      expect(find.byType(PatientAutocompleteField), findsOneWidget);

      // Abrir el nuevo selector de hora 12h AM/PM (sin el reloj doble 24h).
      final timeButton = find.byIcon(Icons.access_time_rounded);
      await tester.ensureVisible(timeButton);
      await tester.tap(timeButton);
      await tester.pumpAndSettle();
      expect(find.byType(TimePickerSheet), findsOneWidget);
      expect(find.text('Seleccionar hora'), findsOneWidget);
      expect(find.text('Confirmar'), findsOneWidget);

      // Confirmar hora y cerrar modal de cita.
      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      // Navegar a Pacientes.
      await tester.tap(find.text('Pacientes'));
      await tester.pumpAndSettle();
      expect(find.text('María González'), findsOneWidget);

      // Navegar a Cuentas.
      await tester.tap(find.text('Cuentas'));
      await tester.pumpAndSettle();
      expect(find.text('Por cobrar'), findsOneWidget);

      // Navegar a Ajustes, verificar selector de tema y abrir Sincronización en la nube.
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      expect(find.text('Apariencia'), findsOneWidget);
      expect(find.text('Oscuro'), findsOneWidget);
      await tester.ensureVisible(find.text('Sincronización en la nube (Supabase)'));
      await tester.tap(find.text('Sincronización en la nube (Supabase)'));
      await tester.pumpAndSettle();
      expect(find.text('Paso 1: Conectar proyecto Supabase'), findsOneWidget);
    });
  });
}
