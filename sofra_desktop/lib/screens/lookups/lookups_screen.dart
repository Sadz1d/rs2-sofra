import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/api_exception.dart';
import '../../models/lookup_config.dart';
import '../../providers/lookups_provider.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../utils/image_url.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/empty_view.dart';
import '../../widgets/error_view.dart';
import '../../widgets/filter_bar.dart';
import '../../widgets/loading_view.dart';
import '../../widgets/paginated_table.dart';
import '../../widgets/side_panel.dart';
import 'widgets/lookup_form.dart';

/// Ispod ove sirine bocna forma se otvara kao dijalog umjesto kao panel uz tabelu.
const double _inlinePanelMinWidth = 1250;

class LookupsScreen extends StatefulWidget {
  const LookupsScreen({super.key});

  @override
  State<LookupsScreen> createState() => _LookupsScreenState();
}

class _LookupsScreenState extends State<LookupsScreen> {
  final _searchController = TextEditingController();
  Timer? _searchDebounce;

  JsonMap? _editing;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final lookups = context.read<LookupsProvider>();
      _searchController.text = lookups.search;
      lookups.load();
      lookups.loadCountries();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _closePanel() => setState(() {
        _editing = null;
        _creating = false;
      });

  Future<void> _openForm(LookupConfig config, {JsonMap? existing}) async {
    final wide = MediaQuery.sizeOf(context).width >= _inlinePanelMinWidth;
    if (wide) {
      setState(() {
        _editing = existing;
        _creating = existing == null;
      });
      return;
    }
    await showDialog<JsonMap>(
      context: context,
      builder: (_) => LookupFormDialog(config: config, existing: existing),
    );
  }

