import 'care_option.dart';
import 'price_breakdown.dart';
import 'room.dart';

enum BookingStatus { confirmed, cancelled }

/// A confirmed or cancelled stay.
///
/// A booking covers its date range with one party: a primary cat and, from
/// release 2.0, optionally one bonded companion ([companionCatId]). The party
/// owns the whole room. Dates are calendar days; [checkOut] is exclusive, so a
/// stay of 2026-09-01 -> 2026-09-04 is three nights and frees the room on the
/// 4th.
///
/// [price] is a frozen record of what the guest was quoted. It is never
/// recomputed from today's catalogue when a booking is read, cancelled or
/// displayed.
class Booking {
  const Booking({
    required this.id,
    required this.catId,
    required this.ownerName,
    required this.roomId,
    required this.checkIn,
    required this.checkOut,
    required this.careOptions,
    required this.price,
    this.status = BookingStatus.confirmed,
    this.compTrial = false,
    this.wroteOff = false,
    this.companionCatId,
  });

  final String id;
  final String catId;

  /// Roster id of the bonded housemate sharing the suite, or null for solo.
  final String? companionCatId;
  final String ownerName;
  final RoomId roomId;
  final DateTime checkIn;
  final DateTime checkOut;
  final List<CareOption> careOptions;
  final PriceBreakdown price;
  final BookingStatus status;

  /// True for a free trial night granted by the house. The stay still holds
  /// the room, but the guest is never charged for it.
  final bool compTrial;

  /// True when the house waived the full balance (goodwill or owner requested
  /// cancellation inside the free window). The booking still occupies the
  /// room for the purpose of availability until cancelled.
  final bool wroteOff;

  bool get isConfirmed => status == BookingStatus.confirmed;
  bool get isCancelled => status == BookingStatus.cancelled;

  /// Roster ids of every cat this booking occupies, primary first.
  List<String> get guestCatIds => <String>[catId, if (companionCatId != null) companionCatId!];

  Booking copyWith({BookingStatus? status}) => Booking(
        id: id,
        catId: catId,
        ownerName: ownerName,
        roomId: roomId,
        checkIn: checkIn,
        checkOut: checkOut,
        careOptions: careOptions,
        price: price,
        status: status ?? this.status,
        compTrial: compTrial,
        wroteOff: wroteOff,
        companionCatId: companionCatId,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'catId': catId,
        'companionCatId': companionCatId,
        'ownerName': ownerName,
        'roomId': roomId.name,
        'checkIn': formatDay(checkIn),
        'checkOut': formatDay(checkOut),
        'careOptions': careOptions.map((CareOption c) => c.name).toList(),
        'price': price.toJson(),
        'status': status.name,
        'compTrial': compTrial,
        'wroteOff': wroteOff,
      };

  static Booking fromJson(Map<String, dynamic> json) {
    return Booking(
      id: json['id'] as String,
      catId: json['catId'] as String,
      companionCatId: json['companionCatId'] as String?,
      ownerName: json['ownerName'] as String,
      roomId: RoomId.values.byName(json['roomId'] as String),
      checkIn: parseDay(json['checkIn'] as String),
      checkOut: parseDay(json['checkOut'] as String),
      careOptions: (json['careOptions'] as List<dynamic>)
          .map((dynamic e) => CareOption.values.byName(e as String))
          .toList(),
      price: PriceBreakdown.fromJson(Map<String, dynamic>.from(json['price'] as Map<dynamic, dynamic>)),
      status: BookingStatus.values.byName(json['status'] as String),
      compTrial: json['compTrial'] as bool? ?? false,
      wroteOff: json['wroteOff'] as bool? ?? false,
    );
  }
}

/// Serialises a date as an ISO calendar day, e.g. `2026-09-01`.
String formatDay(DateTime day) {
  final String m = day.month.toString().padLeft(2, '0');
  final String d = day.day.toString().padLeft(2, '0');
  return '${day.year.toString().padLeft(4, '0')}-$m-$d';
}

/// Parses `yyyy-MM-dd` into a UTC midnight so day arithmetic is DST-safe.
DateTime parseDay(String iso) {
  final List<String> parts = iso.split('-');
  if (parts.length != 3) {
    throw FormatException('Not a calendar day: $iso');
  }
  return DateTime.utc(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

/// Number of nights between two calendar days. The checkout day is exclusive.
int nightsBetween(DateTime checkIn, DateTime checkOut) {
  final DateTime a = DateTime.utc(checkIn.year, checkIn.month, checkIn.day);
  final DateTime b = DateTime.utc(checkOut.year, checkOut.month, checkOut.day);
  return b.difference(a).inDays;
}

/// Half-open interval overlap: [aStart, aEnd) intersects [bStart, bEnd).
bool staysOverlap(DateTime aStart, DateTime aEnd, DateTime bStart, DateTime bEnd) {
  return aStart.isBefore(bEnd) && bStart.isBefore(aEnd);
}
