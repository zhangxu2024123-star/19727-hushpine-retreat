/// Extra care services that can be attached to a stay.
enum CareOption {
  grooming('Grooming brush-out', 2500),
  dentalTreats('Dental treats', 1800),
  oneOnOnePlay('One-on-one play session', 3000);

  const CareOption(this.label, this.priceCents);

  final String label;

  /// Catalogue price per night, in integer cents.
  final int priceCents;
}
