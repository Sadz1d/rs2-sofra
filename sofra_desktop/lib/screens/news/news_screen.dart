import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/news_item.dart';
import '../../providers/news_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../utils/image_url.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/empty_view.dart';
import '../../widgets/error_view.dart';
import '../../widgets/filter_bar.dart';
import '../../widgets/loading_view.dart';
import 'widgets/news_form_panel.dart';

class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key});

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  final _searchController = TextEditingController();
  NewsStatus? _statusFilter;

  NewsItem? _editing;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<NewsProvider>().loadAll());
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

  void _openEdit(NewsItem item) => setState(() {
        _editing = item;
        _creating = false;
      });

  void _closePanel() => setState(() {
        _editing = null;
        _creating = false;
      });

  @override
  Widget build(BuildContext context) {
    final news = context.watch<NewsProvider>();

    if (news.loading && news.items.isEmpty) {
      return const LoadingView(message: 'Učitavanje obavijesti...');
    }
    if (news.error != null) {
      return ErrorView(message: news.error!, onRetry: () => news.loadAll());
    }

    final search = _searchController.text.trim().toLowerCase();
    final filtered = news.items.where((item) {
      if (search.isNotEmpty && !item.title.toLowerCase().contains(search)) return false;
      if (_statusFilter != null && item.status != _statusFilter) return false;
      return true;
    }).toList();

    final draftCount = news.items.where((x) => x.status == NewsStatus.draft).length;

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
                  searchHint: 'Pretraži obavijesti...',
                  searchController: _searchController,
                  onSearchChanged: (_) => setState(() {}),
                  extraFilters: [
                    SizedBox(
                      width: 160,
                      child: DropdownButtonFormField<NewsStatus?>(
                        initialValue: _statusFilter,
                        isDense: true,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: const [
                          DropdownMenuItem(value: null, child: Text('Sve')),
                          DropdownMenuItem(value: NewsStatus.published, child: Text('Objavljeno')),
                          DropdownMenuItem(value: NewsStatus.scheduled, child: Text('Zakazano')),
                          DropdownMenuItem(value: NewsStatus.draft, child: Text('Nacrt')),
                          DropdownMenuItem(value: NewsStatus.expired, child: Text('Isteklo')),
                        ],
                        onChanged: (value) => setState(() => _statusFilter = value),
                      ),
                    ),
                  ],
                  trailing: FilledButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('Nova obavijest'),
                    onPressed: _openCreate,
                  ),
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text('${news.items.length} obavijesti · $draftCount nacrt(a)', style: Theme.of(context).textTheme.bodySmall),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: filtered.isEmpty
                      ? const EmptyView(message: 'Nema obavijesti za odabrane filtere.', icon: Icons.campaign_outlined)
                      : GridView.builder(
                          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 320,
                            mainAxisExtent: 220,
                            crossAxisSpacing: 16,
                            mainAxisSpacing: 16,
                          ),
                          itemCount: filtered.length,
                          itemBuilder: (_, index) => _NewsCard(item: filtered[index], onEdit: _openEdit),
                        ),
                ),
              ],
            ),
          ),
        ),
        if (_creating || _editing != null) NewsFormPanel(existing: _editing, onClose: _closePanel),
      ],
    );
  }
}

class _NewsCard extends StatelessWidget {
  const _NewsCard({required this.item, required this.onEdit});

  final NewsItem item;
  final ValueChanged<NewsItem> onEdit;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = resolveImageUrl(item.imageUrl);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x1A000000)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 90,
            child: resolvedUrl != null
                ? CachedNetworkImage(imageUrl: resolvedUrl, fit: BoxFit.cover)
                : Container(
                    color: AppColors.primary.withValues(alpha: 0.7),
                    child: const Icon(Icons.campaign_outlined, color: Colors.white, size: 32),
                  ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.calendar_today_outlined, size: 12, color: Theme.of(context).textTheme.bodySmall?.color),
                      const SizedBox(width: 4),
                      Text(formatDate(item.publishAt), style: Theme.of(context).textTheme.bodySmall),
                      const Spacer(),
                      _StatusPill(status: item.status),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(item.title, style: const TextStyle(fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Expanded(
                    child: Text(item.text, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
                  ),
                  Row(
                    children: [
                      TextButton.icon(
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Uredi'),
                        onPressed: () => onEdit(item),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.danger),
                        label: const Text('Obriši', style: TextStyle(color: AppColors.danger)),
                        onPressed: () => _delete(context),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Brisanje obavijesti',
      message: 'Obrisati obavijest "${item.title}"? Ova radnja se ne može poništiti.',
      confirmLabel: 'Obriši',
      danger: true,
    );
    if (!confirmed || !context.mounted) return;
    final newsProvider = context.read<NewsProvider>();
    try {
      await newsProvider.deleteNews(item.id);
      if (context.mounted) showAppToast(context, 'Obavijest "${item.title}" je obrisana.');
    } catch (e) {
      if (context.mounted) showAppToast(context, e.toString(), isError: true);
    }
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final NewsStatus status;

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (status) {
      NewsStatus.draft => (AppColors.dark, 'Nacrt'),
      NewsStatus.scheduled => (Colors.blue.shade700, 'Zakazano'),
      NewsStatus.published => (AppColors.success, 'Objavljeno'),
      NewsStatus.expired => (Colors.grey.shade600, 'Isteklo'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w600)),
    );
  }
}
