import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../controllers/clinic_controller.dart';
import '../models/appointment.dart';
import '../models/clinic_member.dart';
import '../models/patient.dart';
import '../theme/app_theme.dart';
import 'patient_autocomplete_field.dart';
import 'time_picker_sheet.dart';

/// Formulario para agendar o editar una cita odontológica.
///
/// Incluye:
/// - Autocompletado de pacientes ya registrados (o creación rápida en el momento).
/// - Selección rápida de tratamientos comunes.
/// - Detector en vivo de cruces de horario con otras citas del día.
class AppointmentFormSheet extends StatefulWidget {
  const AppointmentFormSheet({
    super.key,
    required this.controller,
    required this.initialDate,
    this.existingAppointment,
    this.preselectedPatient,
  });

  final ClinicController controller;
  final DateTime initialDate;
  final Appointment? existingAppointment;
  final Patient? preselectedPatient;

  static Future<Appointment?> show(
    BuildContext context, {
    required ClinicController controller,
    required DateTime initialDate,
    Appointment? existingAppointment,
    Patient? preselectedPatient,
  }) {
    return showModalBottomSheet<Appointment>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AppointmentFormSheet(
        controller: controller,
        initialDate: initialDate,
        existingAppointment: existingAppointment,
        preselectedPatient: preselectedPatient,
      ),
    );
  }

  @override
  State<AppointmentFormSheet> createState() => _AppointmentFormSheetState();
}

