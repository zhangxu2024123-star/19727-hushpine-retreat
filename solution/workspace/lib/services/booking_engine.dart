import '../data/seed_data.dart';
import '../models/booking.dart';
import '../models/care_option.dart';
import '../models/cat_profile.dart';
import '../models/price_breakdown.dart';
import '../models/room.dart';
import 'pricing_service.dart';

/// A request to hold a room for a party.
class BookingRequest {
  const BookingRequest({
    required this.catId,
    required this.ownerName,
    required this.roomId,
    required this.checkIn,
    required this.checkOut,
    this.careOptions = const <CareOption>[],
    this.compTrial = false,
    this.companionCatId,
  });

  final String catId;

  /// Optional bonded housemate sharing the suite. Absent or null means solo.
  final String? companionCatId;
  final String ownerName;
  final RoomId roomId;
  final DateTime checkIn;
  final DateTime checkOut;
  final List<CareOption> careOptions;
  final bool compTrial;
}

/// The single place bookings are created, cancelled and priced.
///
/// Release 2.0 party rules:
///  * a booking holds one whole room for one party: the primary [catId] and
///    at most one companion;
///  * a companion requires a two-berth room (Moss Loft, Cedar Den), must be a
///    different cat from the primary, must exist on the supplied roster and
///    must share the primary's non-empty bond; a named companion on a
///    one-berth room is an error, never silently dropped;
///  * both cats occupy the room, so neither may already be in a confirmed
///    stay touching the range (as primary or as companion) and neither may be
///    requested as primary or companion by any conflicting stay;
///  * a single-berth room or solo stay never takes a companion;
///  * cancelling frees the room and every cat in the party, keeps the frozen
///    price, and may be done only once.
class BookingEngine {
  BookingEngine({
    List<Booking>? initialBookings,
    PricingService pricing = const PricingService(),
    DateTime Function()? clock,
    List<CatProfile>? roster,
  })  : _bookings = List<Booking>.of(initialBookings ?? <Booking>[]),
        _pricing = pricing,
        _clock = clock ?? DateTime.now,
        _roster = roster;

  final PricingService _pricing;
  final DateTime Function() _clock;
  final List<Booking> _bookings;
  final List<CatProfile>? _roster;

  List<Booking> get bookings => List<Booking>.unmodifiable(_bookings);

  List<Booking> get confirmedBookings =>
      _bookings.where((Booking b) => b.isConfirmed).toList(growable: false);

  Booking? byId(String id) {
    for (final Booking b in _bookings) {
      if (b.id == id) return b;
    }
    return null;
  }

