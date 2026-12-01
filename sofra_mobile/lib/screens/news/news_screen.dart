import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/news_item.dart';
import '../../services/news_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/paged_list_controller.dart';
import '../../utils/routes.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/paged_list_view.dart';
import '../../widgets/search_field.dart';
import 'news_card.dart';

/// Obavijesti restorana (m13): lista aktuelnih objava, najnovije prve, s pretragom po naslovu i tekstu. Dodir na
/// obavijest otvara njen detalj.
class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key, this.browseOnly = false});

  /// Pregled bez prijave: nema zvona notifikacija.
  final bool browseOnly;

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  late final NewsService _news = context.read<NewsService>();
  late final PagedListController<NewsItem> _items = PagedListController(
    fetch: (page, size) => _news.list(page, size, search: _search),
  )..refresh();

  String _search = '';

  @override
  void dispose() {
    _items.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    setState(() => _search = value);
    _items.refresh(clear: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Obavijesti restorana'),
        actions: [if (!widget.browseOnly) const NotificationBell(), const SizedBox(width: AppSpacing.screenInset)],
      ),
      body: PagedListView<NewsItem>(
        controller: _items,
        header: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenInset, AppSpacing.gap, AppSpacing.screenInset, 0),
          child: SearchField(hint: 'Pretraži obavijesti', onChanged: _onSearch),
        ),
        itemBuilder: (context, item, _) => NewsCard(
          item: item,
          onTap: () => Navigator.of(context).pushNamed(AppRoutes.newsDetail, arguments: item),
        ),
        emptyMessage: _search.isEmpty ? 'Trenutno nema obavijesti.' : 'Nijedna obavijest ne odgovara pretrazi.',
        emptyIcon: _search.isEmpty ? Icons.campaign_outlined : Icons.search_off,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenInset, vertical: AppSpacing.gap),
      ),
    );
  }
}
