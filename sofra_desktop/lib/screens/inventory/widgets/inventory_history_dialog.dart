import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../widgets/app_dialog.dart';
import '../../../models/api_exception.dart';
import '../../../models/inventory_item.dart';
import '../../../models/inventory_transaction.dart';
import '../../../models/paged_result.dart';
import '../../../providers/inventory_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';
import '../../../widgets/empty_view.dart';
import '../../../widgets/error_view.dart';

Future<void> showInventoryHistoryDialog(BuildContext context, InventoryItem item) {
  return showDialog<void>(
    context: context,
    builder: (_) => InventoryHistoryDialog(item: item),
  );
}

class InventoryHistoryDialog extends StatefulWidget {
  const InventoryHistoryDialog({super.key, required this.item});

  final InventoryItem item;

  @override
  State<InventoryHistoryDialog> createState() => _InventoryHistoryDialogState();
}

class _InventoryHistoryDialogState extends State<InventoryHistoryDialog> {
  int _page = 1;
  bool _loading = true;
  String? _error;
  PagedResult<InventoryTransaction>? _result;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final inventoryProvider = context.read<InventoryProvider>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await inventoryProvider.getTransactions(widget.item.id, page: _page);
      if (mounted) setState(() => _result = result);
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'Greška pri učitavanju historije.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _goToPage(int page) {
    setState(() => _page = page);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'Historija - ${widget.item.name}',
      content: SizedBox(
        width: 460,
        height: 420,
        child: _buildBody(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Zatvori'),
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (_loading && _result == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return ErrorView(message: _error!, onRetry: _load);
    }
    final result = _result!;
    if (result.items.isEmpty) {
      return const EmptyView(message: 'Nema evidentiranih transakcija.', icon: Icons.history_outlined);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView.separated(
            itemCount: result.items.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, index) => _TransactionTile(transaction: result.items[index]),
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Ukupno: ${result.totalCount}', style: Theme.of(context).textTheme.bodySmall),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: _page > 1 ? () => _goToPage(_page - 1) : null,
                  ),
                  Text('Stranica $_page / ${result.totalPages == 0 ? 1 : result.totalPages}'),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: _page < result.totalPages ? () => _goToPage(_page + 1) : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.transaction});

  final InventoryTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final isPositive = transaction.type == InventoryTransactionType.inbound;
    final color = isPositive ? AppColors.success : AppColors.danger;
    final sign = isPositive ? '+' : '-';

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.12),
        child: Icon(isPositive ? Icons.add : Icons.remove, color: color, size: 18),
      ),
      title: Text('${transaction.type.label} · $sign${_formatQuantity(transaction.quantity)}'),
      subtitle: Text(
        [
          formatDateTime(transaction.createdAt),
          transaction.createdByName,
          if (transaction.note != null && transaction.note!.isNotEmpty) transaction.note!,
        ].join(' · '),
      ),
    );
  }

  String _formatQuantity(double value) {
    var text = value.toStringAsFixed(3);
    text = text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    return text;
  }
}
