import 'package:flutter/material.dart';

import '../../../models/order_detail.dart';
import '../../../models/order_status.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';

/// Koraci narudzbe od zaprimanja do zavrsetka: zavrseni (kvaciica i vrijeme), trenutni (istaknut) i buduci (prigusen).
class OrderTimeline extends StatelessWidget {
  const OrderTimeline({super.key, required this.order});

  final OrderDetail order;

  /// Redoslijed kojim narudzba prolazi; naziv prvog koraka je "Primljena", a ostali dolaze iz [OrderStatus.label].
  static const _steps = [
    OrderStatus.pending,
    OrderStatus.confirmed,
    OrderStatus.inPreparation,
    OrderStatus.ready,
    OrderStatus.delivered,
    OrderStatus.completed,
  ];

  static String _title(OrderStatus step) => step == OrderStatus.pending ? 'Primljena' : step.label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < _steps.length; i++)
          _Step(
            title: _title(_steps[i]),
            detail: _detail(_steps[i]),
            state: _stateOf(_steps[i]),
            isLast: i == _steps.length - 1,
          ),
      ],
    );
  }

  _StepState _stateOf(OrderStatus step) {
    // Zavrsena narudzba nema "tekuci" korak - svi koraci su gotovi.
    if (order.status == OrderStatus.completed) return _StepState.done;
    if (order.status == step) return _StepState.current;
    return order.status.index > step.index ? _StepState.done : _StepState.upcoming;
  }

  String? _detail(OrderStatus step) {
    final at = order.reachedAt(step);
    if (at == null) return null;
    final time = formatTime(at);
    // Ime konobara pise samo uz potvrdu, kad je on preuzeo narudzbu.
    final waiter = order.waiterName;
    return step == OrderStatus.confirmed && waiter != null ? '$time · konobar $waiter' : time;
  }
}

enum _StepState { done, current, upcoming }

class _Step extends StatelessWidget {
  const _Step({required this.title, required this.detail, required this.state, required this.isLast});

  final String title;
  final String? detail;
  final _StepState state;
  final bool isLast;

  static const _dot = 28.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final upcoming = state == _StepState.upcoming;
    final lineColor = state == _StepState.done ? AppColors.success : AppColors.border;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: _dot,
            child: Column(
              children: [
                _marker(),
                if (!isLast) Expanded(child: Container(width: 2, color: lineColor)),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.gap),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.section),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: upcoming ? AppColors.muted : AppColors.dark,
                      fontWeight: state == _StepState.current ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  if (detail != null) Text(detail!, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _marker() => switch (state) {
    _StepState.done => Container(
      width: _dot,
      height: _dot,
      decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
      child: const Icon(Icons.check, size: 16, color: Colors.white),
    ),
    _StepState.current => Container(
      width: _dot,
      height: _dot,
      decoration: BoxDecoration(
        color: AppColors.primary,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.primarySoft, width: 4),
      ),
      child: const Icon(Icons.schedule, size: 14, color: Colors.white),
    ),
    _StepState.upcoming => Container(
      width: _dot,
      height: _dot,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.border, width: 2),
      ),
    ),
  };
}
