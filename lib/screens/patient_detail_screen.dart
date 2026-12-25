import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../controllers/clinic_controller.dart';
import '../models/appointment.dart';
import '../models/patient.dart';
import '../models/payment.dart';
import '../services/whatsapp_service.dart';
import '../theme/app_theme.dart';
import '../widgets/appointment_form_sheet.dart';
import '../widgets/patient_form_sheet.dart';
import '../widgets/payment_form_sheet.dart';
import '../widgets/receipt_image.dart';
import '../widgets/receipt_viewer_dialog.dart';

/// Expediente detallado de un paciente: datos, alertas médicas, historial de citas
/// y pagos con capturas de comprobantes.
class PatientDetailScreen extends StatelessWidget {
  const PatientDetailScreen({
    super.key,
    required this.controller,
    required this.patientId,
    this.whatsAppService = const WhatsAppService(),
  });

  final ClinicController controller;
  final String patientId;
  final WhatsAppService whatsAppService;

  Future<void> _openWhatsApp(BuildContext context, Patient patient) async {
    if (patient.phone.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Agrega un teléfono al paciente para abrir WhatsApp.'),
        ),
      );
      return;
    }
    await whatsAppService.openDirectChat(
      phone: patient.phone,
      defaultCountryCode: controller.settings.defaultCountryCode,
      message:
          'Hola ${patient.fullName.split(' ').first}, te saludamos de ${controller.settings.clinicName}.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final patient = controller.findPatientById(patientId);
        if (patient == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Paciente')),
            body: const Center(child: Text('Paciente no encontrado.')),
          );
        }

        final appointments = controller.appointmentsForPatient(patient.id);
        final payments = controller.paymentsForPatient(patient.id);
        final totalPaid =
            payments.fold<double>(0, (sum, p) => sum + p.amountUsd);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Expediente'),
            actions: [
              IconButton(
                tooltip: 'Editar paciente',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () {
                  PatientFormSheet.show(
                    context,
                    controller: controller,
                    existingPatient: patient,
                  );
                },
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 28,
                                backgroundColor: AppTheme.primaryTeal,
                                foregroundColor: Colors.white,
                                child: Text(
                                  patient.initials,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      patient.fullName,
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (patient.phone.isNotEmpty)
                                      Text(
                                        patient.phone,
                                        style: const TextStyle(
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    if (patient.documentId.isNotEmpty)
                                      Text(
                                        'Documento: ${patient.documentId}',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (patient.hasAllergies) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.warningBgOf(context),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.warning_amber_rounded,
                                  color: AppTheme.warningTextOf(context),
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Alerta médica / Alergias: ${patient.allergies}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.warningTextOf(context),
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            ),
                          ],
                          if (patient.notes.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                patient.notes,
                                style: const TextStyle(
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppTheme.whatsAppDark,
                                ),
                                onPressed: () =>
                                    _openWhatsApp(context, patient),
                                icon: const Icon(Icons.chat_rounded, size: 17),
                                label: const Text('WhatsApp'),
                              ),
                              FilledButton.tonalIcon(
                                onPressed: () {
                                  AppointmentFormSheet.show(
                                    context,
                                    controller: controller,
                                    initialDate: DateTime.now(),
                                    preselectedPatient: patient,
                                  );
                                },
                                icon: const Icon(
                                  Icons.event_available_rounded,
                                  size: 17,
                                ),
                                label: const Text('Agendar cita'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () {
                                  PaymentFormSheet.show(
                                    context,
                                    controller: controller,
                                    initialPatient: patient,
                                  );
                                },
                                icon: const Icon(
                                  Icons.payments_outlined,
                                  size: 17,
                                ),
                                label: const Text('Registrar pago'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Text(
                        'Historial de citas',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${appointments.length}',
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (appointments.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Aún no tiene citas registradas.',
                          style: TextStyle(color: AppTheme.textSecondary),
                        ),
                      ),
                    )
                  else
                    ...appointments.map((a) {
                      final dateText = DateFormat(
                        "EEE d MMM yyyy • h:mm a",
                        'es_ES',
                      ).format(a.startTime);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: a.status.backgroundColor,
                              child: Icon(
                                a.status.icon,
                                color: a.status.color,
                                size: 18,
                              ),
                            ),
                            title: Text(
                              a.treatment,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              [
                                dateText,
                                if (a.doctorName.isNotEmpty) a.doctorName,
                                a.status.label,
                              ].join(' • '),
                            ),
                            trailing: a.estimatedCost > 0
                                ? Text(
                                    formatUsd(a.estimatedCost),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.primaryTealDark,
                                    ),
                                  )
                                : null,
                            onTap: () {
                              AppointmentFormSheet.show(
                                context,
                                controller: controller,
                                initialDate: a.startTime,
                                existingAppointment: a,
                              );
                            },
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Text(
                        'Pagos y comprobantes',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Total: ${formatUsd(totalPaid)}',
                        style: const TextStyle(
                          color: AppTheme.primaryTealDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (payments.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Aún no tiene pagos registrados.',
                          style: TextStyle(color: AppTheme.textSecondary),
                        ),
                      ),
                    )
                  else
                    ...payments.map((pay) {
                      final dateText =
                          DateFormat("d MMM yyyy", 'es_ES').format(pay.paidAt);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            leading: pay.hasReceipt
                                ? GestureDetector(
                                    onTap: () =>
                                        ReceiptViewerDialog.show(context, pay),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: ReceiptImage(
                                        payment: pay,
                                        width: 44,
                                        height: 44,
                                      ),
                                    ),
                                  )
                                : CircleAvatar(
                                    backgroundColor: AppTheme.primaryTealSoft,
                                    child: Icon(
                                      pay.method.icon,
                                      color: AppTheme.primaryTeal,
                                      size: 18,
                                    ),
                                  ),
                            title: Text(
                              '${formatUsd(pay.amountUsd)} • ${pay.method.label}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              [
                                dateText,
                                if (pay.doctorName.isNotEmpty) pay.doctorName,
                                if (pay.reference.isNotEmpty)
                                  'Ref: ${pay.reference}',
                              ].join(' • '),
                            ),
                        trailing: pay.hasReceipt
                                ? IconButton(
                                    tooltip: 'Ver captura',
                                    icon: const Icon(Icons.zoom_in_rounded),
                                    onPressed: () =>
                                        ReceiptViewerDialog.show(context, pay),
                                  )
                                : null,
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
          ),
        );
      },
    );
  }
}
