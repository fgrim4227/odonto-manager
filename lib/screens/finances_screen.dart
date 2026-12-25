import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../controllers/clinic_controller.dart';
import '../models/clinic_member.dart';
import '../models/payment.dart';
import '../theme/app_theme.dart';
import '../widgets/receipt_image.dart';
import '../widgets/receipt_viewer_dialog.dart';

enum _PeriodFilter { all, today, week, month }

/// Panel contable con métricas de ingresos, saldo por cobrar, filtros por
/// odontólogo y lista de pagos con capturas/comprobantes.
class FinancesScreen extends StatefulWidget {
  const FinancesScreen({
    super.key,
    required this.controller,
  });

  final ClinicController controller;

  @override
  State<FinancesScreen> createState() => _FinancesScreenState();
}

class _FinancesScreenState extends State<FinancesScreen> {
  _PeriodFilter _period = _PeriodFilter.all;
  PaymentMethod? _methodFilter;
  String? _doctorFilterId;

  bool _matchesPeriod(Payment payment) {
    final now = DateTime.now();
    switch (_period) {
      case _PeriodFilter.all:
        return true;
      case _PeriodFilter.today:
        return payment.paidAt.year == now.year &&
            payment.paidAt.month == now.month &&
            payment.paidAt.day == now.day;
      case _PeriodFilter.week:
        final today = DateTime(now.year, now.month, now.day);
        final start = today.subtract(Duration(days: today.weekday - 1));
        final end = start.add(const Duration(days: 7));
        return !payment.paidAt.isBefore(start) && payment.paidAt.isBefore(end);
      case _PeriodFilter.month:
        return payment.paidAt.year == now.year &&
            payment.paidAt.month == now.month;
    }
  }

  Future<void> _confirmDeletePayment(Payment payment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar pago'),
        content: Text(
          '¿Seguro que deseas eliminar el pago de ${formatUsd(payment.amountUsd)} de ${payment.patientName}?',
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
      await widget.controller.deletePayment(payment.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeMembers = widget.controller.activeMembers;
    final filtered = widget.controller.payments.where((p) {
      if (!_matchesPeriod(p)) return false;
      if (_methodFilter != null && p.method != _methodFilter) return false;
      if (_doctorFilterId != null && p.doctorId != _doctorFilterId) {
        return false;
      }
      return true;
    }).toList();

    final filteredTotal =
        filtered.fold<double>(0, (sum, p) => sum + p.amountUsd);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: 'Hoy',
                value: formatUsd(widget.controller.totalIncomeToday),
                icon: Icons.today_rounded,
                color: AppTheme.tealOf(context),
                bgColor: AppTheme.tealSoftOf(context),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MetricCard(
                label: 'Este mes',
                value: formatUsd(widget.controller.totalIncomeThisMonth),
                icon: Icons.calendar_month_rounded,
                color: AppTheme.successTextOf(context),
                bgColor: AppTheme.successBgOf(context),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MetricCard(
                label: 'Por cobrar',
                value: formatUsd(widget.controller.totalPendingReceivables),
                icon: Icons.hourglass_bottom_rounded,
                color: AppTheme.warningTextOf(context),
                bgColor: AppTheme.warningBgOf(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (activeMembers.length > 1) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Todo el consultorio'),
                  selected: _doctorFilterId == null,
                  onSelected: (_) => setState(() => _doctorFilterId = null),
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
                      selected: _doctorFilterId == m.id,
                      onSelected: (_) => setState(() {
                        _doctorFilterId = _doctorFilterId == m.id ? null : m.id;
                      }),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _periodChip('Todos', _PeriodFilter.all),
              const SizedBox(width: 6),
              _periodChip('Hoy', _PeriodFilter.today),
              const SizedBox(width: 6),
              _periodChip('Semana', _PeriodFilter.week),
              const SizedBox(width: 6),
              _periodChip('Mes', _PeriodFilter.month),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('Todos los métodos'),
                selected: _methodFilter == null,
                onSelected: (_) => setState(() => _methodFilter = null),
              ),
              ...PaymentMethod.values.map(
                (m) => Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ChoiceChip(
                    avatar: Icon(m.icon, size: 15),
                    label: Text(m.label),
                    selected: _methodFilter == m,
                    onSelected: (_) => setState(() => _methodFilter = m),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Text(
              filtered.length == 1
                  ? '1 movimiento'
                  : '${filtered.length} movimientos',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
            const Spacer(),
            Text(
              'Subtotal: ${formatUsd(filteredTotal)}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.tealStrongOf(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
              child: Column(
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 46,
                    color: AppTheme.primaryTeal.withValues(alpha: 0.45),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'No hay pagos en este filtro',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Toca "Registrar pago" para guardar un abono y su captura.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                ],
              ),
            ),
          )
        else
          ...filtered.map((pay) {
            final dateLabel =
                DateFormat("d MMM yyyy • h:mm a", 'es_ES').format(pay.paidAt);
            final doctor = pay.doctorId.isNotEmpty
                ? widget.controller.findMemberById(pay.doctorId)
                : null;

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (pay.hasReceipt)
                        GestureDetector(
                          onTap: () => ReceiptViewerDialog.show(context, pay),
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: ReceiptImage(
                                  payment: pay,
                                  width: 58,
                                  height: 58,
                                ),
                              ),
                              Positioned(
                                right: 2,
                                bottom: 2,
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Icon(
                                    Icons.zoom_in_rounded,
                                    color: Colors.white,
                                    size: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: AppTheme.tealSoftOf(context),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            pay.method.icon,
                            color: AppTheme.tealOf(context),
                          ),
                        ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    pay.patientName,
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Text(
                                  formatUsd(pay.amountUsd),
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.successTextOf(context),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceOf(context),
                                    borderRadius: BorderRadius.circular(6),
                                    border:
                                        Border.all(color: AppTheme.borderOf(context)),
                                  ),
                                  child: Text(
                                    pay.method.label,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (pay.doctorName.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: (doctor?.color ??
                                              AppTheme.primaryTeal)
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      pay.doctorName,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: doctor?.color ??
                                            AppTheme.primaryTealDark,
                                      ),
                                    ),
                                  ),
                                if (pay.reference.isNotEmpty)
                                  Text(
                                    'Ref: ${pay.reference}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              dateLabel,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            if (pay.notes.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                pay.notes,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondary,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Eliminar pago',
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: AppTheme.textSecondary,
                          size: 20,
                        ),
                        onPressed: () => _confirmDeletePayment(pay),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _periodChip(String label, _PeriodFilter value) {
    return ChoiceChip(
      label: Text(label),
      selected: _period == value,
      onSelected: (_) => setState(() => _period = value),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.bgColor,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 17, color: color),
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimaryOf(context),
                ),
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondaryOf(context),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
