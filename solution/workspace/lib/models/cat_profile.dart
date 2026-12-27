/// A cat on the retreat's roster.
///
/// The profile is referenced by id from bookings; names are never the key.
class CatProfile {
  const CatProfile({
    required this.id,
    required this.name,
    required this.breed,
    required this.ageYears,
    required this.bondId,
    this.notes = '',
  });

  /// Stable roster id such as `cat-mochi`. Never derived from the display name.
  final String id;

  /// Display name. Different cats may share the same name.
  final String name;
  final String breed;
  final int ageYears;

  /// The bond this cat belongs to. Cats with the same bond have already been
  /// observed to cohabit calmly. From release 2.0 a cat may bring exactly one
  /// housemate from the same bond to share a two-berth suite.
  final String bondId;

  final String notes;

  bool get isValidAge => ageYears >= 0 && ageYears <= 40;
}
