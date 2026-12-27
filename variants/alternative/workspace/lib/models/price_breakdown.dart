/// Line items of a booking quote. All amounts are integer cents.
///
/// Release 2.0 adds the companion's flat nightly fee and the number of cats
/// the stay covers. Legacy (v1.4) bookings have no companion fee and cover a
/// single cat, hence the defaults.
class PriceBreakdown {
  const PriceBreakdown({
    required this.nights,
    required this.lodgingCents,
    required this.careCents,
    required this.discountCents,
    required this.totalCents,
    this.companionCents = 0,
    this.guestCount = 1,
  });

  final int nights;

  /// Primary cat's room charge before any long-stay discount.
  final int lodgingCents;

  /// Flat companion fee for the whole stay (2,400 cents per night).
  final int companionCents;

  /// Care services for every cat in the suite, every night.
  final int careCents;

  /// Long-stay saving. Applies to the primary's room charge only.
  final int discountCents;

  final int totalCents;

  /// 1 for a solo stay, 2 when a bonded companion shares the suite.
  final int guestCount;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'nights': nights,
        'lodgingCents': lodgingCents,
        'careCents': careCents,
        'discountCents': discountCents,
        'totalCents': totalCents,
        // Party fields are always written by v2. Older readers ignore them;
        // v2 readers default them to 1 and 0 when absent.
        'guestCount': guestCount,
        'companionCents': companionCents,
      };

  /// Reads a stored price. Documents from v1.4 have neither [guestCount] nor
  /// [companionCents]; they were always solo stays, so 1 and 0 are used.
  static PriceBreakdown fromJson(Map<String, dynamic> p) => PriceBreakdown(
        nights: p['nights'] as int,
        lodgingCents: p['lodgingCents'] as int,
        companionCents: p['companionCents'] as int? ?? 0,
        careCents: p['careCents'] as int,
        discountCents: p['discountCents'] as int,
        totalCents: p['totalCents'] as int,
        guestCount: p['guestCount'] as int? ?? 1,
      );
}
