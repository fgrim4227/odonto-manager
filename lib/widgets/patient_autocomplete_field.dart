import 'package:flutter/material.dart';

import '../models/patient.dart';
import '../theme/app_theme.dart';

/// Campo reutilizable de autocompletado de pacientes registrados.
class PatientAutocompleteField extends StatefulWidget {
  const PatientAutocompleteField({
    super.key,
    required this.patients,
    required this.onPatientSelected,
    required this.onTextChanged,
    this.initialText = '',
    this.labelText = 'Nombre del paciente',
    this.hintText = 'Escribe para buscar o registrar uno nuevo...',
    this.validator,
  });

  final List<Patient> patients;
  final ValueChanged<Patient> onPatientSelected;
  final ValueChanged<String> onTextChanged;
  final String initialText;
  final String labelText;
  final String hintText;
  final String? Function(String?)? validator;

  @override
  State<PatientAutocompleteField> createState() =>
      _PatientAutocompleteFieldState();
}

class _PatientAutocompleteFieldState extends State<PatientAutocompleteField> {
  TextEditingController? _internalController;
  String _lastText = '';

  @override
  void initState() {
    super.initState();
    _lastText = widget.initialText;
  }

  @override
  Widget build(BuildContext context) {
    final cardBg = AppTheme.cardOf(context);
    final border = AppTheme.borderOf(context);
    final teal = AppTheme.tealOf(context);
    final tealSoft = AppTheme.tealSoftOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        return Autocomplete<Patient>(
          initialValue: TextEditingValue(text: widget.initialText),
          displayStringForOption: (patient) => patient.fullName,
          optionsBuilder: (TextEditingValue textEditingValue) {
            final query = textEditingValue.text.trim().toLowerCase();
            if (query.isEmpty) {
              return widget.patients.take(6);
            }
            return widget.patients.where((p) {
              return p.fullName.toLowerCase().contains(query) ||
                  p.phone.toLowerCase().contains(query) ||
                  p.documentId.toLowerCase().contains(query);
            });
          },
          onSelected: (Patient selection) {
            _lastText = selection.fullName;
            widget.onPatientSelected(selection);
          },
          fieldViewBuilder: (
            BuildContext context,
            TextEditingController textEditingController,
            FocusNode focusNode,
            VoidCallback onFieldSubmitted,
          ) {
            _internalController = textEditingController;
            return TextFormField(
              controller: textEditingController,
              focusNode: focusNode,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: widget.labelText,
                hintText: widget.hintText,
                prefixIcon: const Icon(Icons.person_search_rounded),
                suffixIcon: _lastText.isNotEmpty
                    ? IconButton(
                        tooltip: 'Limpiar',
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _internalController?.clear();
                          setState(() => _lastText = '');
                          widget.onTextChanged('');
                        },
                      )
                    : null,
              ),
              validator: widget.validator,
              onChanged: (value) {
                setState(() => _lastText = value);
                widget.onTextChanged(value);
              },
            );
          },
          optionsViewBuilder: (
            BuildContext context,
            AutocompleteOnSelected<Patient> onSelected,
            Iterable<Patient> options,
          ) {
            final items = options.toList();
            if (items.isEmpty) return const SizedBox.shrink();
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 6,
                shadowColor: Colors.black.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(14),
                color: cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: border),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: 240,
                    maxWidth: constraints.maxWidth,
                  ),
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (context, index) => Divider(
                      height: 1,
                      color: border,
                    ),
                    itemBuilder: (context, index) {
                      final patient = items[index];
                      return ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 18,
                          backgroundColor: tealSoft,
                          child: Text(
                            patient.initials,
                            style: TextStyle(
                              color: teal,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        title: Text(
                          patient.fullName,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          patient.documentId.isNotEmpty
                              ? '${patient.phone} • ${patient.documentId}'
                              : patient.phone,
                          style: TextStyle(
                            fontSize: 12,
                            color: textSecondary,
                          ),
                        ),
                        trailing: patient.hasAllergies
                            ? const Icon(
                                Icons.warning_amber_rounded,
                                size: 18,
                                color: AppTheme.warningAmber,
                              )
                            : Icon(
                                Icons.north_west_rounded,
                                size: 16,
                                color: textSecondary,
                              ),
                        onTap: () => onSelected(patient),
                      );
                    },
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
