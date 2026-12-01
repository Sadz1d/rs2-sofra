import 'menu_item.dart';

/// Argument ekrana detalja kad se jelo pregleda bez prijave: ekran ne nudi korpu ni omiljena, nego poziv na prijavu.
class BrowseItemArgs {
  const BrowseItemArgs(this.item);

  final MenuItem item;
}