class _AppointmentFormSheetState extends State<AppointmentFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _newPhoneCtrl = TextEditingController();
  final _newAllergiesCtrl = TextEditingController();
  final _treatmentCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  Patient? _selectedPatient;
  String _typedPatientName = '';
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  int _durationMinutes = 45;
  String _selectedDoctorId = '';
  String _selectedDoctorName = '';
  bool _saving = false;

  bool get _isEditing => widget.existingAppointment != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingAppointment;
    final activeMembers = widget.controller.activeMembers;
    if (existing != null) {
      _selectedPatient = widget.controller.findPatientById(existing.patientId);
      _typedPatientName = existing.patientName;
      _newPhoneCtrl.text = existing.patientPhone;
      _treatmentCtrl.text = existing.treatment;
      _costCtrl.text = existing.estimatedCost > 0
          ? existing.estimatedCost.toStringAsFixed(
              existing.estimatedCost == existing.estimatedCost.roundToDouble()
                  ? 0
                  : 2,
            )
          : '';
      _notesCtrl.text = existing.notes;
      _selectedDate = DateTime(
        existing.startTime.year,
        existing.startTime.month,
        existing.startTime.day,
      );
      _selectedTime = TimeOfDay.fromDateTime(existing.startTime);
      _durationMinutes = existing.durationMinutes;
      _selectedDoctorId = existing.doctorId;
      _selectedDoctorName = existing.doctorName;
    } else {
      _selectedPatient = widget.preselectedPatient;
      _typedPatientName = widget.preselectedPatient?.fullName ?? '';
      _newPhoneCtrl.text = widget.preselectedPatient?.phone ?? '';
      _treatmentCtrl.text = kCommonTreatments.first;
      _selectedDate = DateTime(
        widget.initialDate.year,
        widget.initialDate.month,
        widget.initialDate.day,
      );
      _selectedTime = const TimeOfDay(hour: 9, minute: 0);

      final preselectedDoctor = (widget.controller.selectedDoctorFilterId != null
              ? widget.controller
                  .findMemberById(widget.controller.selectedDoctorFilterId!)
              : null) ??
          (widget.controller.currentMemberId != null
              ? widget.controller
                  .findMemberById(widget.controller.currentMemberId!)
              : null) ??
          (activeMembers.isNotEmpty ? activeMembers.first : null);
      if (preselectedDoctor != null) {
        _selectedDoctorId = preselectedDoctor.id;
        _selectedDoctorName = preselectedDoctor.displayName;
      }
    }
  }

  @override
  void dispose() {
    _newPhoneCtrl.dispose();
    _newAllergiesCtrl.dispose();
    _treatmentCtrl.dispose();
    _costCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  DateTime get _startDateTime => DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

  List<Appointment> get _conflicts => widget.controller.findConflicts(
        _startDateTime,
        _durationMinutes,
        doctorId: _selectedDoctorId,
        excludeAppointmentId: widget.existingAppointment?.id,
      );

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
      locale: const Locale('es', 'ES'),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await TimePickerSheet.show(
      context,
      initialTime: _selectedTime,
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final rawCost = _costCtrl.text.trim().replaceAll(',', '.');
    final cost = rawCost.isEmpty ? 0.0 : (double.tryParse(rawCost) ?? -1);
    if (cost < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa un costo válido (ej: 35 o 35.50).')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      Patient patient;
      if (_selectedPatient != null) {
        patient = _selectedPatient!;
      } else {
        // Si el paciente no estaba registrado, se crea automáticamente en el directorio.
        patient = await widget.controller.addPatient(
          fullName: _typedPatientName.trim(),
          phone: _newPhoneCtrl.text.trim(),
          allergies: _newAllergiesCtrl.text.trim(),
        );
      }

      Appointment result;
      if (_isEditing) {
        result = widget.existingAppointment!.copyWith(
          patientId: patient.id,
          patientName: patient.fullName,
          patientPhone: patient.phone,
          startTime: _startDateTime,
          durationMinutes: _durationMinutes,
          treatment: _treatmentCtrl.text.trim(),
          estimatedCost: cost,
          notes: _notesCtrl.text.trim(),
          doctorId: _selectedDoctorId,
          doctorName: _selectedDoctorName,
        );
        await widget.controller.updateAppointment(result);
      } else {
        result = await widget.controller.addAppointment(
          patientId: patient.id,
          patientName: patient.fullName,
          patientPhone: patient.phone,
          startTime: _startDateTime,
          durationMinutes: _durationMinutes,
          treatment: _treatmentCtrl.text.trim(),
          estimatedCost: cost,
          notes: _notesCtrl.text.trim(),
          doctorId: _selectedDoctorId,
          doctorName: _selectedDoctorName,
        );
      }

      if (mounted) Navigator.of(context).pop(result);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final conflicts = _conflicts;
    final dateLabel =
        DateFormat("EEE d 'de' MMM, yyyy", 'es_ES').format(_selectedDate);
    final timeLabel = DateFormat('h:mm a', 'es_ES').format(_startDateTime);

    final isNewPatient =
        _selectedPatient == null && _typedPatientName.trim().isNotEmpty;
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final teal = AppTheme.tealOf(context);
    final tealStrong = AppTheme.tealStrongOf(context);
    final tealSoft = AppTheme.tealSoftOf(context);
    final warningBg = AppTheme.warningBgOf(context);
    final warningText = AppTheme.warningTextOf(context);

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
                _isEditing ? 'Editar cita' : 'Nueva cita',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              if (_selectedPatient != null)
                _SelectedPatientCard(
                  patient: _selectedPatient!,
                  onChange: () {
                    setState(() {
                      _selectedPatient = null;
                      _typedPatientName = '';
                      _newPhoneCtrl.clear();
                      _newAllergiesCtrl.clear();
                    });
                  },
                )
              else
                PatientAutocompleteField(
                  patients: widget.controller.patients,
                  initialText: _typedPatientName,
                  labelText: 'Paciente *',
                  hintText: 'Busca por nombre, teléfono o cédula...',
                  onPatientSelected: (patient) {
                    setState(() {
                      _selectedPatient = patient;
                      _typedPatientName = patient.fullName;
                      _newPhoneCtrl.text = patient.phone;
                    });
                  },
                  onTextChanged: (value) {
                    setState(() {
                      _typedPatientName = value;
                    });
                  },
                  validator: (value) {
                    if (_selectedPatient == null &&
                        (value == null || value.trim().isEmpty)) {
                      return 'Selecciona o escribe el nombre del paciente';
                    }
                    return null;
                  },
                ),
              if (isNewPatient) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tealSoft.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: teal.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.person_add_alt_1_rounded,
                            size: 16,
                            color: teal,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Paciente nuevo: se guardará automáticamente en tu directorio',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: tealStrong,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _newPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Teléfono / WhatsApp *',
                          hintText: 'Ej: 0414-5551234',
                          prefixIcon: Icon(Icons.phone_outlined),
                        ),
                        validator: (value) {
                          if (_selectedPatient == null &&
                              (value == null || value.trim().isEmpty)) {
                            return 'Necesario para enviar recordatorios';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _newAllergiesCtrl,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Alergias o alertas (opcional)',
                          hintText: 'Ej: Penicilina',
                          prefixIcon: Icon(Icons.medical_information_outlined),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (widget.controller.activeMembers.isNotEmpty) ...[
                Text(
                  'Odontólogo asignado',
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
                const SizedBox(height: 16),
              ],
              Text(
                'Tratamiento',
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
                children: kCommonTreatments.map((t) {
                  final selected = _treatmentCtrl.text.trim() == t;
                  return ChoiceChip(
                    label: Text(t),
                    selected: selected,
                    onSelected: (_) => setState(() => _treatmentCtrl.text = t),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _treatmentCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Detalle del tratamiento *',
                  prefixIcon: Icon(Icons.medical_services_outlined),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Indica el motivo o tratamiento de la cita';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today_rounded, size: 18),
                      label: Text(dateLabel, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickTime,
                      icon: const Icon(Icons.access_time_rounded, size: 18),
                      label: Text(timeLabel),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    'Duración:',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      children: [30, 45, 60, 90].map((min) {
                        return ChoiceChip(
                          label: Text('$min min'),
                          selected: _durationMinutes == min,
                          onSelected: (_) =>
                              setState(() => _durationMinutes = min),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
              if (conflicts.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: warningBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.warningAmber.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: warningText,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Choque de horario con ${conflicts.map((c) => '${c.patientName} (${DateFormat('h:mm a', 'es_ES').format(c.startTime)})').join(', ')}. Puedes guardar igual o cambiar la hora.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: warningText,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _costCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Costo estimado en USD (opcional)',
                  hintText: 'Ej: 40',
                  prefixIcon: Icon(Icons.attach_money_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Notas de la cita (opcional)',
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: Icon(
                  _isEditing ? Icons.save_rounded : Icons.event_available_rounded,
                ),
                label: Text(_isEditing ? 'Guardar cambios' : 'Agendar cita'),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

class _SelectedPatientCard extends StatelessWidget {
  const _SelectedPatientCard({
    required this.patient,
    required this.onChange,
  });

  final Patient patient;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final teal = AppTheme.tealOf(context);
    final tealStrong = AppTheme.tealStrongOf(context);
    final tealSoft = AppTheme.tealSoftOf(context);
    final cardBg = AppTheme.cardOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final warningText = AppTheme.warningTextOf(context);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tealSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: teal.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppTheme.isDark(context)
                ? AppTheme.darkPrimaryTealButton
                : AppTheme.primaryTeal,
            foregroundColor: Colors.white,
            child: Text(
              patient.initials,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        patient.fullName,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Registrado',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: tealStrong,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  patient.phone,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: textSecondary,
                  ),
                ),
                if (patient.hasAllergies) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 14,
                        color: warningText,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Alerta: ${patient.allergies}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: warningText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: tealStrong),
            onPressed: onChange,
            child: const Text('Cambiar'),
          ),
        ],
      ),
    );
  }
}