  CatProfile? _cat(String id) {
    for (final CatProfile c in (_roster ?? kSeedCats)) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Bookings that currently hold [roomId] on at least one night in the range.
  List<Booking> bookingsHoldingRoom(
    RoomId roomId,
    DateTime checkIn,
    DateTime checkOut,
  ) {
    return _bookings
        .where((Booking b) =>
            b.isConfirmed &&
            b.roomId == roomId &&
            staysOverlap(b.checkIn, b.checkOut, checkIn, checkOut))
        .toList(growable: false);
  }

  bool isRoomAvailable(RoomId roomId, DateTime checkIn, DateTime checkOut) =>
      bookingsHoldingRoom(roomId, checkIn, checkOut).isEmpty;

  /// Confirmed bookings that already occupy [catId] on an overlapping night,
  /// counting the cat whether it is the primary guest or a companion.
  List<Booking> bookingsHoldingCat(String catId, DateTime checkIn, DateTime checkOut) {
    return _bookings
        .where((Booking b) =>
            b.isConfirmed &&
            b.guestCatIds.contains(catId) &&
            staysOverlap(b.checkIn, b.checkOut, checkIn, checkOut))
        .toList(growable: false);
  }

  /// Whether [catId] already has a confirmed stay touching the range, as a
  /// primary guest or as somebody's companion.
  bool isCatDoubleBooked(String catId, DateTime checkIn, DateTime checkOut) =>
      bookingsHoldingCat(catId, checkIn, checkOut).isNotEmpty;

  /// The cats that may travel as companion for [primaryCatId] in [roomId]:
  /// every other cat on the roster sharing the primary's non-empty bond, or
  /// none when the room has a single berth. Does not depend on dates.
  List<CatProfile> eligibleCompanions(String? primaryCatId, RoomId? roomId) {
    if (primaryCatId == null || roomId == null) return <CatProfile>[];
    if (roomById(roomId).berths < 2) return <CatProfile>[];
    final CatProfile? primary = _cat(primaryCatId);
    if (primary == null || primary.bondId.isEmpty) return <CatProfile>[];
    return <CatProfile>[
      for (final CatProfile c in (_roster ?? kSeedCats))
        if (c.id != primary.id && c.bondId == primary.bondId) c,
    ];
  }

  /// Informational free-cancellation cutoff: a stay can be cancelled without
  /// charge up to and including two calendar days before check-in. The v2
  /// counter uses this for the label on the booking card; the cancellation
  /// itself never reprices or mutates the recorded total.
  bool isWithinFreeCancellationWindow(DateTime checkIn) {
    final DateTime now = _clock();
    final DateTime today = DateTime.utc(now.year, now.month, now.day);
    final DateTime day = DateTime.utc(checkIn.year, checkIn.month, checkIn.day);
    return !today.add(const Duration(days: 2)).isAfter(day);
  }

  String _nextId() {
    int max = 1000;
    for (final Booking b in _bookings) {
      if (b.id.startsWith('HP-')) {
        final int? n = int.tryParse(b.id.substring(3));
        if (n != null && n > max) max = n;
      }
    }
    return 'HP-${max + 1}';
  }

  /// Creates a confirmed booking. Throws [ArgumentError] when the request
  /// violates the party or availability rules; nothing is stored in that case.
  Booking createBooking(BookingRequest request) {
    final String owner = request.ownerName.trim();
    if (owner.isEmpty) {
      throw ArgumentError('Owner name is required');
    }
    final int nights = nightsBetween(request.checkIn, request.checkOut);
    if (nights <= 0) {
      throw ArgumentError('Check-out must be after check-in');
    }
    final Room room = roomById(request.roomId);

    // ---- party validation happens before anything is written ----
    final String? companionId = request.companionCatId;
    if (companionId != null) {
      if (room.berths < 2) {
        throw ArgumentError('${room.name} has one berth and cannot host a companion');
      }
      if (companionId == request.catId) {
        throw ArgumentError('The companion must be a different cat from the primary guest');
      }
      final CatProfile? primary = _cat(request.catId);
      final CatProfile? companion = _cat(companionId);
      if (primary == null) {
        throw ArgumentError('Unknown primary cat: ${request.catId}');
      }
      if (companion == null) {
        throw ArgumentError('Unknown companion cat: $companionId');
      }
      if (primary.bondId.isEmpty || companion.bondId != primary.bondId) {
        throw ArgumentError('${companion.name} is not bonded to ${primary.name}');
      }
    }

    // ---- availability: the room and every cat in the party ----
    if (!isRoomAvailable(request.roomId, request.checkIn, request.checkOut)) {
      throw ArgumentError('${room.name} is already booked for those nights');
    }
    if (isCatDoubleBooked(request.catId, request.checkIn, request.checkOut)) {
      throw ArgumentError('This cat already has a stay on those nights');
    }
    if (companionId != null && isCatDoubleBooked(companionId, request.checkIn, request.checkOut)) {
      throw ArgumentError('The companion already has a stay on those nights');
    }

    final List<CareOption> care = request.careOptions.toSet().toList()
      ..sort((CareOption a, CareOption b) => a.index.compareTo(b.index));
    final PriceBreakdown price = _pricing.quote(
      room: room,
      checkIn: request.checkIn,
      checkOut: request.checkOut,
      careOptions: care,
      compTrial: request.compTrial,
      hasCompanion: companionId != null,
    );
    final Booking booking = Booking(
      id: _nextId(),
      catId: request.catId,
      companionCatId: companionId,
      ownerName: owner,
      roomId: request.roomId,
      checkIn: request.checkIn,
      checkOut: request.checkOut,
      careOptions: care,
      price: price,
      compTrial: request.compTrial,
    );
    _bookings.add(booking);
    return booking;
  }

  /// Cancels a confirmed booking, releasing its room and every cat in its
  /// party. The frozen price is kept untouched.
  Booking cancelBooking(String id) {
    final int index = _bookings.indexWhere((Booking b) => b.id == id);
    if (index < 0) {
      throw ArgumentError('No such booking: $id');
    }
    final Booking existing = _bookings[index];
    if (existing.isCancelled) {
      throw ArgumentError('Booking $id is already cancelled');
    }
    final Booking cancelled = existing.copyWith(status: BookingStatus.cancelled);
    _bookings[index] = cancelled;
    return cancelled;
  }
}
