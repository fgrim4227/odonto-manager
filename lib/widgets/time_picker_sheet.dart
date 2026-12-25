import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Selector moderno de hora en formato 12 horas (AM/PM) con ruedas suaves
/// y accesos rápidos a horarios típicos de consulta odontológica.
class TimePickerSheet extends StatefulWidget {
  const TimePickerSheet({
    super.key,
    required this.initialTime,
  });

  final TimeOfDay initialTime;

  static Future<TimeOfDay?> show(
    BuildContext context, {
    required TimeOfDay initialTime,
  }) {
    return showModalBottomSheet<TimeOfDay>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => TimePickerSheet(initialTime: initialTime),
    );
  }

  @override
  State<TimePickerSheet> createState() => _TimePickerSheetState();
}

class _TimePickerSheetState extends State<TimePickerSheet> {
  static const List<TimeOfDay> _quickSlots = [
    TimeOfDay(hour: 8, minute: 0),
    TimeOfDay(hour: 9, minute: 0),
    TimeOfDay(hour: 10, minute: 0),
    TimeOfDay(hour: 11, minute: 0),
    TimeOfDay(hour: 14, minute: 0),
    TimeOfDay(hour: 15, minute: 0),
    TimeOfDay(hour: 16, minute: 0),
    TimeOfDay(hour: 17, minute: 0),
  ];

  late int _hour12Index; // 0..11 => 1..12
  late int _minute; // 0..59
  late int _periodIndex; // 0 => AM, 1 => PM

  late final FixedExtentScrollController _hourCtrl;
  late final FixedExtentScrollController _minuteCtrl;
  late final FixedExtentScrollController _periodCtrl;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialTime;
    final h12 = initial.hourOfPeriod == 0 ? 12 : initial.hourOfPeriod;
    _hour12Index = h12 - 1;
    _minute = initial.minute;
    _periodIndex = initial.period == DayPeriod.pm ? 1 : 0;

    _hourCtrl = FixedExtentScrollController(initialItem: _hour12Index);
    _minuteCtrl = FixedExtentScrollController(initialItem: _minute);
    _periodCtrl = FixedExtentScrollController(initialItem: _periodIndex);
  }

  @override
  void dispose() {
    _hourCtrl.dispose();
    _minuteCtrl.dispose();
    _periodCtrl.dispose();
    super.dispose();
  }

  TimeOfDay get _currentTime {
    final h12 = _hour12Index + 1;
    final isPm = _periodIndex == 1;
    final hour24 = (h12 % 12) + (isPm ? 12 : 0);
    return TimeOfDay(hour: hour24, minute: _minute);
  }

  String _formatSlot(TimeOfDay t) {
    final h12 = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final mm = t.minute.toString().padLeft(2, '0');
    final suffix = t.period == DayPeriod.pm ? 'PM' : 'AM';
    return '$h12:$mm $suffix';
  }

  void _applyQuickSlot(TimeOfDay slot) {
    final h12 = slot.hourOfPeriod == 0 ? 12 : slot.hourOfPeriod;
    final nextHourIdx = h12 - 1;
    final nextMin = slot.minute;
    final nextPeriodIdx = slot.period == DayPeriod.pm ? 1 : 0;

    setState(() {
      _hour12Index = nextHourIdx;
      _minute = nextMin;
      _periodIndex = nextPeriodIdx;
    });

    _hourCtrl.animateToItem(
      nextHourIdx,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
    _minuteCtrl.animateToItem(
      nextMin,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
    _periodCtrl.animateToItem(
      nextPeriodIdx,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final tealSoft = AppTheme.tealSoftOf(context);
    final tealStrong = AppTheme.tealStrongOf(context);
    final selectedTime = _currentTime;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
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
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  'Seleccionar hora',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: tealSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _formatSlot(selectedTime),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: tealStrong,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Horarios rápidos',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _quickSlots.map((slot) {
                  final isSelected = slot.hour == selectedTime.hour &&
                      slot.minute == selectedTime.minute;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(_formatSlot(slot)),
                      selected: isSelected,
                      onSelected: (_) => _applyQuickSlot(slot),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 180,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: tealSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: CupertinoPicker(
                          scrollController: _hourCtrl,
                          itemExtent: 42,
                          selectionOverlay: const SizedBox.shrink(),
                          onSelectedItemChanged: (idx) {
                            setState(() => _hour12Index = idx);
                          },
                          children: List.generate(12, (i) {
                            return Center(
                              child: Text(
                                '${i + 1}',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                      Text(
                        ':',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: tealStrong,
                        ),
                      ),
                      Expanded(
                        child: CupertinoPicker(
                          scrollController: _minuteCtrl,
                          itemExtent: 42,
                          selectionOverlay: const SizedBox.shrink(),
                          onSelectedItemChanged: (idx) {
                            setState(() => _minute = idx);
                          },
                          children: List.generate(60, (i) {
                            return Center(
                              child: Text(
                                i.toString().padLeft(2, '0'),
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                      Expanded(
                        child: CupertinoPicker(
                          scrollController: _periodCtrl,
                          itemExtent: 42,
                          selectionOverlay: const SizedBox.shrink(),
                          onSelectedItemChanged: (idx) {
                            setState(() => _periodIndex = idx);
                          },
                          children: [
                            Center(
                              child: Text(
                                'a. m.',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                            Center(
                              child: Text(
                                'p. m.',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(_currentTime),
                    child: const Text('Confirmar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
