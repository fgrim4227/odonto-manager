import 'package:flutter/material.dart';

import '../controllers/clinic_controller.dart';
import '../models/patient.dart';
import '../theme/app_theme.dart';

/// Formulario en hoja modal inferior para crear o editar un paciente.
class PatientFormSheet extends StatefulWidget {
  const PatientFormSheet({
    super.key,
    required this.controller,
    this.existingPatient,
  });

  final ClinicController controller;
  final Patient? existingPatient;

  static Future<Patient?> show(
    BuildContext context, {
    required ClinicController controller,
    Patient? existingPatient,
  }) {
    return showModalBottomSheet<Patient>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => PatientFormSheet(
        controller: controller,
        existingPatient: existingPatient,
      ),
    );
  }

  @override
  State<PatientFormSheet> createState() => _PatientFormSheetState();
}

class _PatientFormSheetState extends State<PatientFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _docCtrl;
  late final TextEditingController _allergiesCtrl;
  late final TextEditingController _notesCtrl;
  bool _saving = false;

  bool get _isEditing => widget.existingPatient != null;

  @override
  void initState() {
    super.initState();
    final p = widget.existingPatient;
    _nameCtrl = TextEditingController(text: p?.fullName ?? '');
    _phoneCtrl = TextEditingController(text: p?.phone ?? '');
    _docCtrl = TextEditingController(text: p?.documentId ?? '');
    _allergiesCtrl = TextEditingController(text: p?.allergies ?? '');
    _notesCtrl = TextEditingController(text: p?.notes ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _docCtrl.dispose();
    _allergiesCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      Patient result;
      if (_isEditing) {
        result = widget.existingPatient!.copyWith(
          fullName: _nameCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          documentId: _docCtrl.text.trim(),
          allergies: _allergiesCtrl.text.trim(),
          notes: _notesCtrl.text.trim(),
        );
        await widget.controller.updatePatient(result);
      } else {
        result = await widget.controller.addPatient(
          fullName: _nameCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          documentId: _docCtrl.text.trim(),
          allergies: _allergiesCtrl.text.trim(),
          notes: _notesCtrl.text.trim(),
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
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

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
                  _isEditing ? 'Editar paciente' : 'Nuevo paciente',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nombre completo *',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Ingresa el nombre del paciente';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Teléfono / WhatsApp *',
                  hintText: 'Ej: 0414-5551234',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Ingresa un número para enviar recordatorios';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _docCtrl,
                decoration: const InputDecoration(
                  labelText: 'Cédula / Documento (opcional)',
                  hintText: 'Ej: V-18456789',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _allergiesCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Alergias o alertas médicas (opcional)',
                  hintText: 'Ej: Penicilina, hipertensión...',
                  prefixIcon: Icon(Icons.medical_information_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Notas adicionales (opcional)',
                  alignLabelWithHint: true,
                  prefixIcon: Padding(
                    padding: EdgeInsets.only(bottom: 36),
                    child: Icon(Icons.notes_rounded),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: Icon(_isEditing ? Icons.save_rounded : Icons.person_add_rounded),
                label: Text(_isEditing ? 'Guardar cambios' : 'Registrar paciente'),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}
