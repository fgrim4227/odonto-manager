import 'package:flutter/material.dart';

import '../controllers/clinic_controller.dart';
import '../controllers/theme_controller.dart';
import '../models/appointment.dart';
import '../models/clinic_member.dart';
import '../models/clinic_settings.dart';
import '../services/whatsapp_service.dart';
import '../theme/app_theme.dart';
import 'cloud_sync_screen.dart';

/// Ajustes del consultorio: nube multi-odontólogo (Supabase), equipo de
/// odontólogos, plantilla de WhatsApp y configuración de API Cloud automática.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.controller,
    required this.themeController,
  });

  final ClinicController controller;
  final ThemeController themeController;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _clinicNameCtrl;
  late final TextEditingController _doctorNameCtrl;
  late final TextEditingController _countryCodeCtrl;
  late final TextEditingController _templateCtrl;
  late final TextEditingController _waTemplateNameCtrl;
  bool _whatsappAutomationEnabled = false;
  int _whatsappHoursBefore = 24;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.settings;
    _clinicNameCtrl = TextEditingController(text: s.clinicName);
    _doctorNameCtrl = TextEditingController(text: s.doctorName);
    _countryCodeCtrl = TextEditingController(text: s.defaultCountryCode);
    _templateCtrl = TextEditingController(text: s.reminderTemplate);
    _waTemplateNameCtrl = TextEditingController(text: s.whatsappTemplateName);
    _whatsappAutomationEnabled = s.whatsappAutomationEnabled;
    _whatsappHoursBefore = s.whatsappHoursBefore;
  }

  @override
  void dispose() {
    _clinicNameCtrl.dispose();
    _doctorNameCtrl.dispose();
    _countryCodeCtrl.dispose();
    _templateCtrl.dispose();
    _waTemplateNameCtrl.dispose();
    super.dispose();
  }

  void _insertToken(String token) {
    final text = _templateCtrl.text;
    final selection = _templateCtrl.selection;
    final insertPos = selection.isValid ? selection.start : text.length;
    final nextText =
        text.substring(0, insertPos) + token + text.substring(insertPos);
    setState(() {
      _templateCtrl.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: insertPos + token.length),
      );
    });
  }

  Future<void> _saveSettings() async {
    setState(() => _saving = true);
    try {
      final current = widget.controller.settings;
      final next = current.copyWith(
        clinicName: _clinicNameCtrl.text.trim().isEmpty
            ? ClinicSettings.defaultClinicName
            : _clinicNameCtrl.text.trim(),
        doctorName: _doctorNameCtrl.text.trim().isEmpty
            ? ClinicSettings.defaultDoctorName
            : _doctorNameCtrl.text.trim(),
        defaultCountryCode: _countryCodeCtrl.text
                .replaceAll(RegExp(r'[^0-9]'), '')
                .isEmpty
            ? ClinicSettings.defaultCountry
            : _countryCodeCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
        reminderTemplate: _templateCtrl.text.trim().isEmpty
            ? ClinicSettings.defaultTemplate
            : _templateCtrl.text.trim(),
        whatsappAutomationEnabled: _whatsappAutomationEnabled,
        whatsappHoursBefore: _whatsappHoursBefore,
        whatsappTemplateName: _waTemplateNameCtrl.text.trim().isEmpty
            ? 'cita_recordatorio'
            : _waTemplateNameCtrl.text.trim(),
      );
      await widget.controller.updateSettings(next);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ajustes guardados correctamente.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showMemberDialog({ClinicMember? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.displayName ?? '');
    var role = existing?.role ?? ClinicRole.dentist;
    var colorValue = existing?.colorValue ??
        kDoctorPaletteColors[
            widget.controller.members.length % kDoctorPaletteColors.length];

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Text(
              existing == null ? 'Agregar odontólogo' : 'Editar integrante',
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nombre (ej: Dr. Luis Pérez)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<ClinicRole>(
                    initialValue: role,
                    decoration: const InputDecoration(labelText: 'Rol'),
                    items: ClinicRole.values
                        .map(
                          (r) => DropdownMenuItem(
                            value: r,
                            child: Text(r.label),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setDialogState(() => role = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Color en la agenda',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondaryOf(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: kDoctorPaletteColors.map((hex) {
                      final selected = colorValue == hex;
                      return GestureDetector(
                        onTap: () => setDialogState(() => colorValue = hex),
                        child: CircleAvatar(
                          radius: 15,
                          backgroundColor: Color(hex),
                          child: selected
                              ? const Icon(
                                  Icons.check_rounded,
                                  color: Colors.white,
                                  size: 16,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () {
                  if (nameCtrl.text.trim().isEmpty) return;
                  Navigator.of(context).pop(true);
                },
                child: const Text('Guardar'),
              ),
            ],
          );
        },
      ),
    );

    if (saved == true) {
      if (existing == null) {
        await widget.controller.addMember(
          displayName: nameCtrl.text.trim(),
          role: role,
          colorValue: colorValue,
        );
      } else {
        await widget.controller.updateMember(
          existing.copyWith(
            displayName: nameCtrl.text.trim(),
            role: role,
            colorValue: colorValue,
          ),
        );
      }
    }
    nameCtrl.dispose();
  }

  Future<void> _confirmRestoreDemo() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restaurar datos de ejemplo'),
        content: const Text(
          'Esto reemplazará los datos actuales por 2 odontólogos, 3 pacientes, 3 citas y 2 pagos de prueba.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.controller.resetWithDemoData();
      if (!mounted) return;
      final s = widget.controller.settings;
      setState(() {
        _clinicNameCtrl.text = s.clinicName;
        _doctorNameCtrl.text = s.doctorName;
        _countryCodeCtrl.text = s.defaultCountryCode;
        _templateCtrl.text = s.reminderTemplate;
        _waTemplateNameCtrl.text = s.whatsappTemplateName;
        _whatsappAutomationEnabled = s.whatsappAutomationEnabled;
        _whatsappHoursBefore = s.whatsappHoursBefore;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Datos de ejemplo restaurados.')),
      );
    }
  }

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Borrar todos los datos'),
        content: const Text(
          'Se eliminarán todos los pacientes, citas y pagos guardados en el repositorio activo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.dangerRed),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Borrar todo'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.controller.clearAllData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Todos los datos fueron borrados.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCloud = widget.controller.isCloudConnected;
    final members = widget.controller.members;
    final previewSettings = widget.controller.settings.copyWith(
      clinicName: _clinicNameCtrl.text.trim().isEmpty
          ? ClinicSettings.defaultClinicName
          : _clinicNameCtrl.text.trim(),
      doctorName: _doctorNameCtrl.text.trim(),
      defaultCountryCode: _countryCodeCtrl.text.trim(),
      reminderTemplate: _templateCtrl.text.trim().isEmpty
          ? ClinicSettings.defaultTemplate
          : _templateCtrl.text.trim(),
    );

    final sampleAppointment = Appointment(
      id: 'preview',
      patientId: 'preview',
      patientName: 'María González',
      patientPhone: '0414-5551234',
      startTime: DateTime.now().add(const Duration(days: 1)),
      treatment: 'Limpieza dental',
    );

    final previewMessage = WhatsAppService.buildReminderMessage(
      appointment: sampleAppointment,
      settings: previewSettings,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Apariencia',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Elige entre tema claro, oscuro o automático del sistema.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondaryOf(context),
                  ),
                ),
                const SizedBox(height: 12),
                ListenableBuilder(
                  listenable: widget.themeController,
                  builder: (context, _) {
                    return SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.system,
                          icon: Icon(Icons.brightness_auto_rounded, size: 17),
                          label: Text('Sistema'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: Icon(Icons.light_mode_rounded, size: 17),
                          label: Text('Claro'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: Icon(Icons.dark_mode_rounded, size: 17),
                          label: Text('Oscuro'),
                        ),
                      ],
                      selected: {widget.themeController.themeMode},
                      onSelectionChanged: (selection) {
                        widget.themeController.setThemeMode(selection.first);
                      },
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          color: isCloud
              ? AppTheme.tealSoftOf(context)
              : AppTheme.cardOf(context),
          child: ListTile(
            contentPadding: const EdgeInsets.all(14),
            leading: CircleAvatar(
              backgroundColor:
                  isCloud ? AppTheme.primaryTeal : Colors.grey.shade300,
              foregroundColor: isCloud ? Colors.white : AppTheme.textPrimary,
              child: Icon(
                isCloud ? Icons.cloud_done_rounded : Icons.cloud_off_outlined,
              ),
            ),
            title: Text(
              isCloud
                  ? 'Nube Supabase conectada'
                  : 'Sincronización en la nube (Supabase)',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              isCloud
                  ? 'Pacientes, citas y capturas sincronizados en tiempo real entre odontólogos.'
                  : 'Conecta Supabase para compartir pacientes con otro odontólogo y activar envíos automáticos.',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CloudSyncScreen(
                    controller: widget.controller,
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Equipo del consultorio',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _showMemberDialog(),
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                      label: const Text('Agregar'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Asigna cada cita y pago al odontólogo correspondiente para ver agendas por separado o en conjunto.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                if (members.isEmpty)
                  const Text(
                    'Aún no hay odontólogos registrados.',
                    style: TextStyle(color: AppTheme.textSecondary),
                  )
                else
                  ...members.map((m) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: m.color,
                        foregroundColor: Colors.white,
                        child: Text(
                          m.initials,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      title: Text(
                        m.displayName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(m.role.label),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Editar',
                            icon: const Icon(Icons.edit_outlined, size: 20),
                            onPressed: () => _showMemberDialog(existing: m),
                          ),
                          if (members.length > 1)
                            IconButton(
                              tooltip: 'Quitar',
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: AppTheme.dangerRed,
                              ),
                              onPressed: () =>
                                  widget.controller.deleteMember(m.id),
                            ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Perfil del consultorio',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _clinicNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nombre del consultorio',
                    prefixIcon: Icon(Icons.local_hospital_outlined),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _doctorNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nombre de la doctora / doctor',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _countryCodeCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Código de país para WhatsApp',
                    hintText: 'Ej: 58 (Venezuela), 57 (Colombia), 34 (España)',
                    prefixIcon: Icon(Icons.public_rounded),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: AppTheme.whatsAppDark,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'WhatsApp Business Cloud API (Automático)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Enviar recordatorios automáticos',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    isCloud
                        ? 'Usa las Edge Functions de Supabase y Meta Cloud API.'
                        : 'Activa Supabase primero para habilitar el envío automático desde la nube.',
                    style: const TextStyle(fontSize: 12),
                  ),
                  value: _whatsappAutomationEnabled,
                  onChanged: (value) =>
                      setState(() => _whatsappAutomationEnabled = value),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Anticipación del recordatorio:',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [12, 24, 48].map((hours) {
                    return ChoiceChip(
                      label: Text('$hours h antes'),
                      selected: _whatsappHoursBefore == hours,
                      onSelected: (_) =>
                          setState(() => _whatsappHoursBefore = hours),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _waTemplateNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nombre de plantilla aprobada en Meta',
                    hintText: 'Ej: cita_recordatorio',
                    prefixIcon: Icon(Icons.description_outlined),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Plantilla de recordatorio manual (wa.me)',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Toca una etiqueta para insertarla automáticamente:',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: const [
                    '{paciente}',
                    '{tratamiento}',
                    '{fecha}',
                    '{hora}',
                    '{consultorio}',
                  ].map((token) {
                    return ActionChip(
                      label: Text(
                        token,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.tealStrongOf(context),
                        ),
                      ),
                      backgroundColor: AppTheme.tealSoftOf(context),
                      onPressed: () => _insertToken(token),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _templateCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Mensaje de confirmación',
                    alignLabelWithHint: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Vista previa',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.whatsAppBubbleBgOf(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppTheme.whatsAppDark.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    previewMessage,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppTheme.textPrimaryOf(context),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _saving ? null : _saveSettings,
                  icon: const Icon(Icons.save_rounded),
                  label: const Text('Guardar ajustes'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Gestión de datos',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _confirmRestoreDemo,
                  icon: const Icon(Icons.restore_rounded),
                  label: const Text('Restaurar datos de ejemplo'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.dangerRed,
                    side: const BorderSide(color: AppTheme.dangerRed),
                  ),
                  onPressed: _confirmClearAll,
                  icon: const Icon(Icons.delete_sweep_outlined),
                  label: const Text('Borrar todos los datos'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
