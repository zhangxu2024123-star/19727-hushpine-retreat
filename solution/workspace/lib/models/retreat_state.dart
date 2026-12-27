import 'dart:convert';

import '../data/seed_data.dart';
import '../data/store.dart';
import '../models/booking.dart';
import '../models/cat_profile.dart';
import '../models/room.dart';
import '../services/booking_engine.dart';

/// Application-facing state: the roster, the rooms, and the live engine.
///
/// Pages only talk to this class. Every mutation is persisted through the
/// [DocumentStore] immediately so a counter tablet can be closed mid-shift.
///
/// Release 2.0 migrates on open: a device still holding a v1 document is read
/// as legacy solo bookings, then the same records are written back in the
/// current schema. Migration never recalculates a stored price.
class RetreatState {
  RetreatState._(this._store, this._engine, this.cats, this.rooms);

  final DocumentStore _store;
  final BookingEngine _engine;
  final List<CatProfile> cats;
  final List<Room> rooms;

  BookingEngine get engine => _engine;
  List<Booking> get bookings => _engine.bookings;
  List<Booking> get confirmedBookings => _engine.confirmedBookings;
  double get occupancyShare => rooms.isEmpty
      ? 0
      : confirmedBookings.map((Booking b) => b.roomId).toSet().length / rooms.length;

  /// Builds state from a store, loading and migrating existing bookings.
  factory RetreatState.open(
    DocumentStore store, {
    List<CatProfile>? cats,
    List<Room>? rooms,
    DateTime Function()? clock,
  }) {
    final String? raw = store.read();
    final List<CatProfile> roster = List<CatProfile>.unmodifiable(cats ?? kSeedCats);
    final List<Booking> loaded = decodeBookings(raw);
    final RetreatState state = RetreatState._(
      store,
      BookingEngine(initialBookings: loaded, clock: clock, roster: roster),
      roster,
      List<Room>.unmodifiable(rooms ?? seedRooms()),
    );
    if (raw != null && raw.isNotEmpty) {
      // Persist the upgraded document immediately, even if the user only
      // opened the app. Amounts and ids were carried over untouched.
      state._persist();
    }
    return state;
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

  /// The document as it is written to the store, for the backup/export screen.
  String encodeDocument() => jsonEncode(exportDocument(bookings));

  String _encode() => encodeDocument();
}
