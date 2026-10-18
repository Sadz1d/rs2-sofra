import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/paged_list_controller.dart';
import 'form_message.dart';
import 'state_views.dart';

/// Lista s beskonacnim skrolom: dohvata sljedecu stranicu kad korisnik stigne pred kraj, povlacenjem se osvjezava,
/// a prazno stanje, ucitavanje i greska s ponovnim pokusajem su ugradjeni. Pozivalac drzi [controller] i
/// poziva `controller.refresh()` jednom pri otvaranju ekrana.
class PagedListView<T> extends StatefulWidget {
  const PagedListView({
    super.key,
    required this.controller,
    required this.itemBuilder,
    required this.emptyMessage,
    this.emptyIcon = Icons.inbox_outlined,
    this.padding = AppSpacing.screen,
    this.separator = AppSpacing.gap,
    this.header,
  });

  final PagedListController<T> controller;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final String emptyMessage;
  final IconData emptyIcon;
  final EdgeInsetsGeometry padding;
  final double separator;

  /// Sadrzaj iznad stavki koji se skrola s njima (npr. kategorije, filteri).
  final Widget? header;

  @override
  State<PagedListView<T>> createState() => _PagedListViewState<T>();
}

class _PagedListViewState<T> extends State<PagedListView<T>> {
  static const _loadMoreThreshold = 300.0;

  final _scroll = ScrollController();

  PagedListController<T> get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _controller.addListener(_fillViewport);
  }

  @override
  void didUpdateWidget(covariant PagedListView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_fillViewport);
      widget.controller.addListener(_fillViewport);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_fillViewport);
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_controller.loadMoreError == null && _scroll.position.extentAfter < _loadMoreThreshold) {
      _controller.loadMore();
    }
  }

  /// Ako prva stranica ne popuni ekran, skrol se nikad ne desi - sljedeca stranica se trazi sama.
  void _fillViewport() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients || _controller.loadMoreError != null) return;
      if (_scroll.position.maxScrollExtent <= 0) _controller.loadMore();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final c = _controller;
        return RefreshIndicator(
          onRefresh: c.refresh,
          child: CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (widget.header != null) SliverToBoxAdapter(child: widget.header),
              ..._bodySlivers(c),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _bodySlivers(PagedListController<T> c) {
    if (c.items.isEmpty) {
      final Widget message;
      if (c.loading) {
        message = const LoadingView();
      } else if (c.error != null) {
        message = ErrorView(message: c.error!, onRetry: () => c.refresh(clear: true));
      } else {
        message = EmptyView(message: widget.emptyMessage, icon: widget.emptyIcon);
      }
      return [SliverFillRemaining(hasScrollBody: false, child: message)];
    }

    return [
      if (c.error != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(AppSpacing.screenInset, AppSpacing.section, AppSpacing.screenInset, 0),
            child: _RetryBanner(message: c.error!, onRetry: c.refresh),
          ),
        ),
      SliverPadding(
        padding: widget.padding,
        sliver: SliverList.separated(
          itemCount: c.items.length,
          itemBuilder: (context, index) => widget.itemBuilder(context, c.items[index], index),
          separatorBuilder: (_, _) => SizedBox(height: widget.separator),
        ),
      ),
      SliverToBoxAdapter(child: _footer(c)),
    ];
  }

  Widget _footer(PagedListController<T> c) {
    if (c.loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.section),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (c.loadMoreError != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screenInset, 0, AppSpacing.screenInset, AppSpacing.section),
        child: _RetryBanner(message: c.loadMoreError!, onRetry: c.loadMore),
      );
    }
    return const SizedBox(height: AppSpacing.section);
  }
}

class _RetryBanner extends StatelessWidget {
  const _RetryBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FormMessage.error(message),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Pokušaj ponovo'),
          ),
        ),
      ],
    );
  }
}
