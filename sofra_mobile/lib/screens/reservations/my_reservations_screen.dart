import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/reservation.dart';
import '../../models/reservation_status.dart';
import '../../models/signalr_event.dart';
import '../../services/reservation_service.dart';
import '../../services/signalr_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/paged_list_controller.dart';
import '../../utils/routes.dart';
import '../../widgets/paged_list_view.dart';
import 'reservation_actions.dart';
import 'widgets/reservation_card.dart';

/// Tab "Rezervacije" (m10): rezervacije gosta u dva taba (nadolazece i prosle) s filterom po statusu, dugmetom za novu
/// rezervaciju i otkazivanjem. Liste se same osvjezavaju kad stigne notifikacija (npr. restoran potvrdi ili odbije).
class MyReservationsScreen extends StatefulWidget {
  const MyReservationsScreen({super.key});

  @override
  State<MyReservationsScreen> createState() => _MyReservationsScreenState();
}

class _MyReservationsScreenState extends State<MyReservationsScreen> {
  late final ReservationService _service = context.read<ReservationService>();
  late final PagedListController<Reservation> _upcoming = _controller(upcoming: true);
  late final PagedListController<Reservation> _past = _controller(upcoming: false);
  late final StreamSubscription<SignalREvent> _notifications;

  ReservationStatus? _status;

  PagedListController<Reservation> _controller({required bool upcoming}) => PagedListController(
    fetch: (page, size) =>
        _service.list(upcoming: upcoming, now: DateTime.now(), page: page, pageSize: size, status: _status),
  );

  @override
  void initState() {
    super.initState();
    _upcoming.refresh();
    _past.refresh();
    _notifications = context
        .read<SignalRService>()
        .rawEvents
        .where((event) => event.method == 'notificationReceived')
        .listen((_) => _refreshAll());
  }

  @override
  void dispose() {
    _notifications.cancel();
    _upcoming.dispose();
    _past.dispose();
    super.dispose();
  }

  void _refreshAll({bool clear = false}) {
    _upcoming.refresh(clear: clear);
    _past.refresh(clear: clear);
  }

  void _setStatus(ReservationStatus? status) {
    setState(() => _status = status);
    _refreshAll(clear: true);
  }

  Future<void> _book() async {
    final sent = await Navigator.of(context).pushNamed(AppRoutes.reservationNew);
    if (sent == true) _refreshAll();
  }

  Future<void> _open(Reservation reservation) async {
    await Navigator.of(context).pushNamed(AppRoutes.reservationDetail, arguments: reservation.id);
    if (mounted) _refreshAll();
  }

  Future<void> _cancel(Reservation reservation) async {
    final cancelled = await cancelReservation(context, reservation);
    if (cancelled != null) _refreshAll();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _status != null;
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Padding(
            padding: AppSpacing.screen,
            child: Row(
              children: [
                Expanded(child: Text('Moje rezervacije', style: Theme.of(context).textTheme.headlineSmall)),
                FilledButton.icon(
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10)),
                  onPressed: _book,
                  icon: const Icon(Icons.add, size: 20),
                  label: const Text('Nova'),
                ),
              ],
            ),
          ),
          _StatusFilter(selected: _status, onSelected: _setStatus),
          const SizedBox(height: AppSpacing.gap),
          ListenableBuilder(
            listenable: Listenable.merge([_upcoming, _past]),
            builder: (context, _) => TabBar(
              tabs: [
                Tab(text: 'Nadolazeće (${_upcoming.totalCount})'),
                Tab(text: 'Prošle (${_past.totalCount})'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _list(
                  _upcoming,
                  filtered ? 'Nijedna nadolazeća rezervacija nema odabrani status.' : 'Nemate nadolazećih rezervacija.',
                ),
                _list(
                  _past,
                  filtered ? 'Nijedna prošla rezervacija nema odabrani status.' : 'Još nemate prošlih rezervacija.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(PagedListController<Reservation> controller, String emptyMessage) => PagedListView<Reservation>(
    controller: controller,
    itemBuilder: (context, reservation, _) =>
        ReservationCard(reservation: reservation, onTap: () => _open(reservation), onCancel: () => _cancel(reservation)),
    emptyMessage: emptyMessage,
    emptyIcon: Icons.event_busy_outlined,
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenInset, vertical: AppSpacing.gap),
  );
}

/// Cipovi za filter po statusu ("Sve" ponistava filter).
class _StatusFilter extends StatelessWidget {
  const _StatusFilter({required this.selected, required this.onSelected});

  final ReservationStatus? selected;
  final ValueChanged<ReservationStatus?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenInset),
        children: [
          ChoiceChip(
            label: const Text('Sve'),
            selected: selected == null,
            showCheckmark: false,
            labelStyle: TextStyle(color: selected == null ? Colors.white : AppColors.dark),
            onSelected: (_) => onSelected(null),
          ),
          for (final status in ReservationStatus.values) ...[
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text(status.label),
              selected: selected == status,
              showCheckmark: false,
              labelStyle: TextStyle(color: selected == status ? Colors.white : AppColors.dark),
              onSelected: (isSelected) => onSelected(isSelected ? status : null),
            ),
          ],
        ],
      ),
    );
  }
}
