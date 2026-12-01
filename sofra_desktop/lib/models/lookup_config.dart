import 'package:flutter/material.dart';

import '../services/api_client.dart';

enum LookupFieldType { text, multilineText, integer, boolean, country }

/// Jedno polje forme sifarnika. [key] je naziv JSON polja (camelCase) - isti kljuc sa
/// PascalCase pocetnim slovom koristi API za greske validacije po polju.
class LookupField {
  const LookupField({
    required this.key,
    required this.label,
    this.type = LookupFieldType.text,
    this.required = false,
    this.maxLength,
    this.minValue,
    this.hint,
  });

  final String key;
  final String label;
  final LookupFieldType type;
  final bool required;
  final int? maxLength;
  final int? minValue;
  final String? hint;

  String get errorKey => key[0].toUpperCase() + key.substring(1);
}

class LookupColumn {
  const LookupColumn(this.label, this.value);

  final String label;
  final String Function(JsonMap item) value;
}

/// Opis jednog sifarnika - jedan generican ekran se konfigurise ovim zapisima,
/// nema posebnog ekrana po sifarniku.
class LookupConfig {
  const LookupConfig({
    required this.id,
    required this.title,
    required this.path,
    required this.icon,
    required this.newTitle,
    required this.editTitle,
    required this.addLabel,
    required this.fields,
    required this.columns,
    this.hasImage = false,
    this.filtersByCountry = false,
  });

  final String id;
  final String title;
  final String path;
  final IconData icon;
  final String newTitle;
  final String editTitle;
  final String addLabel;
  final List<LookupField> fields;
  final List<LookupColumn> columns;
  final bool hasImage;
  final bool filtersByCountry;
}

String _text(JsonMap item, String key) => (item[key] as String?)?.trim().isNotEmpty == true ? item[key] as String : '—';

String _yesNo(JsonMap item, String key) => (item[key] as bool? ?? false) ? 'Da' : 'Ne';

const _nameField = LookupField(key: 'name', label: 'Naziv', required: true, maxLength: 50);

final LookupConfig kCountriesLookup = LookupConfig(
  id: 'countries',
  title: 'Države',
  path: '/api/countries',
  icon: Icons.public_outlined,
  newTitle: 'Nova država',
  editTitle: 'Uredi državu',
  addLabel: 'Dodaj državu',
  fields: const [
    LookupField(key: 'name', label: 'Naziv', required: true, maxLength: 100),
    LookupField(key: 'code', label: 'Šifra', maxLength: 5, hint: 'Npr. BA'),
  ],
  columns: [
    LookupColumn('Naziv', (item) => item['name'] as String),
    LookupColumn('Šifra', (item) => _text(item, 'code')),
  ],
);

/// Konfiguracija sifarnika po id-u; koristi je dropdown za strani kljuc kad otvara formu za dodavanje zapisa.
LookupConfig lookupConfigById(String id) => kLookups.firstWhere((config) => config.id == id);

