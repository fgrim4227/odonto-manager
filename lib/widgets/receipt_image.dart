import 'package:flutter/material.dart';

import '../models/payment.dart';

/// Renderiza la captura de un pago tanto si viene de almacenamiento local (Base64)
/// como si viene de Supabase Storage (URL firmada temporal).
class ReceiptImage extends StatelessWidget {
  const ReceiptImage({
    super.key,
    required this.payment,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.darkBackground = false,
  });

  final Payment payment;
  final double? width;
  final double? height;
  final BoxFit fit;
  final bool darkBackground;

  @override
  Widget build(BuildContext context) {
    final bytes = payment.receiptBytes;
    if (bytes != null) {
      return Image.memory(
        bytes,
        width: width,
        height: height,
        fit: fit,
      );
    }

    final url = payment.receiptUrl;
    if (url != null && url.trim().isNotEmpty) {
      return Image.network(
        url,
        width: width,
        height: height,
        fit: fit,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return SizedBox(
            width: width,
            height: height,
            child: const Center(
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) => _fallback(),
      );
    }

    return _fallback();
  }

  Widget _fallback() {
    return SizedBox(
      width: width,
      height: height,
      child: Center(
        child: Icon(
          Icons.broken_image_outlined,
          color: darkBackground ? Colors.white54 : Colors.grey.shade500,
        ),
      ),
    );
  }
}