  Future<void> _selectLookup(LookupConfig config) async {
    _closePanel();
    _searchController.clear();
    await context.read<LookupsProvider>().select(config);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) context.read<LookupsProvider>().setSearch(value);
    });
  }

  Future<void> _delete(LookupConfig config, JsonMap item) async {
    final name = item['name'] as String;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Brisanje zapisa',
      message: 'Obrisati zapis "$name" iz šifarnika "${config.title}"? Radnja je nepovratna.',
      confirmLabel: 'Obriši',
      danger: true,
    );
    if (!confirmed || !mounted) return;
    final lookups = context.read<LookupsProvider>();
    try {
      await lookups.delete(config, item['id'] as int);
      if (!mounted) return;
      if (_editing?['id'] == item['id']) _closePanel();
      showAppToast(context, 'Zapis "$name" je obrisan iz šifarnika "${config.title}".');
    } on ApiException catch (e) {
      if (mounted) await _showBlockedDialog(e.message);
    } catch (e) {
      if (mounted) showAppToast(context, 'Brisanje nije uspjelo: $e', isError: true);
    }
  }

  Future<void> _showBlockedDialog(String message) {
    return showDialog<void>(
      context: context,
      builder: (context) => AppDialog(
        icon: const Icon(Icons.block, color: AppColors.danger),
        title: 'Brisanje nije moguće',
        content: Text(message),
        actions: [FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('U redu'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lookups = context.watch<LookupsProvider>();
    final config = lookups.selected;
    final showPanel = _creating || _editing != null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 760;
              return Padding(
                padding: AppSpacing.screen,
                child: compact
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _LookupDropdown(selected: config, onSelected: _selectLookup),
                          const SizedBox(height: 12),
                          Expanded(child: _buildContent(lookups, config)),
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(width: 230, child: _LookupList(selected: config, onSelected: _selectLookup)),
                          const SizedBox(width: 16),
                          Expanded(child: _buildContent(lookups, config)),
                        ],
                      ),
              );
            },
          ),
        ),
        if (showPanel)
          SidePanel(
            width: 380,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _creating ? config.newTitle : config.editTitle,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(icon: const Icon(Icons.close), tooltip: 'Zatvori', onPressed: _closePanel),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: LookupForm(
                      key: ValueKey('${config.id}-${_editing?['id'] ?? 'new'}'),
                      config: config,
                      existing: _editing,
                      onSaved: (_) => _closePanel(),
                      onCancel: _closePanel,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildContent(LookupsProvider lookups, LookupConfig config) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(config.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(width: 8),
            Text('${lookups.totalCount} zapisa', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        const SizedBox(height: 12),
        FilterBar(
          searchHint: 'Pretraži ${config.title.toLowerCase()}...',
          searchController: _searchController,
          onSearchChanged: _onSearchChanged,
          extraFilters: [
            if (config.filtersByCountry)
              SizedBox(
                width: 200,
                child: AppDropdown<int?>(
                  label: 'Država',
                  dense: true,
                  value: lookups.countryFilter,
                  options: [
                    const DropdownOption(null, 'Sve'),
                    for (final country in lookups.countries) DropdownOption(country.id, country.name),
                  ],
                  onChanged: lookups.setCountryFilter,
                ),
              ),
          ],
          trailing: FilledButton.icon(
            icon: const Icon(Icons.add),
            label: Text(config.addLabel),
            onPressed: () => _openForm(config),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(child: _buildTable(lookups, config)),
      ],
    );
  }

  Widget _buildTable(LookupsProvider lookups, LookupConfig config) {
    if (lookups.loading && lookups.items.isEmpty) {
      return const LoadingView(message: 'Učitavanje šifarnika...');
    }
    if (lookups.error != null) {
      return ErrorView(message: lookups.error!, onRetry: lookups.load);
    }
    if (lookups.items.isEmpty) {
      return EmptyView(
        message: lookups.search.isEmpty && lookups.countryFilter == null
            ? 'Šifarnik "${config.title}" je prazan.'
            : 'Nema zapisa za odabranu pretragu.',
        icon: config.icon,
      );
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: PaginatedTable<JsonMap>(
        columns: [
          for (final column in config.columns) PaginatedTableColumn(label: column.label),
          const PaginatedTableColumn(label: 'Akcije'),
        ],
        items: lookups.items,
        isLoading: lookups.loading,
        page: lookups.page,
        pageSize: LookupsProvider.pageSize,
        totalCount: lookups.totalCount,
        onPageChanged: lookups.goToPage,
        rowBuilder: (item) => [
          for (var i = 0; i < config.columns.length; i++)
            DataCell(i == 0 && config.hasImage ? _NameWithImage(item: item, text: config.columns[i].value(item)) : Text(config.columns[i].value(item))),
          DataCell(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  tooltip: 'Uredi',
                  onPressed: () => _openForm(config, existing: item),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
                  tooltip: 'Obriši',
                  onPressed: () => _delete(config, item),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NameWithImage extends StatelessWidget {
  const _NameWithImage({required this.item, required this.text});

  final JsonMap item;
  final String text;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = resolveImageUrl(item['imageUrl'] as String?);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            width: 36,
            height: 36,
            child: resolvedUrl != null
                ? CachedNetworkImage(imageUrl: resolvedUrl, fit: BoxFit.cover)
                : Container(color: const Color(0xFFF0EBE3), child: const Icon(Icons.restaurant, size: 18, color: Colors.black26)),
          ),
        ),
        const SizedBox(width: 10),
        Text(text),
      ],
    );
  }
}

class _LookupList extends StatelessWidget {
  const _LookupList({required this.selected, required this.onSelected});

  final LookupConfig selected;
  final ValueChanged<LookupConfig> onSelected;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListView(
        padding: const EdgeInsets.all(8),
        children: [
          for (final config in kLookups)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Material(
                color: config.id == selected.id ? AppColors.primary.withValues(alpha: 0.12) : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => onSelected(config),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        Icon(config.icon, size: 18, color: config.id == selected.id ? AppColors.primary : Colors.black54),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            config.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: config.id == selected.id ? FontWeight.w600 : FontWeight.normal,
                              color: config.id == selected.id ? AppColors.primary : AppColors.dark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LookupDropdown extends StatelessWidget {
  const _LookupDropdown({required this.selected, required this.onSelected});

  final LookupConfig selected;
  final ValueChanged<LookupConfig> onSelected;

  @override
  Widget build(BuildContext context) {
    return AppDropdown<String>(
      label: 'Šifarnik',
      value: selected.id,
      options: [for (final config in kLookups) DropdownOption(config.id, config.title)],
      onChanged: (id) {
        if (id != null) onSelected(kLookups.firstWhere((c) => c.id == id));
      },
    );
  }
}