final List<LookupConfig> kLookups = [
  LookupConfig(
    id: 'menu-categories',
    title: 'Kategorije jela',
    path: '/api/menu-categories',
    icon: Icons.restaurant_menu_outlined,
    newTitle: 'Nova kategorija',
    editTitle: 'Uredi kategoriju',
    addLabel: 'Dodaj kategoriju',
    hasImage: true,
    fields: const [
      LookupField(key: 'name', label: 'Naziv', required: true, maxLength: 100),
      LookupField(key: 'description', label: 'Opis', type: LookupFieldType.multilineText, maxLength: 1000),
      LookupField(key: 'sortOrder', label: 'Redoslijed prikaza', type: LookupFieldType.integer, required: true, minValue: 0),
      LookupField(key: 'isActive', label: 'Aktivna', type: LookupFieldType.boolean),
    ],
    columns: [
      LookupColumn('Naziv', (item) => item['name'] as String),
      LookupColumn('Opis', (item) => _text(item, 'description')),
      LookupColumn('Redoslijed', (item) => '${item['sortOrder']}'),
      LookupColumn('Aktivna', (item) => _yesNo(item, 'isActive')),
    ],
  ),
  LookupConfig(
    id: 'allergens',
    title: 'Alergeni',
    path: '/api/allergens',
    icon: Icons.warning_amber_outlined,
    newTitle: 'Novi alergen',
    editTitle: 'Uredi alergen',
    addLabel: 'Dodaj alergen',
    fields: const [_nameField],
    columns: [LookupColumn('Naziv', (item) => item['name'] as String)],
  ),
  LookupConfig(
    id: 'dietary-tags',
    title: 'Prehrambene oznake',
    path: '/api/dietary-tags',
    icon: Icons.eco_outlined,
    newTitle: 'Nova oznaka',
    editTitle: 'Uredi oznaku',
    addLabel: 'Dodaj oznaku',
    fields: const [_nameField],
    columns: [LookupColumn('Naziv', (item) => item['name'] as String)],
  ),
  LookupConfig(
    id: 'zones',
    title: 'Zone',
    path: '/api/zones',
    icon: Icons.deck_outlined,
    newTitle: 'Nova zona',
    editTitle: 'Uredi zonu',
    addLabel: 'Dodaj zonu',
    fields: const [
      _nameField,
      LookupField(key: 'capacity', label: 'Kapacitet (broj mjesta)', type: LookupFieldType.integer, required: true, minValue: 1),
    ],
    columns: [
      LookupColumn('Naziv', (item) => item['name'] as String),
      LookupColumn('Kapacitet', (item) => '${item['capacity']}'),
    ],
  ),
  LookupConfig(
    id: 'table-types',
    title: 'Tipovi stolova',
    path: '/api/table-types',
    icon: Icons.table_restaurant_outlined,
    newTitle: 'Novi tip stola',
    editTitle: 'Uredi tip stola',
    addLabel: 'Dodaj tip stola',
    fields: const [_nameField],
    columns: [LookupColumn('Naziv', (item) => item['name'] as String)],
  ),
  LookupConfig(
    id: 'payment-methods',
    title: 'Načini plaćanja',
    path: '/api/payment-methods',
    icon: Icons.payments_outlined,
    newTitle: 'Novi način plaćanja',
    editTitle: 'Uredi način plaćanja',
    addLabel: 'Dodaj način plaćanja',
    fields: const [
      _nameField,
      LookupField(key: 'code', label: 'Šifra', maxLength: 20, hint: 'Npr. CASH'),
    ],
    columns: [
      LookupColumn('Naziv', (item) => item['name'] as String),
      LookupColumn('Šifra', (item) => _text(item, 'code')),
    ],
  ),
  LookupConfig(
    id: 'units',
    title: 'Jedinice mjere',
    path: '/api/units',
    icon: Icons.straighten_outlined,
    newTitle: 'Nova jedinica mjere',
    editTitle: 'Uredi jedinicu mjere',
    addLabel: 'Dodaj jedinicu mjere',
    fields: const [
      _nameField,
      LookupField(key: 'abbreviation', label: 'Skraćenica', required: true, maxLength: 10, hint: 'Npr. kg'),
    ],
    columns: [
      LookupColumn('Naziv', (item) => item['name'] as String),
      LookupColumn('Skraćenica', (item) => item['abbreviation'] as String),
    ],
  ),
  LookupConfig(
    id: 'inventory-categories',
    title: 'Kategorije namirnica',
    path: '/api/inventory-categories',
    icon: Icons.inventory_2_outlined,
    newTitle: 'Nova kategorija namirnica',
    editTitle: 'Uredi kategoriju namirnica',
    addLabel: 'Dodaj kategoriju',
    fields: const [LookupField(key: 'name', label: 'Naziv', required: true, maxLength: 100)],
    columns: [LookupColumn('Naziv', (item) => item['name'] as String)],
  ),
  kCountriesLookup,
  LookupConfig(
    id: 'cities',
    title: 'Gradovi',
    path: '/api/cities',
    icon: Icons.location_city_outlined,
    newTitle: 'Novi grad',
    editTitle: 'Uredi grad',
    addLabel: 'Dodaj grad',
    filtersByCountry: true,
    fields: const [
      LookupField(key: 'name', label: 'Naziv', required: true, maxLength: 100),
      LookupField(key: 'countryId', label: 'Država', type: LookupFieldType.country, required: true),
    ],
    columns: [
      LookupColumn('Naziv', (item) => item['name'] as String),
      LookupColumn('Država', (item) => item['countryName'] as String),
    ],
  ),
];
