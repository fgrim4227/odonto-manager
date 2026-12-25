import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'config/supabase_config.dart';
import 'controllers/clinic_controller.dart';
import 'controllers/theme_controller.dart';
import 'data/clinic_repository.dart';
import 'data/local_clinic_repository.dart';
import 'data/supabase_clinic_repository.dart';
import 'screens/home_shell.dart';
import 'services/cloud_sync_service.dart';
import 'theme/app_theme.dart';

/// Punto de entrada de la aplicación.
///
/// 1. Prepara el idioma español para fechas y calendarios.
/// 2. Carga el tema preferido (Sistema / Claro / Oscuro).
/// 3. Intenta reconectar a Supabase si el usuario ya inició sesión;
///    de lo contrario arranca limpiamente en **Modo Local**.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_ES', null);

  final themeController = ThemeController();
  await themeController.init();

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

  runApp(
    DentalAgendaApp(
      controller: controller,
      themeController: themeController,
    ),
  );
}

class DentalAgendaApp extends StatefulWidget {
  const DentalAgendaApp({
    super.key,
    required this.controller,
    this.themeController,
  });

  final ClinicController controller;
  final ThemeController? themeController;

  @override
  State<DentalAgendaApp> createState() => _DentalAgendaAppState();
}

class _DentalAgendaAppState extends State<DentalAgendaApp> {
  late final ThemeController _effectiveThemeController;
  late final bool _ownsThemeController;

  @override
  void initState() {
    super.initState();
    _ownsThemeController = widget.themeController == null;
    _effectiveThemeController = widget.themeController ?? ThemeController();
  }

  @override
  void dispose() {
    if (_ownsThemeController) {
      _effectiveThemeController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _effectiveThemeController,
      builder: (context, _) {
        return MaterialApp(
          title: 'Agenda Dental',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: _effectiveThemeController.themeMode,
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
          home: HomeShell(
            controller: widget.controller,
            themeController: _effectiveThemeController,
          ),
        );
      },
    );
  }
}
