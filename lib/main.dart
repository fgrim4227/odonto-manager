import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'config/supabase_config.dart';
import 'controllers/clinic_controller.dart';
import 'data/clinic_repository.dart';
import 'data/local_clinic_repository.dart';
import 'data/supabase_clinic_repository.dart';
import 'screens/home_shell.dart';
import 'services/cloud_sync_service.dart';
import 'theme/app_theme.dart';

/// Punto de entrada de la aplicación.
///
/// 1. Prepara el idioma español para fechas y calendarios.
/// 2. Intenta reconectar a Supabase si el usuario ya configuró su proyecto y tiene
///    sesión activa; de lo contrario arranca limpiamente en **Modo Local**.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_ES', null);

  ClinicRepository repository = LocalClinicRepository();
  String? currentMemberId;

  try {
    final config = await SupabaseConfig.load();
    if (config.isConfigured) {
      final initialized = await SupabaseBootstrap.ensureInitialized(config);
      final client = SupabaseBootstrap.maybeClient;
      if (initialized && client != null && client.auth.currentUser != null) {
        final service = CloudSyncService(client);
        final membership = await service.fetchMyMembership();
        if (membership != null) {
          repository = SupabaseClinicRepository(
            client: client,
            clinicId: membership.clinicId,
            currentUserId: client.auth.currentUser?.id,
          );
          currentMemberId = membership.memberId;
        }
      }
    }
  } catch (_) {
    // Si no hay conexión o la sesión expiró, iniciamos sin errores en modo local.
    repository = LocalClinicRepository();
  }

  final controller = ClinicController(
    repository: repository,
    currentMemberId: currentMemberId,
  );
  await controller.init();

  runApp(DentalAgendaApp(controller: controller));
}

class DentalAgendaApp extends StatelessWidget {
  const DentalAgendaApp({
    super.key,
    required this.controller,
  });

  final ClinicController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Agenda Dental',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      locale: const Locale('es', 'ES'),
      supportedLocales: const [
        Locale('es', 'ES'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: HomeShell(controller: controller),
    );
  }
}
