/// Mora se poklapati sa Sofra.API/Enums/InteractionType.cs - API prima enum kao broj.
enum InteractionType {
  view,
  search,
  favorite,
  recommendationShown,
  recommendationClicked;

  int get value => index;
}
