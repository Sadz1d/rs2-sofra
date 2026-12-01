import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../models/api_exception.dart';
import '../../models/order_detail.dart';
import '../../services/order_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/state_views.dart';

/// Racun narudzbe kao PDF: server ga generise, a ovdje se pregleda, dijeli ili snima (dijeljenje otvara sistemski
/// izbornik gdje ga je moguce sacuvati) i ispisuje.
class ReceiptScreen extends StatefulWidget {
  const ReceiptScreen({super.key, required this.order});

  final OrderDetail order;

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  late final OrderService _orders = context.read<OrderService>();

  Uint8List? _pdf;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final bytes = await _orders.receipt(widget.order.id);
      if (mounted) setState(() => _pdf = bytes);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pdf = _pdf;
    return Scaffold(
      appBar: AppBar(title: Text('Račun ${widget.order.number}')),
      body: SafeArea(
        child: switch ((pdf, _error)) {
          (final bytes?, _) => PdfPreview(
            build: (_) => bytes,
            pdfFileName: 'racun-${widget.order.number}.pdf',
            allowPrinting: true,
            allowSharing: true,
            canChangePageFormat: false,
            canChangeOrientation: false,
            canDebug: false,
            scrollViewDecoration: const BoxDecoration(color: AppColors.background),
          ),
          (_, final error?) => ErrorView(message: error, onRetry: _load),
          _ => const LoadingView(message: 'Učitavanje računa…'),
        },
      ),
    );
  }
}
