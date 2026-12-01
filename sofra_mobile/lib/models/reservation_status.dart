/// Mora se poklapati sa Sofra.API/Enums/ReservationStatus.cs - API salje enum kao broj.
enum ReservationStatus {
  pending('Na čekanju'),
  confirmed('Potvrđena'),
  rejected('Odbijena'),
  cancelled('Otkazana'),
  completed('Završena'),
  noShow('Nedolazak');

  const ReservationStatus(this.label);

  final String label;

  int get value => index;
}
