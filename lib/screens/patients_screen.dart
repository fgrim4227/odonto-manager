import 'package:flutter/material.dart';

import '../controllers/clinic_controller.dart';
import '../models/patient.dart';
import '../services/whatsapp_service.dart';
import '../theme/app_theme.dart';
import '../widgets/patient_form_sheet.dart';
import 'patient_detail_screen.dart';

/// Directorio buscable de pacientes registrados en el consultorio.
class PatientsScreen extends StatefulWidget {
  const PatientsScreen({
    super.key,
    required this.controller,
    this.whatsAppService = const WhatsAppService(),
  });

  final ClinicController controller;
  final WhatsAppService whatsAppService;

  @override
  State<PatientsScreen> createState() => _PatientsScreenState();
}

class _PatientsScreenState extends State<PatientsScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openWhatsApp(Patient patient) async {
    if (patient.phone.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Este paciente no tiene teléfono guardado.'),
        ),
      );
      return;
    }
    await widget.whatsAppService.openDirectChat(
      phone: patient.phone,
      defaultCountryCode: widget.controller.settings.defaultCountryCode,
      message:
          'Hola ${patient.fullName.split(' ').first}, te saludamos de ${widget.controller.settings.clinicName}.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final results = widget.controller.searchPatients(_query);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: 'Buscar por nombre, teléfono o cédula...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    )
                  : null,
            ),
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Row(
            children: [
              Text(
                results.length == 1
                    ? '1 paciente'
                    : '${results.length} pacientes',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondaryOf(context),
                  fontSize: 13,
                ),
              ),
              const Spacer(),
              if (widget.controller.patients.isNotEmpty && _query.isNotEmpty)
                Text(
                  'de ${widget.controller.patients.length} en total',
                  style: TextStyle(
                    color: AppTheme.textSecondaryOf(context),
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: results.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.people_outline_rounded,
                          size: 48,
                          color: AppTheme.tealOf(context).withValues(alpha: 0.55),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _query.isEmpty
                              ? 'Aún no hay pacientes registrados'
                              : 'No se encontraron pacientes',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Toca "Nuevo paciente" o agenda una cita para agregarlos.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppTheme.textSecondaryOf(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
                  itemCount: results.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final patient = results[index];
                    final apptCount = widget.controller
                        .appointmentsForPatient(patient.id)
                        .length;
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: AppTheme.tealSoftOf(context),
                          foregroundColor: AppTheme.tealStrongOf(context),
                          child: Text(
                            patient.initials,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                patient.fullName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (patient.hasAllergies) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.warningBgOf(context),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Alerta',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.warningTextOf(context),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        subtitle: Text(
                          [
                            if (patient.phone.isNotEmpty) patient.phone,
                            apptCount == 1 ? '1 cita' : '$apptCount citas',
                          ].join(' • '),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Abrir WhatsApp',
                              icon: const Icon(
                                Icons.chat_rounded,
                                color: AppTheme.whatsAppDark,
                              ),
                              onPressed: () => _openWhatsApp(patient),
                            ),
                            IconButton(
                              tooltip: 'Editar',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () {
                                PatientFormSheet.show(
                                  context,
                                  controller: widget.controller,
                                  existingPatient: patient,
                                );
                              },
                            ),
                          ],
                        ),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => PatientDetailScreen(
                                controller: widget.controller,
                                patientId: patient.id,
                                whatsAppService: widget.whatsAppService,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
