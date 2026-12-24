import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

/// Métodos de pago habituales en el consultorio.
enum PaymentMethod {
  pagoMovil,
  cashUsd,
  zelle,
  transfer,
  pos,
  cashBs,
}

extension PaymentMethodX on PaymentMethod {
  String get label {
    switch (this) {
      case PaymentMethod.pagoMovil:
        return 'Pago Móvil';
      case PaymentMethod.cashUsd:
        return 'Efectivo (\$)';
      case PaymentMethod.zelle:
        return 'Zelle';
      case PaymentMethod.transfer:
        return 'Transferencia';
      case PaymentMethod.pos:
        return 'Punto de venta';
      case PaymentMethod.cashBs:
        return 'Efectivo (Bs)';
    }
  }

  IconData get icon {
    switch (this) {
      case PaymentMethod.pagoMovil:
        return Icons.phone_android_rounded;
      case PaymentMethod.cashUsd:
        return Icons.attach_money_rounded;
      case PaymentMethod.zelle:
        return Icons.flash_on_rounded;
      case PaymentMethod.transfer:
        return Icons.account_balance_rounded;
      case PaymentMethod.pos:
        return Icons.credit_card_rounded;
      case PaymentMethod.cashBs:
        return Icons.payments_rounded;
    }
  }
}

/// Modelo que representa un pago o abono registrado por un paciente.
///
/// La captura del comprobante se guarda como texto Base64 ([receiptImageBase64])
/// para funcionar igual tanto en Web (Chrome) como en Android sin usar `dart:io`.
/// En la Fase 2 (nube) esta foto subirá a Firebase Storage o Supabase Storage.
class Payment {
  const Payment({
    required this.id,
    required this.patientId,
    required this.patientName,
    this.appointmentId,
    required this.amountUsd,
    required this.method,
    this.reference = '',
    required this.paidAt,
    this.notes = '',
    this.receiptImageBase64,
    this.doctorId = '',
    this.doctorName = '',
    this.receiptStoragePath,
    this.receiptUrl,
  });

  final String id;
  final String patientId;
  final String patientName;
  final String? appointmentId;
  final double amountUsd;
  final PaymentMethod method;
  final String reference;
  final DateTime paidAt;
  final String notes;
  final String? receiptImageBase64;
  final String doctorId;
  final String doctorName;
  final String? receiptStoragePath;
  final String? receiptUrl;

  bool get hasReceipt =>
      (receiptImageBase64 != null && receiptImageBase64!.trim().isNotEmpty) ||
      (receiptUrl != null && receiptUrl!.trim().isNotEmpty) ||
      (receiptStoragePath != null && receiptStoragePath!.trim().isNotEmpty);

  /// Convierte el Base64 guardado a bytes listos para `Image.memory(...)`.
  Uint8List? get receiptBytes {
    if (receiptImageBase64 == null || receiptImageBase64!.trim().isEmpty) {
      return null;
    }
    try {
      return base64Decode(receiptImageBase64!);
    } catch (_) {
      return null;
    }
  }

  Payment copyWith({
    String? id,
    String? patientId,
    String? patientName,
    String? appointmentId,
    bool clearAppointmentId = false,
    double? amountUsd,
    PaymentMethod? method,
    String? reference,
    DateTime? paidAt,
    String? notes,
    String? receiptImageBase64,
    bool clearReceipt = false,
    String? doctorId,
    String? doctorName,
    String? receiptStoragePath,
    String? receiptUrl,
  }) {
    return Payment(
      id: id ?? this.id,
      patientId: patientId ?? this.patientId,
      patientName: patientName ?? this.patientName,
      appointmentId:
          clearAppointmentId ? null : (appointmentId ?? this.appointmentId),
      amountUsd: amountUsd ?? this.amountUsd,
      method: method ?? this.method,
      reference: reference ?? this.reference,
      paidAt: paidAt ?? this.paidAt,
      notes: notes ?? this.notes,
      receiptImageBase64:
          clearReceipt ? null : (receiptImageBase64 ?? this.receiptImageBase64),
      doctorId: doctorId ?? this.doctorId,
      doctorName: doctorName ?? this.doctorName,
      receiptStoragePath:
          clearReceipt ? null : (receiptStoragePath ?? this.receiptStoragePath),
      receiptUrl: clearReceipt ? null : (receiptUrl ?? this.receiptUrl),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'patientId': patientId,
      'patientName': patientName,
      'appointmentId': appointmentId,
      'amountUsd': amountUsd,
      'method': method.name,
      'reference': reference,
      'paidAt': paidAt.toIso8601String(),
      'notes': notes,
      'receiptImageBase64': receiptImageBase64,
      'doctorId': doctorId,
      'doctorName': doctorName,
      'receiptStoragePath': receiptStoragePath,
      'receiptUrl': receiptUrl,
    };
  }

  factory Payment.fromJson(Map<String, dynamic> json) {
    final methodName = json['method'] as String?;
    final parsedMethod = PaymentMethod.values.firstWhere(
      (m) => m.name == methodName,
      orElse: () => PaymentMethod.pagoMovil,
    );
    return Payment(
      id: json['id'] as String? ?? '',
      patientId: json['patientId'] as String? ?? '',
      patientName: json['patientName'] as String? ?? '',
      appointmentId: json['appointmentId'] as String?,
      amountUsd: (json['amountUsd'] as num?)?.toDouble() ?? 0,
      method: parsedMethod,
      reference: json['reference'] as String? ?? '',
      paidAt: DateTime.tryParse(json['paidAt'] as String? ?? '') ??
          DateTime.now(),
      notes: json['notes'] as String? ?? '',
      receiptImageBase64: json['receiptImageBase64'] as String?,
      doctorId: json['doctorId'] as String? ?? '',
      doctorName: json['doctorName'] as String? ?? '',
      receiptStoragePath: json['receiptStoragePath'] as String?,
      receiptUrl: json['receiptUrl'] as String?,
    );
  }

  /// Convierte el pago al formato `snake_case` de PostgreSQL en Supabase.
  Map<String, dynamic> toSupabaseRow(String clinicId) {
    return {
      'id': id,
      'clinic_id': clinicId,
      'patient_id': patientId,
      'patient_name': patientName,
      'appointment_id': appointmentId,
      'doctor_id': doctorId.isNotEmpty ? doctorId : null,
      'doctor_name': doctorName,
      'amount_usd': amountUsd,
      'method': method.name,
      'reference': reference,
      'paid_at': paidAt.toUtc().toIso8601String(),
      'notes': notes,
      'receipt_storage_path': receiptStoragePath,
    };
  }

  factory Payment.fromSupabaseRow(
    Map<String, dynamic> row, {
    String? signedUrl,
  }) {
    final methodName = row['method'] as String?;
    final parsedMethod = PaymentMethod.values.firstWhere(
      (m) => m.name == methodName,
      orElse: () => PaymentMethod.pagoMovil,
    );
    return Payment(
      id: row['id'] as String? ?? '',
      patientId: row['patient_id'] as String? ?? '',
      patientName: row['patient_name'] as String? ?? '',
      appointmentId: row['appointment_id'] as String?,
      doctorId: row['doctor_id'] as String? ?? '',
      doctorName: row['doctor_name'] as String? ?? '',
      amountUsd: (row['amount_usd'] as num?)?.toDouble() ?? 0,
      method: parsedMethod,
      reference: row['reference'] as String? ?? '',
      paidAt: DateTime.tryParse(row['paid_at'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
      notes: row['notes'] as String? ?? '',
      receiptStoragePath: row['receipt_storage_path'] as String?,
      receiptUrl: signedUrl,
    );
  }
}
