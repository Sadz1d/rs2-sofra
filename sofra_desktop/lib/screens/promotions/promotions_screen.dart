import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/promotion.dart';
import '../../providers/promotions_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/empty_view.dart';
import '../../widgets/error_view.dart';
import '../../widgets/filter_bar.dart';
import '../../widgets/loading_view.dart';
import 'widgets/promotion_form_panel.dart';

enum _StatusFilter { active, scheduled, expired, inactive }

class PromotionsScreen extends StatefulWidget {
  const PromotionsScreen({super.key});

  @override
  State<PromotionsScreen> createState() => _PromotionsScreenState();
}

class _PromotionsScreenState extends State<PromotionsScreen> {
  final _searchController = TextEditingController();
  _StatusFilter? _statusFilter;
  PromotionScope? _scopeFilter;
  bool _currentlyValidOnly = false;

  Promotion? _editing;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<PromotionsProvider>().loadAll());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openCreate() => setState(() {
        _creating = true;
        _editing = null;
      });

  void _openEdit(Promotion promotion) => setState(() {
        _editing = promotion;
        _creating = false;
      });

  void _closePanel() => setState(() {
        _editing = null;
        _creating = false;
      });

  _StatusFilter _statusOf(Promotion promotion) {
    if (!promotion.isActive) return _StatusFilter.inactive;
    if (promotion.isExpired) return _StatusFilter.expired;
    if (promotion.isScheduled) return _StatusFilter.scheduled;
    return _StatusFilter.active;
  }

  @override
  Widget build(BuildContext context) {
    final promotions = context.watch<PromotionsProvider>();

    if (promotions.loading && promotions.promotions.isEmpty) {
      return const LoadingView(message: 'Učitavanje promocija...');
    }
    if (promotions.error != null) {
      return ErrorView(message: promotions.error!, onRetry: () => promotions.loadAll());
    }

    final search = _searchController.text.trim().toLowerCase();
    final filtered = promotions.promotions.where((promotion) {
      if (search.isNotEmpty && !promotion.code.toLowerCase().contains(search) && !promotion.name.toLowerCase().contains(search)) {
        return false;
      }
      if (_statusFilter != null && _statusOf(promotion) != _statusFilter) return false;
      if (_scopeFilter != null && promotion.scope != _scopeFilter) return false;
      if (_currentlyValidOnly && !promotion.isCurrentlyValid) return false;
      return true;
    }).toList();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilterBar(
                  searchHint: 'Pretraži kodove...',
                  searchController: _searchController,
                  onSearchChanged: (_) => setState(() {}),
                  extraFilters: [
                    SizedBox(
                      width: 150,
                      child: DropdownButtonFormField<_StatusFilter?>(
                        initialValue: _statusFilter,
                        isDense: true,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: const [
                          DropdownMenuItem(value: null, child: Text('Svi')),
                          DropdownMenuItem(value: _StatusFilter.active, child: Text('Aktivne')),
                          DropdownMenuItem(value: _StatusFilter.scheduled, child: Text('Zakazane')),
                          DropdownMenuItem(value: _StatusFilter.expired, child: Text('Istekle')),
                          DropdownMenuItem(value: _StatusFilter.inactive, child: Text('Neaktivne')),
                        ],
                        onChanged: (value) => setState(() => _statusFilter = value),
                      ),
                    ),
                    SizedBox(
                      width: 170,
                      child: DropdownButtonFormField<PromotionScope?>(
                        initialValue: _scopeFilter,
                        isDense: true,
                        decoration: const InputDecoration(labelText: 'Opseg'),
                        items: [
                          const DropdownMenuItem(value: null, child: Text('Svi')),
                          for (final scope in PromotionScope.values) DropdownMenuItem(value: scope, child: Text(scope.label)),
                        ],
                        onChanged: (value) => setState(() => _scopeFilter = value),
                      ),
                    ),
                    FilterChip(
                      label: const Text('Trenutno važeće'),
                      selected: _currentlyValidOnly,
                      onSelected: (value) => setState(() => _currentlyValidOnly = value),
                    ),
                  ],
                  trailing: FilledButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('Nova promocija'),
                    onPressed: _openCreate,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: filtered.isEmpty
                      ? const EmptyView(message: 'Nema promocija za odabrane filtere.', icon: Icons.local_offer_outlined)
                      : _PromotionsTable(promotions: filtered, onEdit: _openEdit),
                ),
              ],
            ),
          ),
        ),
        if (_creating || _editing != null) PromotionFormPanel(existing: _editing, onClose: _closePanel),
      ],
    );
  }
}

