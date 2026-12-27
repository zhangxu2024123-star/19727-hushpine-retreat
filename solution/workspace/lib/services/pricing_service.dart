import '../models/booking.dart';
import '../models/care_option.dart';
import '../models/price_breakdown.dart';
import '../models/room.dart';

/// Release 2.0 pricing. Integer cents only; no floating point money anywhere.
class PricingService {
  const PricingService();

  /// Flat fee per night for the bonded companion, regardless of the room.
  static const int companionRateCents = 2400;

  /// Long-stay saving rate on the primary's room charge: 10%.
  static const int longStayDiscountPercent = 10;

  /// A stay of this many nights or more is a long stay. v1.4 used 7; the
  /// revised brief lowers the threshold to 5 for new quotes only.
  static const int longStayMinNights = 5;

  /// Quote for a party of one (solo) or two (primary + bonded companion).
  ///
  /// Final rules (revised brief, round 2):
  ///  * [lodgingCents] is the primary cat's room charge: room rate x nights;
  ///  * [discountCents] is 10% of [lodgingCents] for stays of 5 nights or
  ///    more, truncated down to whole cents (integer division), otherwise zero;
  ///  * [companionCents] is a flat 2,400 cents per night for the companion,
  ///    when [hasCompanion] is true, and never receives the discount;
  ///  * [careCents] is the summed catalogue price of the selected options per
  ///    night, charged once per cat in the suite: x1 solo, x2 with companion;
  ///  * [totalCents] = lodging - discount + companion + care;
  ///  * a complimentary trial or a written-off stay is free: every money
  ///    field is zero, but nights and guestCount still describe the stay;
  ///  * [guestCount] is 2 with a companion, otherwise 1.
  PriceBreakdown quote({
    required Room room,
    required DateTime checkIn,
    required DateTime checkOut,
    required List<CareOption> careOptions,
    bool compTrial = false,
    bool wroteOff = false,
    bool hasCompanion = false,
  }) {
    final int nights = nightsBetween(checkIn, checkOut);
    if (nights <= 0) {
      throw ArgumentError('Stay must be at least one night');
    }
    final int guestCount = hasCompanion ? 2 : 1;
    if (compTrial || wroteOff) {
      return PriceBreakdown(
        nights: nights,
        lodgingCents: 0,
        careCents: 0,
        discountCents: 0,
        totalCents: 0,
        guestCount: guestCount,
      );
    }
    final int lodging = room.nightlyRateCents * nights;
    final int discount = nights >= longStayMinNights ? lodging * longStayDiscountPercent ~/ 100 : 0;
    final int companion = hasCompanion ? companionRateCents * nights : 0;
    final int carePerCatPerNight = careOptions.fold<int>(
      0,
      (int sum, CareOption c) => sum + c.priceCents,
    );
    final int care = carePerCatPerNight * nights * guestCount;
    final int total = lodging - discount + companion + care;
    return PriceBreakdown(
      nights: nights,
      lodgingCents: lodging,
      companionCents: companion,
      careCents: care,
      discountCents: discount,
      totalCents: total,
      guestCount: guestCount,
    );
  }
}
