import 'dart:convert';

import '../data/store.dart';
import '../data/seed_data.dart';
import '../models/booking.dart';
import '../models/cat_profile.dart';
import '../models/room.dart';
import '../services/booking_engine.dart';

/// Application-facing state: the roster, the rooms, and the live engine.
///
/// Pages only talk to this class. Every mutation is persisted through the
/// [DocumentStore] immediately so a counter tablet can be closed mid-shift.
class RetreatState {
  RetreatState._(this._store, this._engine, this.cats, this.rooms);

  final DocumentStore _store;
  BookingEngine _engine;
  final List<CatProfile> cats;
  final List<Room> rooms;

  BookingEngine get engine => _engine;
  List<Booking> get bookings => _engine.bookings;
  List<Booking> get confirmedBookings => _engine.confirmedBookings;
  double get occupancyShare => rooms.isEmpty
      ? 0
      : confirmedBookings.map((Booking b) => b.roomId).toSet().length / rooms.length;

  /// Builds state from a store, loading existing bookings when present.
  factory RetreatState.open(
    DocumentStore store, {
    List<CatProfile>? cats,
    List<Room>? rooms,
    DateTime Function()? clock,
  }) {
    final List<Booking> loaded = decodeBookings(store.read());
    final BookingEngine engine = BookingEngine(
      initialBookings: loaded,
      clock: clock ?? DateTime.now,
    );
    return RetreatState._(
      store,
      engine,
      List<CatProfile>.unmodifiable(cats ?? kSeedCats),
      List<Room>.unmodifiable(rooms ?? seedRooms()),
    );
  }

  Booking create(BookingRequest request) {
    final Booking booking = _engine.createBooking(request);
    _persist();
    return booking;
  }

  Booking cancel(String id) {
    final Booking booking = _engine.cancelBooking(id);
    _persist();
    return booking;
  }

  void _persist() {
    _store.write(_encode());
  }

  /// The document as it is written to the store. Exposed read-only so the
  /// counter's backup/export screen can show exactly what is saved.
  String encodeDocument() => jsonEncode(exportDocument(bookings));

  String _encode() => encodeDocument();
}
