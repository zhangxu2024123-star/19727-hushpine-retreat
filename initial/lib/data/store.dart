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

/// Decodes a stored document into bookings, tolerating only the shapes written
/// by [exportDocument]. Corrupt JSON is surfaced as a [FormatException].
List<Booking> decodeBookings(String? raw) {
  if (raw == null || raw.isEmpty) return <Booking>[];
  final dynamic decoded = jsonDecode(raw);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Store root must be an object');
  }
  final dynamic list = decoded['bookings'];
  if (list is! List<dynamic>) {
    throw const FormatException('Store has no bookings list');
  }
  return list
      .map((dynamic e) => Booking.fromJson(Map<String, dynamic>.from(e as Map<dynamic, dynamic>)))
      .toList();
}

/// Current document shape written to [DocumentStore].
Map<String, dynamic> exportDocument(List<Booking> bookings) => <String, dynamic>{
      'bookings': bookings.map((Booking b) => b.toJson()).toList(),
    };

/// Encodes [bookings] as the persisted JSON document.
String encodeBookingsDocument(List<Booking> bookings) =>
    jsonEncode(exportDocument(bookings));
