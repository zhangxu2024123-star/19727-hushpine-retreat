/// Line items of a booking quote. All amounts are integer cents.
class PriceBreakdown {
  const PriceBreakdown({
    required this.nights,
    required this.lodgingCents,
    required this.careCents,
    required this.discountCents,
    required this.totalCents,
  });

  final int nights;
  final int lodgingCents;
  final int careCents;
  final int discountCents;
  final int totalCents;
}
