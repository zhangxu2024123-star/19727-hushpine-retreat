import 'dart:convert';

import '../models/booking.dart';

/// In-memory document store for the counter app.
///
/// The app is offline-first: the entire state is one JSON document in the
/// shape produced by [exportDocument]. On a real device the document is kept
/// in the device's application-support file; widget tests and the counter
/// web build use the in-memory adapter. Nothing here talks to a network.
abstract class DocumentStore {
  String? read();
  void write(String document);
}

class MemoryDocumentStore implements DocumentStore {
  MemoryDocumentStore([this._value]);

  String? _value;

  @override
  String? read() => _value;

  @override
  void write(String document) {
    _value = document;
  }
}

/// Version written by this release. v1.4 documents had no version marker.
const int kCurrentSchemaVersion = 2;

/// Reads a stored document into bookings.
///
/// Supported inputs:
///  * `null` / empty: a fresh device, no bookings.
///  * a v1.4 document: `{ "bookings": [...] }` with no `schemaVersion`.
///    Every legacy booking was a solo stay, frozen at the price it was sold
///    at; its companion is `null` and its numbers are read verbatim.
///  * a v2 document: `schemaVersion: 2`, with the same bookings plus optional
///    party data (`companionCatId`, `price.guestCount`, `price.companionCents`).
///
/// Anything else (malformed JSON, no bookings list, an unknown or future
/// schemaVersion, an inconsistent v2 booking) raises [FormatException].
/// Decoding is pure: it never writes and never recalculates money.
List<Booking> decodeBookings(String? raw) {
  if (raw == null || raw.isEmpty) return <Booking>[];
  final dynamic decoded = jsonDecode(raw);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Store root must be an object');
  }
  final dynamic marker = decoded['schemaVersion'];
  final int version;
  if (marker == null) {
    version = 1;
  } else if (marker is int && (marker == 1 || marker == 2)) {
    version = marker;
  } else {
    throw FormatException('Unsupported store schemaVersion: $marker');
  }
  final dynamic list = decoded['bookings'];
  if (list is! List<dynamic>) {
    throw const FormatException('Store has no bookings list');
  }
  final List<Booking> result = <Booking>[];
  for (final dynamic entry in list) {
    if (entry is! Map<dynamic, dynamic>) {
      throw const FormatException('Booking entry must be an object');
    }
    final Map<String, dynamic> json = Map<String, dynamic>.from(entry);
    if (version == 1) {
      // v1 documents predate companions. A stray key is ignored so legacy
      // rows can never smuggle a second cat into a solo-era price.
      json['companionCatId'] = null;
    }
    final Booking booking;
    try {
      booking = Booking.fromJson(json);
    } on Object catch (e) {
      throw FormatException('Invalid booking entry: $e');
    }
    if (version == 1) {
      // Legacy rows were always one guest. Keep the stored price untouched.
    } else {
      final int covered = booking.companionCatId == null ? 1 : 2;
      if (booking.price.guestCount != covered) {
        throw const FormatException('v2 booking guestCount does not match its party');
      }
    }
    result.add(booking);
  }
  return result;
}

/// Current document shape written to [DocumentStore].
Map<String, dynamic> exportDocument(List<Booking> bookings) => <String, dynamic>{
      'schemaVersion': kCurrentSchemaVersion,
      'bookings': bookings.map((Booking b) => b.toJson()).toList(),
    };

/// Encodes [bookings] as the persisted JSON document.
String encodeBookingsDocument(List<Booking> bookings) =>
    jsonEncode(exportDocument(bookings));
