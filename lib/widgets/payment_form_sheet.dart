import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../controllers/clinic_controller.dart';
import '../models/appointment.dart';
import '../models/clinic_member.dart';
import '../models/patient.dart';
import '../models/payment.dart';
import '../theme/app_theme.dart';
import 'patient_autocomplete_field.dart';

/// Hoja modal para registrar un pago o abono y adjuntar la captura del comprobante.
class PaymentFormSheet extends StatefulWidget {
  const PaymentFormSheet({
    super.key,
    required this.controller,
    this.initialPatient,
    this.initialAppointment,
  });

  final ClinicController controller;
  final Patient? initialPatient;
  final Appointment? initialAppointment;

  static Future<bool?> show(
    BuildContext context, {
    required ClinicController controller,
    Patient? initialPatient,
    Appointment? initialAppointment,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => PaymentFormSheet(
        controller: controller,
        initialPatient: initialPatient,
        initialAppointment: initialAppointment,
      ),
    );
  }

  @override
  State<PaymentFormSheet> createState() => _PaymentFormSheetState();
}

class _PaymentFormSheetState extends State<PaymentFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _referenceCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _picker = ImagePicker();

  Patient? _selectedPatient;
  String _typedPatientName = '';
  String? _selectedAppointmentId;
  String _selectedDoctorId = '';
  String _selectedDoctorName = '';
  PaymentMethod _method = PaymentMethod.pagoMovil;
  DateTime _paidAt = DateTime.now();
  Uint8List? _receiptBytes;
  String? _receiptBase64;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedPatient = widget.initialPatient;
    _typedPatientName = widget.initialPatient?.fullName ??
        widget.initialAppointment?.patientName ??
        '';
    if (widget.initialAppointment != null) {
      final appt = widget.initialAppointment!;
      _selectedAppointmentId = appt.id;
      _selectedPatient ??= widget.controller.findPatientById(appt.patientId);
      _selectedDoctorId = appt.doctorId;
      _selectedDoctorName = appt.doctorName;
      final alreadyPaid = widget.controller.totalPaidForAppointment(appt.id);
      final remaining = appt.estimatedCost - alreadyPaid;
      if (remaining > 0) {
        _amountCtrl.text = remaining == remaining.roundToDouble()
            ? remaining.toStringAsFixed(0)
            : remaining.toStringAsFixed(2);
      }
    } else if (widget.controller.activeMembers.isNotEmpty) {
      final preferred = (widget.controller.selectedDoctorFilterId != null
              ? widget.controller
                  .findMemberById(widget.controller.selectedDoctorFilterId!)
              : null) ??
          widget.controller.activeMembers.first;
      _selectedDoctorId = preferred.id;
      _selectedDoctorName = preferred.displayName;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _referenceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickReceipt(ImageSource source) async {
    try {
      // Comprimimos la imagen para ahorrar memoria en localStorage/dispositivo.
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 65,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      setState(() {
        _receiptBytes = bytes;
        _receiptBase64 = base64Encode(bytes);
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo cargar la imagen: $e')),
        );
      }
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _paidAt,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
      locale: const Locale('es', 'ES'),
    );
    if (picked != null) {
      setState(() {
        _paidAt = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _paidAt.hour,
          _paidAt.minute,
        );
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final rawAmount = _amountCtrl.text.trim().replaceAll(',', '.');
    final amount = double.tryParse(rawAmount) ?? 0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El monto del pago debe ser mayor a 0.')),
      );
      return;
    }

    if (_selectedPatient == null && _typedPatientName.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona o escribe el paciente.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      Patient? patient = _selectedPatient;
      String patientId;
      String patientName;

      if (patient != null) {
        patientId = patient.id;
        patientName = patient.fullName;
      } else {
        patient = await widget.controller.addPatient(
          fullName: _typedPatientName.trim(),
          phone: '',
        );
        patientId = patient.id;
        patientName = patient.fullName;
      }

      final ok = await widget.controller.addPayment(
        patientId: patientId,
        patientName: patientName,
        appointmentId: _selectedAppointmentId,
        amountUsd: amount,
        method: _method,
        reference: _referenceCtrl.text.trim(),
        paidAt: _paidAt,
        notes: _notesCtrl.text.trim(),
        receiptImageBase64: _receiptBase64,
        doctorId: _selectedDoctorId,
        doctorName: _selectedDoctorName,
      );

      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop(true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerRed,
            content: Text(
              widget.controller.storageError ??
                  'No se pudo guardar el pago. Intenta con una captura más liviana.',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final dateLabel = DateFormat("d 'de' MMM, yyyy", 'es_ES').format(_paidAt);
    final patientAppointments = _selectedPatient != null
        ? widget.controller.appointmentsForPatient(_selectedPatient!.id)
        : const <Appointment>[];

    final lockedPatient = widget.initialPatient != null;
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final teal = AppTheme.tealOf(context);
    final tealSoft = AppTheme.tealSoftOf(context);
    final border = AppTheme.borderOf(context);
    final surfaceBg = AppTheme.surfaceOf(context);

    return SafeArea(
      top: false,
      child: Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: textSecondary.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Registrar pago',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              if (lockedPatient)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tealSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.person_rounded,
                        color: teal,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.initialPatient!.fullName,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else if (_selectedPatient != null)
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: tealSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: AppTheme.isDark(context)
                            ? AppTheme.darkPrimaryTealButton
                            : AppTheme.primaryTeal,
                        foregroundColor: Colors.white,
                        child: Text(
                          _selectedPatient!.initials,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _selectedPatient!.fullName,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _selectedPatient = null;
                            _selectedAppointmentId = null;
                            _typedPatientName = '';
                          });
                        },
                        child: const Text('Cambiar'),
                      ),
                    ],
                  ),
                )
              else
                PatientAutocompleteField(
                  patients: widget.controller.patients,
                  initialText: _typedPatientName,
                  labelText: 'Paciente *',
                  onPatientSelected: (p) {
                    setState(() {
                      _selectedPatient = p;
                      _typedPatientName = p.fullName;
                      _selectedAppointmentId = null;
                    });
                  },
                  onTextChanged: (value) {
                    _typedPatientName = value;
                  },
                  validator: (value) {
                    if (_selectedPatient == null &&
                        (value == null || value.trim().isEmpty)) {
                      return 'Selecciona o escribe el paciente';
                    }
                    return null;
                  },
                ),
              if (patientAppointments.isNotEmpty) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: patientAppointments
                          .any((a) => a.id == _selectedAppointmentId)
                      ? _selectedAppointmentId
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Asociar a cita (opcional)',
                    prefixIcon: Icon(Icons.event_note_rounded),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Sin cita específica (abono general)'),
                    ),
                    ...patientAppointments.map((a) {
                      final label =
                          '${DateFormat('d MMM', 'es_ES').format(a.startTime)} • ${a.treatment}';
                      return DropdownMenuItem<String?>(
                        value: a.id,
                        child: Text(
                          a.estimatedCost > 0
                              ? '$label (${formatUsd(a.estimatedCost)})'
                              : label,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }),
                  ],
                  onChanged: (value) {
                    setState(() => _selectedAppointmentId = value);
                    if (value != null) {
                      final appt =
                          patientAppointments.firstWhere((a) => a.id == value);
                      if (appt.doctorId.isNotEmpty) {
                        setState(() {
                          _selectedDoctorId = appt.doctorId;
                          _selectedDoctorName = appt.doctorName;
                        });
                      }
                      if (_amountCtrl.text.trim().isEmpty) {
                        final paid =
                            widget.controller.totalPaidForAppointment(appt.id);
                        final remaining = appt.estimatedCost - paid;
                        if (remaining > 0) {
                          _amountCtrl.text =
                              remaining == remaining.roundToDouble()
                                  ? remaining.toStringAsFixed(0)
                                  : remaining.toStringAsFixed(2);
                        }
                      }
                    }
                  },
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _amountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Monto (USD) *',
                        hintText: 'Ej: 35',
                        prefixIcon: Icon(Icons.attach_money_rounded),
                      ),
                      validator: (value) {
                        final parsed = double.tryParse(
                          (value ?? '').trim().replaceAll(',', '.'),
                        );
                        if (parsed == null || parsed <= 0) {
                          return 'Monto inválido';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today_rounded, size: 16),
                      label: Text(
                        dateLabel,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (widget.controller.activeMembers.length > 1) ...[
                Text(
                  'Odontólogo (opcional)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: widget.controller.activeMembers.map((ClinicMember m) {
                    final selected = _selectedDoctorId == m.id;
                    return ChoiceChip(
                      avatar: CircleAvatar(
                        radius: 6,
                        backgroundColor: m.color,
                      ),
                      label: Text(m.displayName),
                      selected: selected,
                      onSelected: (_) => setState(() {
                        _selectedDoctorId = m.id;
                        _selectedDoctorName = m.displayName;
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
              ],
              Text(
                'Método de pago',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: PaymentMethod.values.map((m) {
                  final selected = _method == m;
                  return ChoiceChip(
                    avatar: Icon(m.icon, size: 16),
                    label: Text(m.label),
                    selected: selected,
                    onSelected: (_) => setState(() => _method = m),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _referenceCtrl,
                decoration: const InputDecoration(
                  labelText: 'Número de referencia (opcional)',
                  hintText: 'Ej: 849201',
                  prefixIcon: Icon(Icons.tag_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Notas (opcional)',
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Captura / Comprobante de pago',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              if (_receiptBytes != null)
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: surfaceBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border),
                  ),
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(
                          _receiptBytes!,
                          height: 170,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed: () => _pickReceipt(ImageSource.gallery),
                            icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                            label: const Text('Cambiar'),
                          ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: AppTheme.dangerRed,
                            ),
                            onPressed: () {
                              setState(() {
                                _receiptBytes = null;
                                _receiptBase64 = null;
                              });
                            },
                            icon: const Icon(Icons.delete_outline_rounded, size: 18),
                            label: const Text('Quitar'),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _pickReceipt(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('Adjuntar captura'),
                    ),
                    if (!kIsWeb)
                      OutlinedButton.icon(
                        onPressed: () => _pickReceipt(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_outlined, size: 18),
                        label: const Text('Tomar foto'),
                      ),
                  ],
                ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check_circle_outline_rounded),
                label: const Text('Guardar pago'),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}
