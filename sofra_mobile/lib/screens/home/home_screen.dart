import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/notification_message.dart';
import '../../models/signalr_event.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notification_provider.dart';
import '../../services/signalr_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/routes.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/notification_bell.dart';

/// PRIVREMENI sadrzaj taba "Pocetna" (temelj mobilne aplikacije): dokaz da prijava i SignalR rade - prikazuje
/// prijavljenog gosta, stanje veze i svaku poruku sa oba huba. Zamjenjuje ga pravi pocetni ekran (preporuke,
/// popularno, promocije); promjena lozinke i odjava se tada sele u Profil.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _maxLogEntries = 50;
  static final _timeFormat = DateFormat('HH:mm:ss');

  final List<_LogEntry> _log = [];
  StreamSubscription<SignalREvent>? _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = context.read<SignalRService>().rawEvents.listen(_onEvent);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _onEvent(SignalREvent event) {
    setState(() {
      _log.insert(0, _LogEntry(_timeFormat.format(event.receivedAt), event.hub, _describe(event)));
      if (_log.length > _maxLogEntries) _log.removeLast();
    });
  }

  String _describe(SignalREvent event) {
    final data = event.data;
    if (data is NotificationMessage) return '${data.title}: ${data.text}';
    if (event.method == 'orderStatusChanged' && data is Map) {
      return 'Narudžba ${data['orderNumber']}: ${data['oldStatus']} → ${data['newStatus']}';
    }
    return '${event.method} $data';
  }

  Future<void> _logout() async {
    final auth = context.read<AuthProvider>();
    final confirmed = await showConfirmDialog(
      context,
      title: 'Odjava',
      message: 'Želite li se odjaviti?',
      confirmLabel: 'Odjavi me',
    );
    if (confirmed) await auth.logout();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select<AuthProvider, String>((a) => a.currentUser?.fullName ?? '');
    final theme = Theme.of(context);

    return ListView(
      padding: AppSpacing.screen,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Dobro došli,', style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
                  Text(user, style: theme.textTheme.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            const NotificationBell(),
          ],
        ),
        const SizedBox(height: AppSpacing.section),
        const _SessionCard(),
        const SizedBox(height: AppSpacing.section),
        Row(
          children: [
            Expanded(child: Text('SignalR poruke', style: theme.textTheme.titleMedium)),
            if (_log.isNotEmpty) TextButton(onPressed: () => setState(_log.clear), child: const Text('Očisti')),
          ],
        ),
        const SizedBox(height: 8),
        if (_log.isEmpty)
          Text(
            'Još nema poruka. Promijenite status narudžbe ovog gosta u desktop aplikaciji.',
            style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.muted),
          )
        else
          for (final entry in _log) _LogTile(entry: entry),
        const SizedBox(height: AppSpacing.section),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).pushNamed(AppRoutes.changePassword),
          icon: const Icon(Icons.lock_outline),
          label: const Text('Promijeni lozinku'),
        ),
        const SizedBox(height: AppSpacing.gap),
        OutlinedButton.icon(onPressed: _logout, icon: const Icon(Icons.logout), label: const Text('Odjavi se')),
      ],
    );
  }
}

class _LogEntry {
  const _LogEntry(this.time, this.hub, this.text);

  final String time;
  final String hub;
  final String text;
}

class _SessionCard extends StatelessWidget {
  const _SessionCard();

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final unread = context.select<NotificationProvider, int>((p) => p.unreadCount);
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.section),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Prijavljeni gost', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Text('${user?.fullName ?? ''}  (@${user?.username ?? ''})'),
            Text(user?.email ?? '', style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
            Text(
              'Uloga: ${user?.roles.join(', ') ?? ''}',
              style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.muted),
            ),
            const Divider(height: 24),
            Row(children: [const _ConnectionStatus(), const Spacer(), Text('Nepročitanih: $unread')]),
          ],
        ),
      ),
    );
  }
}

class _ConnectionStatus extends StatelessWidget {
  const _ConnectionStatus();

  @override
  Widget build(BuildContext context) {
    final service = context.read<SignalRService>();
    return ValueListenableBuilder<RealtimeStatus>(
      valueListenable: service.status,
      builder: (context, status, _) {
        final (label, color) = switch (status) {
          RealtimeStatus.connected => ('Povezano', AppColors.success),
          RealtimeStatus.connecting => ('Povezivanje…', AppColors.muted),
          RealtimeStatus.reconnecting => ('Ponovno povezivanje…', AppColors.primary),
          RealtimeStatus.disconnected => ('Nije povezano', AppColors.danger),
        };
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, size: 10, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ],
        );
      },
    );
  }
}

class _LogTile extends StatelessWidget {
  const _LogTile({required this.entry});

  final _LogEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.gap),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${entry.time} · ${entry.hub}', style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted)),
              const SizedBox(height: 2),
              Text(entry.text),
            ],
          ),
        ),
      ),
    );
  }
}
