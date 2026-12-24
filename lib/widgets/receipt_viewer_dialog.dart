import 'package:flutter/material.dart';

import '../models/payment.dart';
import '../theme/app_theme.dart';
import 'receipt_image.dart';

/// Visor a pantalla completa con zoom para inspeccionar capturas de pago
/// (tanto locales en Base64 como en Supabase Storage mediante URL firmada).
class ReceiptViewerDialog extends StatelessWidget {
  const ReceiptViewerDialog({
    super.key,
    required this.payment,
  });

  final Payment payment;

  static Future<void> show(BuildContext context, Payment payment) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (_) => ReceiptViewerDialog(payment: payment),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = payment.receiptBytes != null ||
        (payment.receiptUrl != null && payment.receiptUrl!.trim().isNotEmpty);

    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              color: Colors.black.withValues(alpha: 0.75),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${payment.patientName} • ${formatUsd(payment.amountUsd)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          payment.reference.isNotEmpty
                              ? '${payment.method.label} • Ref: ${payment.reference}'
                              : payment.method.label,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: !hasImage
                    ? const Text(
                        'No se pudo cargar la imagen del comprobante.',
                        style: TextStyle(color: Colors.white70),
                      )
                    : InteractiveViewer(
                        minScale: 0.8,
                        maxScale: 4.0,
                        child: ReceiptImage(
                          payment: payment,
                          fit: BoxFit.contain,
                          darkBackground: true,
                        ),
                      ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'Usa dos dedos o la rueda del mouse para hacer zoom',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
