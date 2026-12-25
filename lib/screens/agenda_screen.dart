import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../controllers/clinic_controller.dart';
import '../models/appointment.dart';
import '../models/clinic_member.dart';
import '../services/whatsapp_service.dart';
import '../theme/app_theme.dart';
import '../widgets/appointment_form_sheet.dart';
import '../widgets/payment_form_sheet.dart';

/// Pantalla principal: calendario interactivo, filtro por odontólogo,
/// lista de citas del día, confirmaciones pendientes y WhatsApp manual o automático.
class AgendaScreen extends StatefulWidget {
  const AgendaScreen({
    super.key,
    required this.controller,
    required this.selectedDay,
    required this.onDaySelected,
    this.whatsAppService = const WhatsAppService(),
  });

  final ClinicController controller;
  final DateTime selectedDay;
  final ValueChanged<DateTime> onDaySelected;
  final WhatsAppService whatsAppService;

  @override
  State<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends State<AgendaScreen> {
  CalendarFormat _calendarFormat = CalendarFormat.week;
  late DateTime _focusedDay;
  final Set<String> _sendingIds = {};

  @override
  void initState() {
    super.initState();
    _focusedDay = widget.selectedDay;
  }

  @override
  void didUpdateWidget(covariant AgendaScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!isSameDay(oldWidget.selectedDay, widget.selectedDay)) {
      _focusedDay = widget.selectedDay;
    }
  }

  bool get _useAutomatedApi =>
      widget.controller.isCloudConnected &&
      widget.controller.settings.whatsappAutomationEnabled;

