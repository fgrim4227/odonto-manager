import 'package:flutter/material.dart';

import '../controllers/clinic_controller.dart';
import '../controllers/theme_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/appointment_form_sheet.dart';
import '../widgets/patient_form_sheet.dart';
import '../widgets/payment_form_sheet.dart';
import 'agenda_screen.dart';
import 'cloud_sync_screen.dart';
import 'finances_screen.dart';
import 'patients_screen.dart';
import 'settings_screen.dart';

/// Contenedor principal con barra inferior de navegación, toggle de modo oscuro,
/// indicador de nube y botón flotante contextual.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.controller,
    required this.themeController,
  });

  final ClinicController controller;
  final ThemeController themeController;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;
  DateTime _selectedDay = DateTime.now();

  String get _title {
    switch (_currentIndex) {
      case 0:
        return widget.controller.settings.clinicName;
      case 1:
        return 'Pacientes';
      case 2:
        return 'Cuentas y pagos';
      case 3:
        return 'Ajustes';
      default:
        return widget.controller.settings.clinicName;
    }
  }

  Widget? _buildFab(BuildContext context) {
    final bg = AppTheme.isDark(context)
        ? AppTheme.darkPrimaryTealButton
        : AppTheme.primaryTeal;

    switch (_currentIndex) {
      case 0:
        return FloatingActionButton.extended(
          backgroundColor: bg,
          foregroundColor: Colors.white,
          onPressed: () {
            AppointmentFormSheet.show(
              context,
              controller: widget.controller,
              initialDate: _selectedDay,
            );
          },
          icon: const Icon(Icons.add_rounded),
          label: const Text('Nueva cita'),
        );
      case 1:
        return FloatingActionButton.extended(
          backgroundColor: bg,
          foregroundColor: Colors.white,
          onPressed: () {
            PatientFormSheet.show(
              context,
              controller: widget.controller,
            );
          },
          icon: const Icon(Icons.person_add_rounded),
          label: const Text('Nuevo paciente'),
        );
      case 2:
        return FloatingActionButton.extended(
          backgroundColor: bg,
          foregroundColor: Colors.white,
          onPressed: () {
            PaymentFormSheet.show(
              context,
              controller: widget.controller,
            );
          },
          icon: const Icon(Icons.add_card_rounded),
          label: const Text('Registrar pago'),
        );
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final isCloud = controller.isCloudConnected;
        final isDark = AppTheme.isDark(context);
        final teal = AppTheme.tealOf(context);
        final tealSoft = AppTheme.tealSoftOf(context);
        final textSecondary = AppTheme.textSecondaryOf(context);

        Widget body;
        if (controller.isLoading) {
          body = const Center(child: CircularProgressIndicator());
        } else {
          final screens = [
            AgendaScreen(
              controller: controller,
              selectedDay: _selectedDay,
              onDaySelected: (day) => setState(() => _selectedDay = day),
            ),
            PatientsScreen(controller: controller),
            FinancesScreen(controller: controller),
            SettingsScreen(
              controller: controller,
              themeController: widget.themeController,
            ),
          ];
          body = IndexedStack(
            index: _currentIndex,
            children: screens,
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                if (_currentIndex == 0) ...[
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: tealSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.medical_services_rounded,
                      color: teal,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(
                    _title,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            actions: [
              if (_currentIndex == 0)
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: teal),
                  onPressed: () => setState(() => _selectedDay = DateTime.now()),
                  icon: const Icon(Icons.today_rounded, size: 18),
                  label: const Text('Hoy'),
                ),
              IconButton(
                tooltip: isDark ? 'Cambiar a modo claro' : 'Cambiar a modo oscuro',
                icon: Icon(
                  isDark ? Icons.light_mode_rounded : Icons.dark_mode_outlined,
                  color: isDark ? const Color(0xFFFDE68A) : textSecondary,
                ),
                onPressed: () => widget.themeController.toggleLightDark(
                  MediaQuery.platformBrightnessOf(context),
                ),
              ),
              IconButton(
                tooltip: isCloud
                    ? 'Sincronizado con Supabase'
                    : 'Modo local (toca para conectar nube)',
                icon: Icon(
                  isCloud ? Icons.cloud_done_rounded : Icons.cloud_off_outlined,
                  color: isCloud ? teal : textSecondary,
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CloudSyncScreen(controller: controller),
                    ),
                  );
                },
              ),
            ],
          ),
          body: Column(
            children: [
              if (controller.storageError != null)
                MaterialBanner(
                  backgroundColor: AppTheme.warningBgOf(context),
                  content: Text(
                    controller.storageError!,
                    style: TextStyle(color: AppTheme.warningTextOf(context)),
                  ),
                  actions: [
                    TextButton(
                      onPressed: controller.clearStorageError,
                      child: const Text('Entendido'),
                    ),
                  ],
                ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 960),
                    child: body,
                  ),
                ),
              ),
            ],
          ),
          floatingActionButton: controller.isLoading ? null : _buildFab(context),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: (index) =>
                setState(() => _currentIndex = index),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month_rounded),
                label: 'Agenda',
              ),
              NavigationDestination(
                icon: Icon(Icons.people_outline_rounded),
                selectedIcon: Icon(Icons.people_rounded),
                label: 'Pacientes',
              ),
              NavigationDestination(
                icon: Icon(Icons.account_balance_wallet_outlined),
                selectedIcon: Icon(Icons.account_balance_wallet_rounded),
                label: 'Cuentas',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings_rounded),
                label: 'Ajustes',
              ),
            ],
          ),
        );
      },
    );
  }
}
