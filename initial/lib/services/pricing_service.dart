import '../models/booking.dart';
import '../models/care_option.dart';
import '../models/price_breakdown.dart';
import '../models/room.dart';

/// Pure v1 pricing. Integer cents only; no floating point money anywhere.
class PricingService {
  const PricingService();

  /// Quote for one cat in one room with the selected care services.
  ///
  /// v1 contract:
  ///  * lodging = room nightly rate x nights;
  ///  * care = sum of selected care prices x nights (services are per night);
  ///  * a 7-night-or-longer stay receives 10% off lodging only;
  ///  * care is never discounted;
  ///  * a comp trial or a written-off stay is free: every money field is zero.
  PriceBreakdown quote({
    required Room room,
    required DateTime checkIn,
    required DateTime checkOut,
    required List<CareOption> careOptions,
    bool compTrial = false,
    bool wroteOff = false,
  }) {
    final int nights = nightsBetween(checkIn, checkOut);
    if (nights <= 0) {
      throw ArgumentError('Stay must be at least one night');
    }
    if (compTrial || wroteOff) {
      return PriceBreakdown(
        nights: nights,
        lodgingCents: 0,
        careCents: 0,
        discountCents: 0,
        totalCents: 0,
      );
    }
    final int lodging = room.nightlyRateCents * nights;
    final int carePerNight = careOptions.fold<int>(
      0,
      (int sum, CareOption c) => sum + c.priceCents,
    );
    final int care = carePerNight * nights;
    final int discount = nights >= 7 ? lodging ~/ 10 : 0;
    final int gross = lodging - discount + care;
    return PriceBreakdown(
      nights: nights,
      lodgingCents: lodging,
      careCents: care,
      discountCents: discount,
      totalCents: gross,
    );
  }
}