  Future<void> _sendReminder(
    Appointment appointment, {
    bool forceManual = false,
  }) async {
    if (appointment.patientPhone.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Este paciente no tiene teléfono registrado. Edítalo para añadir su WhatsApp.',
          ),
        ),
      );
      return;
    }

    if (_useAutomatedApi && !forceManual) {
      setState(() => _sendingIds.add(appointment.id));
      try {
        final result =
            await widget.controller.sendAutomatedWhatsAppReminder(appointment);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: (result?.success ?? false)
                ? AppTheme.whatsAppDark
                : AppTheme.dangerRed,
            content: Text(
              result?.message ??
                  'No se pudo enviar automáticamente. Usa "Abrir chat manual" desde el menú.',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      } finally {
        if (mounted) setState(() => _sendingIds.remove(appointment.id));
      }
      return;
    }

    final launched = await widget.whatsAppService.openReminderChat(
      appointment: appointment,
      settings: widget.controller.settings,
    );
    await widget.controller.markReminderSent(appointment.id);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          launched
              ? 'WhatsApp abierto con el mensaje listo para ${appointment.patientName}.'
              : 'No se pudo abrir WhatsApp automáticamente. Verifica que esté instalado.',
        ),
      ),
    );
  }

  Future<void> _showStatusSheet(Appointment appointment) async {
    final selected = await showModalBottomSheet<AppointmentStatus>(
      context: context,
      useSafeArea: true,
      builder: (context) {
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
                    color: AppTheme.textSecondaryOf(context).withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Estado de la cita',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimaryOf(context),
                ),
              ),
              Text(
                '${appointment.patientName} • ${appointment.treatment}',
                style: TextStyle(
                  color: AppTheme.textSecondaryOf(context),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 12),
              ...AppointmentStatus.values.map((status) {
                final isCurrent = appointment.status == status;
                return ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  selected: isCurrent,
                  selectedTileColor: status.backgroundColor,
                  leading: Icon(status.icon, color: status.color),
                  title: Text(
                    status.label,
                    style: TextStyle(
                      fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                      color: isCurrent
                          ? const Color(0xFF0F172A)
                          : AppTheme.textPrimaryOf(context),
                    ),
                  ),
                  trailing: isCurrent
                      ? Icon(Icons.check_rounded, color: status.color)
                      : null,
                  onTap: () => Navigator.of(context).pop(status),
                );
              }),
            ],
          ),
        ),
        );
      },
    );
    if (selected != null) {
      await widget.controller.updateAppointmentStatus(appointment.id, selected);
    }
  }

  Future<void> _showPendingRemindersSheet(List<Appointment> pending) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return Padding(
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
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Confirmaciones pendientes (hoy y mañana)',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                _useAutomatedApi
                    ? 'Envío automático activo: cada botón envía la plantilla vía WhatsApp Business API.'
                    : 'Toca WhatsApp para abrir cada chat con el mensaje de confirmación listo.',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: pending.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final appt = pending[index];
                    final when = DateFormat("EEE d, h:mm a", 'es_ES')
                        .format(appt.startTime);
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceOf(sheetContext),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderOf(sheetContext)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  appt.patientName,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimaryOf(sheetContext),
                                  ),
                                ),
                                Text(
                                  [
                                    when,
                                    appt.treatment,
                                    if (appt.doctorName.isNotEmpty)
                                      appt.doctorName,
                                  ].join(' • '),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppTheme.textSecondaryOf(sheetContext),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.whatsAppDark,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                            ),
                            onPressed: () {
                              Navigator.of(sheetContext).pop();
                              _sendReminder(appt);
                            },
                            icon: const Icon(Icons.chat_rounded, size: 16),
                            label: const Text('Enviar'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmDelete(Appointment appointment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar cita'),
        content: Text(
          '¿Seguro que deseas eliminar la cita de ${appointment.patientName}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.dangerRed),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.controller.deleteAppointment(appointment.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeMembers = widget.controller.activeMembers;
    final selectedDoctorId = widget.controller.selectedDoctorFilterId;
    final dayAppointments = widget.controller.appointmentsForDay(
      widget.selectedDay,
      doctorId: selectedDoctorId,
    );
    final pendingReminders = widget.controller
        .pendingRemindersForUpcomingDays(doctorId: selectedDoctorId);
    final dayLabel =
        DateFormat("EEEE d 'de' MMMM", 'es_ES').format(widget.selectedDay);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 116),
      children: [
        if (activeMembers.length > 1) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Todos'),
                  selected: selectedDoctorId == null,
                  onSelected: (_) => widget.controller.setDoctorFilter(null),
                ),
                ...activeMembers.map(
                  (ClinicMember m) => Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      avatar: CircleAvatar(
                        radius: 6,
                        backgroundColor: m.color,
                      ),
                      label: Text(m.displayName),
                      selected: selectedDoctorId == m.id,
                      onSelected: (_) => widget.controller.setDoctorFilter(
                        selectedDoctorId == m.id ? null : m.id,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (pendingReminders.isNotEmpty) ...[
          _PendingRemindersBanner(
            count: pendingReminders.length,
            isAutomated: _useAutomatedApi,
            onReview: () => _showPendingRemindersSheet(pendingReminders),
          ),
          const SizedBox(height: 12),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: TableCalendar<Appointment>(
              locale: 'es_ES',
              firstDay: DateTime.utc(2024, 1, 1),
              lastDay: DateTime.utc(2035, 12, 31),
              focusedDay: _focusedDay,
              calendarFormat: _calendarFormat,
              availableCalendarFormats: const {
                CalendarFormat.month: 'Mes',
                CalendarFormat.twoWeeks: '2 sem',
                CalendarFormat.week: 'Semana',
              },
              selectedDayPredicate: (day) =>
                  isSameDay(widget.selectedDay, day),
              eventLoader: (day) => widget.controller.appointmentsForDay(
                day,
                doctorId: selectedDoctorId,
              ),
              onDaySelected: (selected, focused) {
                setState(() => _focusedDay = focused);
                widget.onDaySelected(selected);
              },
              onFormatChanged: (format) {
                setState(() => _calendarFormat = format);
              },
              onPageChanged: (focused) {
                _focusedDay = focused;
              },
              headerStyle: HeaderStyle(
                titleCentered: true,
                formatButtonVisible: true,
                formatButtonShowsNext: false,
                leftChevronIcon: Icon(
                  Icons.chevron_left_rounded,
                  color: AppTheme.textPrimaryOf(context),
                ),
                rightChevronIcon: Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.textPrimaryOf(context),
                ),
                formatButtonDecoration: BoxDecoration(
                  color: AppTheme.tealSoftOf(context),
                  borderRadius: BorderRadius.circular(10),
                ),
                formatButtonTextStyle: TextStyle(
                  color: AppTheme.tealStrongOf(context),
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
                titleTextStyle: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimaryOf(context),
                ),
              ),
              daysOfWeekStyle: DaysOfWeekStyle(
                weekdayStyle: TextStyle(
                  color: AppTheme.textSecondaryOf(context),
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
                weekendStyle: TextStyle(
                  color: AppTheme.tealOf(context),
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
              calendarStyle: CalendarStyle(
                defaultTextStyle: TextStyle(
                  color: AppTheme.textPrimaryOf(context),
                ),
                weekendTextStyle: TextStyle(
                  color: AppTheme.textPrimaryOf(context),
                ),
                outsideTextStyle: TextStyle(
                  color: AppTheme.textSecondaryOf(context).withValues(alpha: 0.45),
                ),
                todayDecoration: BoxDecoration(
                  color: AppTheme.tealOf(context).withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                ),
                todayTextStyle: TextStyle(
                  color: AppTheme.tealStrongOf(context),
                  fontWeight: FontWeight.w700,
                ),
                selectedDecoration: BoxDecoration(
                  color: AppTheme.isDark(context)
                      ? AppTheme.darkPrimaryTealButton
                      : AppTheme.primaryTeal,
                  shape: BoxShape.circle,
                ),
                selectedTextStyle: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
                markerDecoration: BoxDecoration(
                  color: AppTheme.tealOf(context),
                  shape: BoxShape.circle,
                ),
                markersMaxCount: 3,
                markerSize: 5.5,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                dayLabel[0].toUpperCase() + dayLabel.substring(1),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimaryOf(context),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.tealSoftOf(context),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                dayAppointments.length == 1
                    ? '1 cita'
                    : '${dayAppointments.length} citas',
                style: TextStyle(
                  color: AppTheme.tealStrongOf(context),
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (dayAppointments.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
              child: Column(
                children: [
                  Icon(
                    Icons.event_available_rounded,
                    size: 46,
                    color: AppTheme.tealOf(context).withValues(alpha: 0.55),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Día libre en la agenda',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Toca "Nueva cita" para agendar un paciente en esta fecha.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textSecondaryOf(context)),
                  ),
                ],
              ),
            ),
          )
        else
          ...dayAppointments.map((appt) {
            final paid = widget.controller.totalPaidForAppointment(appt.id);
            final doctor = appt.doctorId.isNotEmpty
                ? widget.controller.findMemberById(appt.doctorId)
                : null;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _AppointmentCard(
                appointment: appt,
                doctorColor: doctor?.color ?? AppTheme.primaryTeal,
                totalPaid: paid,
                isSendingWhatsApp: _sendingIds.contains(appt.id),
                useAutomatedApi: _useAutomatedApi,
                onTapStatus: () => _showStatusSheet(appt),
                onWhatsApp: () => _sendReminder(appt),
                onManualWhatsApp: () =>
                    _sendReminder(appt, forceManual: true),
                onPay: () {
                  PaymentFormSheet.show(
                    context,
                    controller: widget.controller,
                    initialAppointment: appt,
                  );
                },
                onEdit: () {
                  AppointmentFormSheet.show(
                    context,
                    controller: widget.controller,
                    initialDate: appt.startTime,
                    existingAppointment: appt,
                  );
                },
                onDelete: () => _confirmDelete(appt),
              ),
            );
          }),
      ],
    );
  }
}

class _PendingRemindersBanner extends StatelessWidget {
  const _PendingRemindersBanner({
    required this.count,
    required this.isAutomated,
    required this.onReview,
  });

  final int count;
  final bool isAutomated;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.whatsAppBannerBgOf(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.whatsAppDark.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: AppTheme.whatsAppDark,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.notifications_active_rounded,
              color: Colors.white,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  count == 1
                      ? '1 cita por confirmar (hoy/mañana)'
                      : '$count citas por confirmar (hoy/mañana)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.whatsAppBannerTitleOf(context),
                  ),
                ),
                Text(
                  isAutomated
                      ? 'WhatsApp Business API lista para enviar automáticamente.'
                      : 'Envía recordatorio por WhatsApp con un toque.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.whatsAppBannerSubtitleOf(context),
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.whatsAppDark,
            ),
            onPressed: onReview,
            child: const Text(
              'Ver',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    required this.appointment,
    required this.doctorColor,
    required this.totalPaid,
    required this.isSendingWhatsApp,
    required this.useAutomatedApi,
    required this.onTapStatus,
    required this.onWhatsApp,
    required this.onManualWhatsApp,
    required this.onPay,
    required this.onEdit,
    required this.onDelete,
  });

  final Appointment appointment;
  final Color doctorColor;
  final double totalPaid;
  final bool isSendingWhatsApp;
  final bool useAutomatedApi;
  final VoidCallback onTapStatus;
  final VoidCallback onWhatsApp;
  final VoidCallback onManualWhatsApp;
  final VoidCallback onPay;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final startLabel =
        DateFormat('h:mm a', 'es_ES').format(appointment.startTime);
    final endLabel = DateFormat('h:mm a', 'es_ES').format(appointment.endTime);
    final status = appointment.status;

    String paymentPillText = '';
    Color paymentPillColor = AppTheme.textSecondary;
    Color paymentPillBg = const Color(0xFFF1F5F9);
    if (appointment.estimatedCost > 0) {
      if (totalPaid >= appointment.estimatedCost) {
        paymentPillText = 'Pagado';
        paymentPillColor = const Color(0xFF15803D);
        paymentPillBg = const Color(0xFFDCFCE7);
      } else if (totalPaid > 0) {
        paymentPillText = 'Abonado ${formatUsd(totalPaid)}';
        paymentPillColor = const Color(0xFF0369A1);
        paymentPillBg = const Color(0xFFE0F2FE);
      } else {
        paymentPillText = 'Sin pagar';
        paymentPillColor = const Color(0xFFB45309);
        paymentPillBg = const Color(0xFFFEF3C7);
      }
    } else if (totalPaid > 0) {
      paymentPillText = 'Pagado ${formatUsd(totalPaid)}';
      paymentPillColor = const Color(0xFF15803D);
      paymentPillBg = const Color(0xFFDCFCE7);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.tealSoftOf(context),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      Text(
                        startLabel,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: AppTheme.tealStrongOf(context),
                        ),
                      ),
                      Text(
                        '${appointment.durationMinutes} min',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.tealOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appointment.patientName,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimaryOf(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        appointment.treatment,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: AppTheme.textSecondaryOf(context),
                        ),
                      ),
                      if (appointment.doctorName.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: doctorColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                appointment.doctorName,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: doctorColor,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: onTapStatus,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: status.backgroundColor,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    status.icon,
                                    size: 13,
                                    color: status.color,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    status.label,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: status.color,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    Icons.expand_more_rounded,
                                    size: 14,
                                    color: status.color,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (appointment.confirmedViaWhatsAppAt != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDCFCE7),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.verified_rounded,
                                    size: 12,
                                    color: Color(0xFF15803D),
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Confirmada por WhatsApp',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF15803D),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (appointment.estimatedCost > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: paymentPillBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${formatUsd(appointment.estimatedCost)} • $paymentPillText',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: paymentPillColor,
                                ),
                              ),
                            )
                          else if (paymentPillText.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: paymentPillBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                paymentPillText,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: paymentPillColor,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Más opciones',
                  onSelected: (value) {
                    if (value == 'edit') onEdit();
                    if (value == 'manual_wa') onManualWhatsApp();
                    if (value == 'delete') onDelete();
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: ListTile(
                        dense: true,
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Editar cita'),
                      ),
                    ),
                    if (useAutomatedApi)
                      const PopupMenuItem(
                        value: 'manual_wa',
                        child: ListTile(
                          dense: true,
                          leading: Icon(
                            Icons.chat_outlined,
                            color: AppTheme.whatsAppDark,
                          ),
                          title: Text('Abrir chat manual'),
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        dense: true,
                        leading: Icon(
                          Icons.delete_outline_rounded,
                          color: AppTheme.dangerRed,
                        ),
                        title: Text(
                          'Eliminar',
                          style: TextStyle(color: AppTheme.dangerRed),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (appointment.notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Nota: ${appointment.notes}',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textSecondaryOf(context),
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Divider(height: 1, color: AppTheme.borderOf(context)),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  '$startLabel – $endLabel',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.textSecondaryOf(context),
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.isDark(context)
                        ? AppTheme.whatsAppGreen
                        : AppTheme.whatsAppDark,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                  ),
                  onPressed: isSendingWhatsApp ? null : onWhatsApp,
                  icon: isSendingWhatsApp
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          useAutomatedApi
                              ? Icons.auto_awesome_rounded
                              : Icons.chat_rounded,
                          size: 17,
                        ),
                  label: Text(
                    useAutomatedApi ? 'Enviar API' : 'WhatsApp',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 4),
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.tealSoftOf(context),
                    foregroundColor: AppTheme.tealStrongOf(context),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                  ),
                  onPressed: onPay,
                  icon: const Icon(Icons.payments_outlined, size: 17),
                  label: const Text(
                    'Cobrar',
                    style: TextStyle(fontWeight: FontWeight.w700),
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
