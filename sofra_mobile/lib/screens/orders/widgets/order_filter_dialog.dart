import 'package:flutter/material.dart';

import '../../../models/order_history_filter.dart';
import '../../../models/order_status.dart';
import '../../../widgets/app_dialog.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/date_field.dart';

/// Dijalog "Filteri" historije narudzbi: status i raspon datuma. Vraca novi filter ili null kad se zatvori "X"-om.
Future<OrderHistoryFilter?> showOrderFilterDialog(BuildContext context, OrderHistoryFilter filter) =>
    showDialog<OrderHistoryFilter>(context: context, builder: (_) => _OrderFilterDialog(filter: filter));

class _OrderFilterDialog extends StatefulWidget {
  const _OrderFilterDialog({required this.filter});

  final OrderHistoryFilter filter;

  @override
  State<_OrderFilterDialog> createState() => _OrderFilterDialogState();
}

class _OrderFilterDialogState extends State<_OrderFilterDialog> {
  static final _earliest = DateTime(2020);

  late OrderStatus? _status = widget.filter.status;
  late DateTime? _from = widget.filter.from;
  late DateTime? _to = widget.filter.to;
  String? _rangeError;

  void _apply() {
    if (_from != null && _to != null && _to!.isBefore(_from!)) {
      setState(() => _rangeError = 'Datum „Do“ ne može biti prije datuma „Od“.');
      return;
    }
    Navigator.of(context).pop(widget.filter.withDetails(status: _status, from: _from, to: _to));
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    return AppDialog(
      title: 'Filteri',
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppDropdown<OrderStatus?>(
            label: 'Status',
            value: _status,
            options: [
              const DropdownOption<OrderStatus?>(null, 'Svi statusi'),
              for (final status in OrderStatus.values) DropdownOption<OrderStatus?>(status, status.label),
            ],
            onChanged: (value) => setState(() => _status = value),
          ),
          const SizedBox(height: 16),
          DateField(
            label: 'Od datuma',
            value: _from,
            firstDate: _earliest,
            lastDate: today,
            onChanged: (value) => setState(() {
              _from = value;
              _rangeError = null;
            }),
          ),
          const SizedBox(height: 16),
          DateField(
            label: 'Do datuma',
            value: _to,
            firstDate: _earliest,
            lastDate: today,
            errorText: _rangeError,
            onChanged: (value) => setState(() {
              _to = value;
              _rangeError = null;
            }),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(widget.filter.withDetails()),
          child: const Text('Poništi filtere'),
        ),
        FilledButton(onPressed: _apply, child: const Text('Primijeni')),
      ],
    );
  }
}
