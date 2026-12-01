import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/order_history_filter.dart';
import '../../models/order_status.dart';
import '../../models/order_summary.dart';
import '../../models/paged_result.dart';
import '../../models/signalr_event.dart';
import '../../services/order_service.dart';
import '../../services/signalr_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/paged_list_controller.dart';
import '../../utils/routes.dart';
import '../../widgets/paged_list_view.dart';
import '../../widgets/search_field.dart';
import 'widgets/order_filter_dialog.dart';
import 'widgets/order_summary_card.dart';

/// Tab "Narudzbe" (m07): narudzbe u toku i zavrsene (zavrsene + otkazane) u dva taba, s pretragom po broju te
/// filterom statusa i raspona datuma. Dodir na narudzbu u toku otvara pracenje uzivo, na zavrsenu njene detalje.
/// Liste se same osvjezavaju kad server javi promjenu statusa.
class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  static const _finishedStatuses = [OrderStatus.completed, OrderStatus.cancelled];

  late final OrderService _orders = context.read<OrderService>();
  late final PagedListController<OrderSummary> _active = _controller(OrderStatus.inProgress);
  late final PagedListController<OrderSummary> _finished = _controller(_finishedStatuses);
  late final StreamSubscription<SignalREvent> _statusEvents;

  OrderHistoryFilter _filter = const OrderHistoryFilter();

  PagedListController<OrderSummary> _controller(List<OrderStatus> tabStatuses) => PagedListController(
    fetch: (page, size) {
      // Odabrani status se primjenjuje samo na tab kojem pripada; drugi tab je tada prazan.
      final statuses = _filter.status == null ? tabStatuses : tabStatuses.where((s) => s == _filter.status).toList();
      if (statuses.isEmpty) {
        return Future.value(PagedResult(items: const [], totalCount: 0, page: page, pageSize: size));
      }
      return _orders.history(statuses, _filter, page, size);
    },
  );

  @override
  void initState() {
    super.initState();
    _active.refresh();
    _finished.refresh();
    _statusEvents = context
        .read<SignalRService>()
        .rawEvents
        .where((event) => event.method == 'orderStatusChanged')
        .listen((_) => _refreshAll(clear: false));
  }

  @override
  void dispose() {
    _statusEvents.cancel();
    _active.dispose();
    _finished.dispose();
    super.dispose();
  }

  void _refreshAll({required bool clear}) {
    _active.refresh(clear: clear);
    _finished.refresh(clear: clear);
  }

  void _apply(OrderHistoryFilter filter) {
    setState(() => _filter = filter);
    _refreshAll(clear: true);
  }

  Future<void> _openFilters() async {
    final result = await showOrderFilterDialog(context, _filter);
    if (result != null) _apply(result);
  }

  void _open(OrderSummary order) {
    final route = order.status.isInProgress ? AppRoutes.orderTracking : AppRoutes.orderDetail;
    Navigator.of(context).pushNamed(route, arguments: order.id);
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filter.activeCount > 0 || _filter.search.isNotEmpty;
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Padding(
            padding: AppSpacing.screen,
            child: Row(
              children: [
                Expanded(child: Text('Moje narudžbe', style: Theme.of(context).textTheme.headlineSmall)),
                _FilterButton(count: _filter.activeCount, onPressed: _openFilters),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenInset),
            child: SearchField(
              hint: 'Pretraži po broju narudžbe',
              onChanged: (value) => _apply(_filter.withSearch(value)),
            ),
          ),
          const SizedBox(height: AppSpacing.gap),
          ListenableBuilder(
            listenable: Listenable.merge([_active, _finished]),
            builder: (context, _) => TabBar(
              tabs: [
                Tab(text: 'Aktivne (${_active.totalCount})'),
                Tab(text: 'Završene (${_finished.totalCount})'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _list(_active, filtered ? 'Nijedna narudžba u toku ne odgovara filterima.' : 'Nemate narudžbi u toku.'),
                _list(
                  _finished,
                  filtered ? 'Nijedna završena narudžba ne odgovara filterima.' : 'Još nemate završenih narudžbi.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(PagedListController<OrderSummary> controller, String emptyMessage) => PagedListView<OrderSummary>(
    controller: controller,
    itemBuilder: (context, order, _) => OrderSummaryCard(order: order, onTap: () => _open(order)),
    emptyMessage: emptyMessage,
    emptyIcon: Icons.receipt_long_outlined,
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenInset, vertical: AppSpacing.gap),
  );
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.count, required this.onPressed});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Badge(
            isLabelVisible: count > 0,
            label: Text('$count'),
            backgroundColor: AppColors.primary,
            child: const Icon(Icons.filter_alt_outlined, semanticLabel: 'Filteri'),
          ),
        ),
      ),
    );
  }
}
