import '../models/booking.dart';
import '../models/care_option.dart';
import '../models/price_breakdown.dart';
import '../models/room.dart';
import 'pricing_service.dart';

/// A request to hold a room for a cat.
class BookingRequest {
  const BookingRequest({
    required this.catId,
    required this.ownerName,
    required this.roomId,
    required this.checkIn,
    required this.checkOut,
    this.careOptions = const <CareOption>[],
    this.compTrial = false,
  });

  final String catId;
  final String ownerName;
  final RoomId roomId;
  final DateTime checkIn;
  final DateTime checkOut;
  final List<CareOption> careOptions;
  final bool compTrial;
}

/// The single place bookings are created, cancelled and priced.
///
/// v1 behaviour:
///  * a booking is for one cat and takes a whole room;
///  * a room cannot be double-booked for overlapping nights;
///  * the same cat cannot be in two confirmed bookings at once;
///  * a cancelled booking frees the room and its cat, keeps the price it was
///    sold at, and cannot be cancelled a second time.
class BookingEngine {
  BookingEngine({
    List<Booking>? initialBookings,
    PricingService pricing = const PricingService(),
    DateTime Function()? clock,
  })  : _bookings = List<Booking>.of(initialBookings ?? <Booking>[]),
        _pricing = pricing,
        _clock = clock ?? DateTime.now;

  final PricingService _pricing;
  final DateTime Function() _clock;
  final List<Booking> _bookings;

  List<Booking> get bookings => List<Booking>.unmodifiable(_bookings);

  List<Booking> get confirmedBookings =>
      _bookings.where((Booking b) => b.isConfirmed).toList(growable: false);

  Booking? byId(String id) {
    for (final Booking b in _bookings) {
      if (b.id == id) return b;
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

  /// Whether [catId] already has a confirmed stay touching the range.
  bool isCatDoubleBooked(String catId, DateTime checkIn, DateTime checkOut) {
    return _bookings.any((Booking b) =>
        b.isConfirmed &&
        b.catId == catId &&
        staysOverlap(b.checkIn, b.checkOut, checkIn, checkOut));
  }

  /// Informational free-cancellation cutoff: a stay can be cancelled without
  /// charge up to and including two calendar days before check-in. The v1
  /// counter uses this for the label on the booking card; the cancellation
  /// itself never reprices or mutates the recorded total.
  bool isWithinFreeCancellationWindow(DateTime checkIn) {
    final DateTime now = _clock();
    final DateTime today = DateTime.utc(now.year, now.month, now.day);
    final DateTime day = DateTime.utc(checkIn.year, checkIn.month, checkIn.day);
    return today.add(const Duration(days: 2)).isBefore(day) ||
        today.add(const Duration(days: 2)) == day;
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
  /// violates the v1 rules; nothing is stored in that case.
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
    if (!isRoomAvailable(request.roomId, request.checkIn, request.checkOut)) {
      throw ArgumentError('${room.name} is already booked for those nights');
    }
    if (isCatDoubleBooked(request.catId, request.checkIn, request.checkOut)) {
      throw ArgumentError('This cat already has a stay on those nights');
    }
    final List<CareOption> care = request.careOptions.toSet().toList()
      ..sort((CareOption a, CareOption b) => a.index.compareTo(b.index));
    final PriceBreakdown price = _pricing.quote(
      room: room,
      checkIn: request.checkIn,
      checkOut: request.checkOut,
      careOptions: care,
      compTrial: request.compTrial,
    );
    final Booking booking = Booking(
      id: _nextId(),
      catId: request.catId,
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

  /// Cancels a confirmed booking. Cancelling twice is an error.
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
