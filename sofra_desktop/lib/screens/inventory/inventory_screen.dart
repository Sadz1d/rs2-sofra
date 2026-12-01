import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../constants/roles.dart';
import '../../models/api_exception.dart';
import '../../models/inventory_item.dart';
import '../../models/inventory_transaction.dart';
import '../../providers/auth_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/empty_view.dart';
import '../../widgets/error_view.dart';
import '../../widgets/filter_bar.dart';
import '../../widgets/loading_view.dart';
import 'widgets/adjust_inventory_dialog.dart';
import 'widgets/inventory_history_dialog.dart';
import 'widgets/inventory_item_form_dialog.dart';
import 'widgets/inventory_movements_dialog.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final _searchController = TextEditingController();
  int? _categoryFilter;
  bool _lowStockOnly = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<InventoryProvider>().loadAll());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();
    final isAdmin = context.watch<AuthProvider>().currentUser?.hasRole(Roles.admin) ?? false;

    if (inventory.loading && inventory.items.isEmpty) {
      return const LoadingView(message: 'Učitavanje zaliha...');
    }
    if (inventory.error != null) {
      return ErrorView(message: inventory.error!, onRetry: () => inventory.loadAll());
    }

    final search = _searchController.text.trim().toLowerCase();
    final filtered = inventory.items.where((item) {
      if (_categoryFilter != null && item.inventoryCategoryId != _categoryFilter) return false;
      if (_lowStockOnly && !item.isLowStock) return false;
      if (search.isNotEmpty && !item.name.toLowerCase().contains(search)) return false;
      return true;
    }).toList();

    return Padding(
      padding: AppSpacing.screen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilterBar(
            searchHint: 'Pretraži artikle...',
            searchController: _searchController,
            onSearchChanged: (_) => setState(() {}),
            extraFilters: [
              SizedBox(
                width: 170,
                child: AppDropdown<int?>(
                  value: _categoryFilter,
                  dense: true,
                  label: 'Kategorija',
                  options: [
                    DropdownOption(null, 'Sve'),
                    for (final category in inventory.categories)
                      DropdownOption(category.id, category.name),
                  ],
                  onChanged: (value) => setState(() => _categoryFilter = value),
                ),
              ),
              FilterChip(
                label: const Text('Samo ispod minimuma'),
                selected: _lowStockOnly,
                onSelected: (value) => setState(() => _lowStockOnly = value),
              ),
            ],
            trailing: Wrap(
              spacing: 12,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.history_outlined),
                  label: const Text('Historija kretanja'),
                  onPressed: () => showInventoryMovementsDialog(context),
                ),
                if (isAdmin)
                  FilledButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('Novi artikal'),
                    onPressed: () => showDialog<void>(context: context, builder: (_) => const InventoryItemFormDialog()),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: filtered.isEmpty
                ? const EmptyView(message: 'Nema namirnica za odabrane filtere.', icon: Icons.inventory_2_outlined)
                : _InventoryTable(items: filtered, isAdmin: isAdmin),
          ),
        ],
      ),
    );
  }
}

class _InventoryTable extends StatelessWidget {
  const _InventoryTable({required this.items, required this.isAdmin});

  final List<InventoryItem> items;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Artikal', style: TextStyle(fontWeight: FontWeight.w600))),
            DataColumn(label: Text('Kategorija', style: TextStyle(fontWeight: FontWeight.w600))),
            DataColumn(label: Text('Stanje', style: TextStyle(fontWeight: FontWeight.w600)), numeric: true),
            DataColumn(label: Text('Min.', style: TextStyle(fontWeight: FontWeight.w600)), numeric: true),
            DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.w600))),
            DataColumn(label: Text('Akcije', style: TextStyle(fontWeight: FontWeight.w600))),
          ],
          rows: [for (final item in items) _buildRow(context, item)],
        ),
      ),
    );
  }

  DataRow _buildRow(BuildContext context, InventoryItem item) {
    return DataRow(cells: [
      DataCell(Text(item.name)),
      DataCell(Text(item.inventoryCategoryName)),
      DataCell(Text('${_formatQuantity(item.quantity)} ${item.unitOfMeasureAbbreviation}')),
      DataCell(Text('${_formatQuantity(item.minQuantity)} ${item.unitOfMeasureAbbreviation}')),
      DataCell(_StatusPill(item: item)),
      DataCell(Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline, size: 20, color: AppColors.success),
            tooltip: 'Ulaz',
            onPressed: () => showAdjustInventoryDialog(context, item: item, initialType: InventoryTransactionType.inbound),
          ),
          IconButton(
            icon: const Icon(Icons.remove_circle_outline, size: 20, color: AppColors.danger),
            tooltip: 'Izlaz',
            onPressed: () => showAdjustInventoryDialog(context, item: item, initialType: InventoryTransactionType.outbound),
          ),
          IconButton(
            icon: const Icon(Icons.history, size: 20),
            tooltip: 'Historija',
            onPressed: () => showInventoryHistoryDialog(context, item),
          ),
          if (isAdmin) ...[
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20),
              tooltip: 'Uredi',
              onPressed: () => showDialog<void>(context: context, builder: (_) => InventoryItemFormDialog(existing: item)),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
              tooltip: 'Obriši',
              onPressed: () => _delete(context, item),
            ),
          ],
        ],
      )),
    ]);
  }

  Future<void> _delete(BuildContext context, InventoryItem item) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Brisanje namirnice',
      message: 'Obrisati namirnicu "${item.name}"? Ova radnja se ne može poništiti.',
      confirmLabel: 'Obriši',
      danger: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await context.read<InventoryProvider>().deleteItem(item.id);
      if (context.mounted) showAppToast(context, 'Namirnica "${item.name}" je obrisana.');
    } catch (e) {
      if (context.mounted) {
        showAppToast(context, e is ApiException ? e.message : e.toString(), isError: true);
      }
    }
  }

  String _formatQuantity(double value) {
    var text = value.toStringAsFixed(3);
    text = text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    return text;
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.item});

  final InventoryItem item;

  @override
  Widget build(BuildContext context) {
    final color = item.isLowStock ? AppColors.danger : AppColors.success;
    final label = item.isLowStock ? 'Ispod minimuma' : 'U redu';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}
