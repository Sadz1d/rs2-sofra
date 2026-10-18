import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../providers/reports_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/date_range_field.dart';
import '../../widgets/empty_view.dart';
import '../../widgets/error_view.dart';
import '../../widgets/loading_view.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late final Map<ReportType, DateTimeRange?> _ranges;
  final Map<ReportType, String?> _rangeErrors = {};

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    final end = DateTime(today.year, today.month, today.day);
    final defaultRange = DateTimeRange(start: end.subtract(const Duration(days: 29)), end: end);
    _ranges = {for (final type in ReportType.values) type: defaultRange};
  }

  void _generate(ReportType type) {
    final range = _ranges[type];
    if (range == null) {
      setState(() => _rangeErrors[type] = 'Odaberite period izvještaja.');
      return;
    }
    context.read<ReportsProvider>().generate(type, range);
  }

  @override
  Widget build(BuildContext context) {
    final reports = context.watch<ReportsProvider>();

    final cards = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final type in ReportType.values) ...[
          _ReportCard(
            type: type,
            range: _ranges[type],
            errorText: _rangeErrors[type],
            isGenerating: reports.generating == type,
            isBusy: reports.generating != null,
            onRangeChanged: (range) => setState(() {
              _ranges[type] = range;
              _rangeErrors[type] = null;
            }),
            onGenerate: () => _generate(type),
          ),
          const SizedBox(height: 16),
        ],
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1000) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 5, child: SingleChildScrollView(child: cards)),
                const SizedBox(width: 24),
                const Expanded(flex: 4, child: _PreviewPanel()),
              ],
            ),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cards,
              const SizedBox(height: 520, child: _PreviewPanel()),
            ],
          ),
        );
      },
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.type,
    required this.range,
    required this.errorText,
    required this.isGenerating,
    required this.isBusy,
    required this.onRangeChanged,
    required this.onGenerate,
  });

  final ReportType type;
  final DateTimeRange? range;
  final String? errorText;
  final bool isGenerating;
  final bool isBusy;
  final ValueChanged<DateTimeRange> onRangeChanged;
  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(type.icon, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(type.title, style: theme.textTheme.titleMedium),
                      Text(type.description, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            DateRangeField(label: 'Period', value: range, errorText: errorText, onChanged: onRangeChanged),
            const SizedBox(height: 16),
            Tooltip(
              message: isBusy && !isGenerating ? 'Sačekajte da se završi generisanje drugog izvještaja.' : '',
              child: FilledButton.icon(
                onPressed: isBusy ? null : onGenerate,
                icon: isGenerating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: Text(isGenerating ? 'Generisanje...' : 'Generiši pregled'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewPanel extends StatelessWidget {
  const _PreviewPanel();

  Future<void> _download(BuildContext context, GeneratedReport report) async {
    try {
      final saved = await FilePicker.saveFile(
        dialogTitle: 'Sačuvaj izvještaj',
        fileName: report.fileName,
        bytes: report.bytes,
        mimeType: 'application/pdf',
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      if (saved != null && context.mounted) {
        showAppToast(context, 'Izvještaj je sačuvan: ${saved.toFilePath()}');
      }
    } catch (e) {
      if (context.mounted) showAppToast(context, 'Izvještaj nije moguće sačuvati: $e', isError: true);
    }
  }

  Future<void> _print(BuildContext context, GeneratedReport report) async {
    try {
      final printed = await Printing.layoutPdf(onLayout: (_) async => report.bytes, name: report.fileName);
      if (printed && context.mounted) showAppToast(context, 'Izvještaj je poslan na štampač.');
    } catch (e) {
      if (context.mounted) showAppToast(context, 'Ispis nije uspio: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reports = context.watch<ReportsProvider>();
    final report = reports.current;
    const noReportReason = 'Prvo generišite izvještaj.';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    report != null ? 'Pregled · ${report.type.title}' : 'Pregled',
                    style: Theme.of(context).textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Tooltip(
                  message: report != null ? 'Sačuvaj PDF na disk' : noReportReason,
                  child: IconButton(
                    icon: const Icon(Icons.download_outlined),
                    onPressed: report != null ? () => _download(context, report) : null,
                  ),
                ),
                Tooltip(
                  message: report != null ? 'Ispiši na štampaču' : noReportReason,
                  child: IconButton(
                    icon: const Icon(Icons.print_outlined),
                    onPressed: report != null ? () => _print(context, report) : null,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(child: _previewBody(context, reports)),
        ],
      ),
    );
  }

  Widget _previewBody(BuildContext context, ReportsProvider reports) {
    if (reports.generating != null) {
      return const LoadingView(message: 'Generisanje izvještaja...');
    }
    if (reports.error != null) {
      return ErrorView(message: reports.error!, onRetry: reports.retry);
    }
    final report = reports.current;
    if (report == null) {
      return const EmptyView(
        message: 'Odaberite period i generišite izvještaj da biste ga ovdje pregledali.',
        icon: Icons.picture_as_pdf_outlined,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Text(
            'Period: ${formatDate(report.range.start)} – ${formatDate(report.range.end)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        Expanded(
          child: PdfPreview(
            key: ObjectKey(report),
            build: (_) async => report.bytes,
            useActions: false,
            canChangePageFormat: false,
            canChangeOrientation: false,
            canDebug: false,
            allowPrinting: false,
            allowSharing: false,
            pdfFileName: report.fileName,
            loadingWidget: const LoadingView(message: 'Priprema pregleda...'),
          ),
        ),
      ],
    );
  }
}