class _PromotionsTable extends StatelessWidget {
  const _PromotionsTable({required this.promotions, required this.onEdit});

  final List<Promotion> promotions;
  final ValueChanged<Promotion> onEdit;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Kod', style: TextStyle(fontWeight: FontWeight.w600))),
            DataColumn(label: Text('Popust', style: TextStyle(fontWeight: FontWeight.w600))),
            DataColumn(label: Text('Primjena', style: TextStyle(fontWeight: FontWeight.w600))),
            DataColumn(label: Text('Period važenja', style: TextStyle(fontWeight: FontWeight.w600))),
            DataColumn(label: Text('Iskorišteno', style: TextStyle(fontWeight: FontWeight.w600))),
            DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.w600))),
            DataColumn(label: Text('Akcije', style: TextStyle(fontWeight: FontWeight.w600))),
          ],
          rows: [for (final promotion in promotions) _buildRow(context, promotion)],
        ),
      ),
    );
  }

  DataRow _buildRow(BuildContext context, Promotion promotion) {
    final discountLabel =
        promotion.discountType == DiscountType.percentage ? '${_trimZeros(promotion.value)} %' : formatMoney(promotion.value);
    final primjena = switch (promotion.scope) {
      PromotionScope.allItems => 'sve stavke',
      PromotionScope.category => promotion.menuCategoryName != null ? 'kategorija ${promotion.menuCategoryName}' : 'kategorija',
      PromotionScope.firstOrder => 'prva narudžba',
    };

    return DataRow(cells: [
      DataCell(Text(promotion.code, style: const TextStyle(fontWeight: FontWeight.w600))),
      DataCell(Text(discountLabel)),
      DataCell(Text(primjena)),
      DataCell(Text('${formatDate(promotion.validFrom)} - ${formatDate(promotion.validTo)}')),
      DataCell(_UsageCell(promotion: promotion)),
      DataCell(_StatusPill(promotion: promotion)),
      DataCell(Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 20),
            tooltip: 'Uredi',
            onPressed: () => onEdit(promotion),
          ),
          IconButton(
            icon: const Icon(Icons.copy_outlined, size: 20),
            tooltip: 'Kopiraj kod',
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: promotion.code));
              if (context.mounted) showAppToast(context, 'Kod "${promotion.code}" je kopiran.');
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
            tooltip: 'Obriši',
            onPressed: () => _delete(context, promotion),
          ),
        ],
      )),
    ]);
  }

  Future<void> _delete(BuildContext context, Promotion promotion) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Brisanje promocije',
      message: 'Obrisati promociju "${promotion.name}" (${promotion.code})? Ova radnja se ne može poništiti.',
      confirmLabel: 'Obriši',
      danger: true,
    );
    if (!confirmed || !context.mounted) return;
    final promotionsProvider = context.read<PromotionsProvider>();
    try {
      await promotionsProvider.deletePromotion(promotion.id);
      if (context.mounted) showAppToast(context, 'Promocija "${promotion.name}" je obrisana.');
    } catch (e) {
      if (context.mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  String _trimZeros(double value) {
    var text = value.toStringAsFixed(2);
    text = text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    return text;
  }
}

class _UsageCell extends StatelessWidget {
  const _UsageCell({required this.promotion});

  final Promotion promotion;

  @override
  Widget build(BuildContext context) {
    final maxUses = promotion.maxUses;
    return SizedBox(
      width: 120,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: maxUses == null ? 0 : (promotion.usedCount / maxUses).clamp(0, 1),
              minHeight: 6,
              backgroundColor: const Color(0x1A000000),
            ),
          ),
          const SizedBox(height: 4),
          Text('${promotion.usedCount} / ${maxUses ?? '∞'}', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.promotion});

  final Promotion promotion;

  @override
  Widget build(BuildContext context) {
    final Color color;
    final String label;
    if (!promotion.isActive) {
      color = AppColors.dark;
      label = 'Neaktivna';
    } else if (promotion.isExpired) {
      color = Colors.grey.shade600;
      label = 'Istekla';
    } else if (promotion.isScheduled) {
      color = Colors.blue.shade700;
      label = 'Zakazana';
    } else {
      color = AppColors.success;
      label = 'Aktivan';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}
