import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/api_exception.dart';
import '../../../models/inventory_transaction.dart';
import '../../../models/paged_result.dart';
import '../../../providers/inventory_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';
import '../../../widgets/app_dialog.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/date_range_field.dart';
import '../../../widgets/empty_view.dart';
import '../../../widgets/error_view.dart';
import '../../../widgets/paginated_table.dart';

Future<void> showInventoryMovementsDialog(BuildContext context) {
  return showDialog<void>(context: context, builder: (_) => const InventoryMovementsDialog());
}

/// Historija kretanja zaliha svih artikala: pretraga po nazivu artikla, filteri po datumu i kategoriji namirnice te tipu
/// promjene, sa paginacijom.
class InventoryMovementsDialog extends StatefulWidget {
  const InventoryMovementsDialog({super.key});

  @override
  State<InventoryMovementsDialog> createState() => _InventoryMovementsDialogState();
}

class _InventoryMovementsDialogState extends State<InventoryMovementsDialog> {
  static const _pageSize = 10;

  final _searchController = TextEditingController();
  Timer? _debounce;

  int _page = 1;
  int? _categoryId;
  InventoryTransactionType? _type;
  DateTimeRange? _range;
  bool _loading = true;
  String? _error;
  PagedResult<InventoryMovement>? _result;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final provider = context.read<InventoryProvider>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await provider.getMovements(
        page: _page,
        pageSize: _pageSize,
        search: _searchController.text.trim(),
        categoryId: _categoryId,
        type: _type,
        range: _range,
      );
      if (mounted) setState(() => _result = result);
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'Greška pri učitavanju historije kretanja.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _applyFilters(VoidCallback change) {
    setState(() {
      change();
      _page = 1;
    });
    _load();
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _applyFilters(() {}));
  }

  @override
  Widget build(BuildContext context) {
    final categories = context.watch<InventoryProvider>().categories;

    return AppDialog(
      title: 'Historija kretanja zaliha',
      content: SizedBox(
        width: 900,
        height: 560,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 240,
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    decoration: const InputDecoration(
                      hintText: 'Pretraga po nazivu artikla',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                  ),
                ),
                SizedBox(
                  width: 190,
                  child: AppDropdown<int?>(
                    value: _categoryId,
                    dense: true,
                    label: 'Kategorija',
                    options: [
                      DropdownOption(null, 'Sve'),
                      for (final category in categories) DropdownOption(category.id, category.name),
                    ],
                    onChanged: (value) => _applyFilters(() => _categoryId = value),
                  ),
                ),
                SizedBox(
                  width: 150,
                  child: AppDropdown<InventoryTransactionType?>(
                    value: _type,
                    dense: true,
                    label: 'Tip',
                    options: [
                      DropdownOption(null, 'Svi'),
                      for (final type in InventoryTransactionType.values) DropdownOption(type, type.label),
                    ],
                    onChanged: (value) => _applyFilters(() => _type = value),
                  ),
                ),
                SizedBox(
                  width: 260,
                  child: DateRangeField(
                    label: 'Period',
                    value: _range,
                    onChanged: (range) => _applyFilters(() => _range = range),
                  ),
                ),
                if (_range != null)
                  TextButton.icon(
                    icon: const Icon(Icons.close, size: 16),
                    label: const Text('Očisti period'),
                    onPressed: () => _applyFilters(() => _range = null),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Zatvori'))],
    );
  }

  Widget _buildBody() {
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final result = _result;
    if (result == null) return const Center(child: CircularProgressIndicator());
    if (result.items.isEmpty) {
      return const EmptyView(message: 'Nema kretanja zaliha za odabrane filtere.', icon: Icons.history_outlined);
    }

    return PaginatedTable<InventoryMovement>(
      isLoading: _loading,
      columns: const [
        PaginatedTableColumn(label: 'Datum'),
        PaginatedTableColumn(label: 'Artikal'),
        PaginatedTableColumn(label: 'Kategorija'),
        PaginatedTableColumn(label: 'Tip'),
        PaginatedTableColumn(label: 'Količina', numeric: true),
        PaginatedTableColumn(label: 'Evidentirao'),
        PaginatedTableColumn(label: 'Napomena'),
      ],
      items: result.items,
      page: result.page,
      pageSize: result.pageSize,
      totalCount: result.totalCount,
      onPageChanged: (page) {
        setState(() => _page = page);
        _load();
      },
      rowBuilder: (movement) {
        final isInbound = movement.type == InventoryTransactionType.inbound;
        final color = isInbound ? AppColors.success : AppColors.danger;
        return [
          DataCell(Text(formatDateTime(movement.createdAt))),
          DataCell(Text(movement.itemName)),
          DataCell(Text(movement.categoryName)),
          DataCell(Text(movement.type.label, style: TextStyle(color: color, fontWeight: FontWeight.w600))),
          DataCell(Text('${isInbound ? '+' : '−'}${formatQuantity(movement.quantity)} ${movement.unit}')),
          DataCell(Text(movement.createdByName)),
          DataCell(Text(movement.note ?? '—')),
        ];
      },
    );
  }
}
