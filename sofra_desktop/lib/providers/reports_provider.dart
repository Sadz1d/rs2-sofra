import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/api_exception.dart';
import '../services/api_client.dart';
import '../utils/formatting.dart';

enum ReportType {
  revenue(
    title: 'Izvještaj o prometu',
    description: 'Promet po danima, kategorijama jela, načinu plaćanja i konobaru',
    path: '/api/reports/revenue',
    filePrefix: 'promet',
    icon: Icons.trending_up,
  ),
  inventory(
    title: 'Izvještaj o stanju zaliha',
    description: 'Trenutno stanje i vrijednost zaliha, artikli ispod minimuma i kretanje u periodu',
    path: '/api/reports/inventory',
    filePrefix: 'zalihe',
    icon: Icons.inventory_2_outlined,
  ),
  reservations(
    title: 'Izvještaj o rezervacijama',
    description: 'Statusi rezervacija, zauzetost po zonama i odbijeni zahtjevi s razlozima',
    path: '/api/reports/reservations',
    filePrefix: 'rezervacije',
    icon: Icons.event_available_outlined,
  );

  const ReportType({
    required this.title,
    required this.description,
    required this.path,
    required this.filePrefix,
    required this.icon,
  });

  final String title;
  final String description;
  final String path;
  final String filePrefix;
  final IconData icon;
}

class GeneratedReport {
  const GeneratedReport({required this.type, required this.range, required this.bytes});

  final ReportType type;
  final DateTimeRange range;
  final Uint8List bytes;

  String get fileName =>
      '${type.filePrefix}-${apiDateOnly(range.start).replaceAll('-', '')}-${apiDateOnly(range.end).replaceAll('-', '')}.pdf';
}

/// PDF se uvijek generise na serveru - ovdje se drze samo primljeni bajtovi zadnjeg izvjestaja
/// koji se prikazuje u pregledu, preuzima na disk ili salje na stampac.
class ReportsProvider extends ChangeNotifier {
  ReportsProvider({required this.apiClient});

  final ApiClient apiClient;

  ReportType? generating;
  String? error;
  GeneratedReport? current;
  (ReportType, DateTimeRange)? _lastRequest;

  Future<void> retry() async {
    final last = _lastRequest;
    if (last != null) await generate(last.$1, last.$2);
  }

  Future<void> generate(ReportType type, DateTimeRange range) async {
    _lastRequest = (type, range);
    generating = type;
    error = null;
    notifyListeners();
    try {
      final bytes = await apiClient.getBytes(
        type.path,
        query: {'dateFrom': apiDateOnly(range.start), 'dateTo': apiDateOnly(range.end)},
      );
      current = GeneratedReport(type: type, range: range, bytes: bytes);
    } catch (e) {
      error = e is ApiException ? e.message : 'Došlo je do greške pri generisanju izvještaja.';
    } finally {
      generating = null;
      notifyListeners();
    }
  }
}
