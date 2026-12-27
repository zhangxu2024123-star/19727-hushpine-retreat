// Verifier-owned black-box checks for order 19727 (Hushpine Cat Retreat).
// This file is copied into a throw-away copy of the candidate workspace by
// verifier/verify.py. It exercises only the public API that the task brief
// promises: model/service entry points and widget keys. No implementation
// detail (no private members, no line numbers) is referenced.
//
// Each test's description begins with its check id; verify.py reads the
// test runner's own --machine result stream and requires every id to pass.
// ignore_for_file: avoid_print
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hushpine_retreat/data/store.dart';
import 'package:hushpine_retreat/models/booking.dart';
import 'package:hushpine_retreat/models/care_option.dart';
import 'package:hushpine_retreat/models/price_breakdown.dart';
import 'package:hushpine_retreat/models/retreat_state.dart';
import 'package:hushpine_retreat/models/room.dart';
import 'package:hushpine_retreat/services/booking_engine.dart';
import 'package:hushpine_retreat/services/pricing_service.dart';
import 'package:hushpine_retreat/widgets/atoms.dart';

const PricingService _pricing = PricingService();

DateTime _d(int offset) => DateTime.utc(2026, 9, 1).add(Duration(days: offset));
DateTime _day(int year, int month, int day) => DateTime.utc(year, month, day);

BookingRequest _req({
  String cat = 'cat-mochi',
  String? companion,
  RoomId room = RoomId.mossLoft,
  DateTime? from,
  DateTime? to,
  String owner = 'Verifier Owner',
  List<CareOption> care = const <CareOption>[],
  bool comp = false,
}) =>
    BookingRequest(
      catId: cat,
      companionCatId: companion,
      ownerName: owner,
      roomId: room,
      checkIn: from ?? _d(0),
      checkOut: to ?? _d(3),
      careOptions: care,
      compTrial: comp,
    );

void _expectRejected(void Function() action, String why) {
  Object? caught;
  try {
    action();
  } on Object catch (e) {
    caught = e;
  }
  expect(caught, isNotNull, reason: 'must be rejected: $why');
  expect(caught, isA<ArgumentError>(), reason: 'rejection should be an ArgumentError: $why');
}

void _expectRejectedFormat(void Function() action, String why) {
  Object? caught;
  try {
    action();
  } on Object catch (e) {
    caught = e;
  }
  expect(caught, isNotNull, reason: 'must be rejected: $why');
  expect(caught, isA<FormatException>(), reason: 'must fail as FormatException: $why');
}

// ---------------------------------------------------------------------------
// Frozen v1.4 documents, exactly as the baseline wrote them (no version key).
// ---------------------------------------------------------------------------
const String _legacyDoc = '''
{"bookings":[
 {"id":"HP-1000","catId":"cat-sesame","ownerName":"Ruth Alder","roomId":"pineNook","checkIn":"2026-09-05","checkOut":"2026-09-11","careOptions":["oneOnOnePlay"],"price":{"nights":6,"lodgingCents":52800,"careCents":18000,"discountCents":0,"totalCents":70800},"status":"confirmed","compTrial":false,"wroteOff":false},
 {"id":"HP-1001","catId":"cat-mochi","ownerName":"Nora Tulley","roomId":"pineNook","checkIn":"2026-08-10","checkOut":"2026-08-12","careOptions":["dentalTreats"],"price":{"nights":2,"lodgingCents":17600,"careCents":3600,"discountCents":0,"totalCents":21200},"status":"cancelled","compTrial":false,"wroteOff":false},
 {"id":"HP-1002","catId":"cat-willow","ownerName":"Ida Fairweather","roomId":"mossLoft","checkIn":"2026-09-10","checkOut":"2026-09-17","careOptions":["grooming"],"price":{"nights":7,"lodgingCents":67200,"careCents":17500,"discountCents":6720,"totalCents":77980},"status":"confirmed","compTrial":false,"wroteOff":false},
 {"id":"HP-1003","catId":"cat-kiwi","ownerName":"Owen Quarrie","roomId":"cedarDen","checkIn":"2026-09-12","checkOut":"2026-09-13","careOptions":[],"price":{"nights":1,"lodgingCents":10400,"careCents":0,"discountCents":0,"totalCents":10400},"status":"confirmed","compTrial":false,"wroteOff":false},
 {"id":"HP-1004","catId":"cat-dill","ownerName":"Margot Pell","roomId":"cedarDen","checkIn":"2026-09-20","checkOut":"2026-09-22","careOptions":["dentalTreats"],"price":{"nights":2,"lodgingCents":10400,"careCents":3600,"discountCents":0,"totalCents":0},"status":"confirmed","compTrial":true,"wroteOff":false}
]}
''';

Map<String, dynamic> _priceOf(PriceBreakdown p) => <String, dynamic>{
      'nights': p.nights,
      'lodging': p.lodgingCents,
      'companion': p.companionCents,
      'care': p.careCents,
      'discount': p.discountCents,
      'total': p.totalCents,
      'guests': p.guestCount,
    };

Map<String, dynamic> _want({
  required int nights,
  required int lodging,
  required int companion,
  required int care,
  required int discount,
  required int guests,
}) =>
    <String, dynamic>{
      'nights': nights,
      'lodging': lodging,
      'companion': companion,
      'care': care,
      'discount': discount,
      'total': lodging - discount + companion + care,
      'guests': guests,
    };

void main() {
  group('ACCEPTANCE', () {
    final Map<String, Future<void> Function()> cases = <String, Future<void> Function()>{
      'N01_quote_matrix': () async {
        // Each case: 3-night (short) or 5/6/7-night (long) stays across rooms.
        final List<List<dynamic>> cases = <List<dynamic>>[
          // room, nights, companion, comp, care list, expected
          <dynamic>[RoomId.pineNook, 3, false, false, <CareOption>[], _want(nights: 3, lodging: 26400, companion: 0, care: 0, discount: 0, guests: 1)],
          <dynamic>[RoomId.pineNook, 3, false, false, <CareOption>[CareOption.grooming, CareOption.dentalTreats], _want(nights: 3, lodging: 26400, companion: 0, care: (2500 + 1800) * 3, discount: 0, guests: 1)],
          <dynamic>[RoomId.mossLoft, 3, true, false, <CareOption>[], _want(nights: 3, lodging: 28800, companion: 7200, care: 0, discount: 0, guests: 2)],
          <dynamic>[RoomId.mossLoft, 3, true, false, <CareOption>[CareOption.grooming], _want(nights: 3, lodging: 28800, companion: 7200, care: 2500 * 3 * 2, discount: 0, guests: 2)],
          <dynamic>[RoomId.cedarDen, 4, true, false, <CareOption>[CareOption.dentalTreats, CareOption.oneOnOnePlay], _want(nights: 4, lodging: 41600, companion: 9600, care: (1800 + 3000) * 4 * 2, discount: 0, guests: 2)],
          // 5 nights now qualifies for the long-stay saving (new rule).
          <dynamic>[RoomId.mossLoft, 5, false, false, <CareOption>[], _want(nights: 5, lodging: 48000, companion: 0, care: 0, discount: 4800, guests: 1)],
          <dynamic>[RoomId.mossLoft, 5, true, false, <CareOption>[], _want(nights: 5, lodging: 48000, companion: 12000, care: 0, discount: 4800, guests: 2)],
          <dynamic>[RoomId.cedarDen, 5, true, false, <CareOption>[CareOption.oneOnOnePlay], _want(nights: 5, lodging: 52000, companion: 12000, care: 3000 * 5 * 2, discount: 5200, guests: 2)],
          // 6 nights, discount truncates (57,600 / 10 = 5,760 exact; use pine 3-night no; cedar 52,800/10=5,280).
          <dynamic>[RoomId.pineNook, 6, false, false, <CareOption>[CareOption.dentalTreats], _want(nights: 6, lodging: 52800, companion: 0, care: 1800 * 6, discount: 5280, guests: 1)],
          <dynamic>[RoomId.cedarDen, 6, true, false, <CareOption>[], _want(nights: 6, lodging: 62400, companion: 14400, care: 0, discount: 6240, guests: 2)],
          // 7 nights: same 10% rate, discount is on lodging only, companion is not discounted.
          <dynamic>[RoomId.mossLoft, 7, true, false, <CareOption>[], _want(nights: 7, lodging: 67200, companion: 16800, care: 0, discount: 6720, guests: 2)],
          <dynamic>[RoomId.mossLoft, 7, true, false, <CareOption>[CareOption.grooming, CareOption.oneOnOnePlay], _want(nights: 7, lodging: 67200, companion: 16800, care: (2500 + 3000) * 7 * 2, discount: 6720, guests: 2)],
          <dynamic>[RoomId.mossLoft, 7, false, false, <CareOption>[CareOption.grooming], _want(nights: 7, lodging: 67200, companion: 0, care: 2500 * 7, discount: 6720, guests: 1)],
          <dynamic>[RoomId.pineNook, 10, false, false, <CareOption>[CareOption.grooming], _want(nights: 10, lodging: 88000, companion: 0, care: 2500 * 10, discount: 8800, guests: 1)],
          // Complimentary trial stays are free for the whole party, nights kept.
          <dynamic>[RoomId.cedarDen, 7, true, true, <CareOption>[CareOption.grooming, CareOption.oneOnOnePlay], _want(nights: 7, lodging: 0, companion: 0, care: 0, discount: 0, guests: 2)],
          <dynamic>[RoomId.pineNook, 2, false, true, <CareOption>[CareOption.dentalTreats], _want(nights: 2, lodging: 0, companion: 0, care: 0, discount: 0, guests: 1)],
          // Duo long stay with care selected: care is charged to both cats.
          <dynamic>[RoomId.mossLoft, 5, true, false, <CareOption>[CareOption.grooming], _want(nights: 5, lodging: 48000, companion: 12000, care: 2500 * 5 * 2, discount: 4800, guests: 2)],
        ];
        for (final List<dynamic> c in cases) {
          final RoomId room = c[0] as RoomId;
          final int nights = c[1] as int;
          final bool duo = c[2] as bool;
          final bool comp = c[3] as bool;
          final List<CareOption> care = c[4] as List<CareOption>;
          final Map<String, dynamic> expected = Map<String, dynamic>.from(c[5] as Map<String, dynamic>);
          final PriceBreakdown got = _pricing.quote(
            room: roomById(room),
            checkIn: _d(0),
            checkOut: _d(nights),
            careOptions: care,
            compTrial: comp,
            hasCompanion: duo,
          );
          expect(_priceOf(got), expected, reason: 'quote $room x${nights}n duo=$duo comp=$comp care=$care');
        }
        final PriceBreakdown writtenOff = _pricing.quote(
          room: roomById(RoomId.mossLoft),
          checkIn: _d(0),
          checkOut: _d(5),
          careOptions: <CareOption>[CareOption.grooming],
          wroteOff: true,
          hasCompanion: true,
        );
        expect(_priceOf(writtenOff), _want(nights: 5, lodging: 0, companion: 0, care: 0, discount: 0, guests: 2));
        expect(() => _pricing.quote(room: roomById(RoomId.mossLoft), checkIn: _d(2), checkOut: _d(2), careOptions: const <CareOption>[]), throwsArgumentError);
        print('VCHECK|N01_quote_matrix|PASS');
      },
      'N02_companion_pricing_edges': () async {
        // A solo quote keeps the baseline numbers: no companion fee, one guest.
        final PriceBreakdown solo = _pricing.quote(
          room: roomById(RoomId.mossLoft),
          checkIn: _d(0),
          checkOut: _d(3),
          careOptions: <CareOption>[CareOption.grooming],
        );
        expect(solo.companionCents, 0);
        expect(solo.guestCount, 1);
        expect(solo.totalCents, 28800 + 7500);
        // Companion on a 1-night stay: flat 2,400/night, no discount.
        final PriceBreakdown one = _pricing.quote(
          room: roomById(RoomId.mossLoft),
          checkIn: _d(0),
          checkOut: _d(1),
          careOptions: <CareOption>[CareOption.dentalTreats],
          hasCompanion: true,
        );
        expect(one.nights, 1);
        expect(one.companionCents, 2400);
        expect(one.guestCount, 2);
        expect(one.careCents, 3600);
        expect(one.discountCents, 0);
        expect(one.totalCents, 9600 + 2400 + 3600);
        // Discount applies to lodging only: a duo at 7 nights must not get 10% off the companion or care.
        final PriceBreakdown seven = _pricing.quote(
          room: roomById(RoomId.mossLoft),
          checkIn: _d(0),
          checkOut: _d(7),
          careOptions: <CareOption>[CareOption.grooming],
          hasCompanion: true,
        );
        expect(seven.discountCents, 6720, reason: '10% of lodging only');
        expect(seven.discountCents, isNot(6720 + 1680));
        expect(seven.companionCents, 16800);
        expect(seven.careCents, 35000);
        expect(seven.totalCents, 67200 - 6720 + 16800 + 35000);
        // Four nights does not qualify; five does.
        final PriceBreakdown four = _pricing.quote(room: roomById(RoomId.cedarDen), checkIn: _d(0), checkOut: _d(4), careOptions: <CareOption>[], hasCompanion: true);
        expect(four.discountCents, 0);
        final PriceBreakdown five = _pricing.quote(room: roomById(RoomId.cedarDen), checkIn: _d(0), checkOut: _d(5), careOptions: <CareOption>[], hasCompanion: false);
        expect(five.discountCents, 5200);
        expect(five.totalCents, 52000 - 5200);
        print('VCHECK|N02_companion_pricing_edges|PASS');
      },
      'N03_catalog_berths': () async {
        expect(roomById(RoomId.mossLoft).berths, 2);
        expect(roomById(RoomId.cedarDen).berths, 2);
        expect(roomById(RoomId.pineNook).berths, 1);
        // Room rates must not have been used as a back door for the companion fee.
        expect(roomById(RoomId.pineNook).nightlyRateCents, 8800);
        expect(roomById(RoomId.mossLoft).nightlyRateCents, 9600);
        expect(roomById(RoomId.cedarDen).nightlyRateCents, 10400);
        print('VCHECK|N03_catalog_berths|PASS');
      },
      'N04_duo_booking_and_persistence': () async {
        final MemoryDocumentStore store = MemoryDocumentStore();
        final RetreatState state = RetreatState.open(store);
        final Booking b = state.create(_req(
          cat: 'cat-mochi',
          companion: 'cat-taro',
          room: RoomId.mossLoft,
          from: _d(0),
          to: _d(3),
          care: <CareOption>[CareOption.oneOnOnePlay, CareOption.grooming, CareOption.grooming],
        ));
        expect(b.id, 'HP-1001');
        expect(b.companionCatId, 'cat-taro');
        expect(b.guestCatIds, <String>['cat-mochi', 'cat-taro']);
        expect(b.price.lodgingCents, 28800);
        expect(b.price.companionCents, 7200);
        expect(b.price.careCents, 33000, reason: '55.00 x 3 nights x 2 cats');
        expect(b.price.totalCents, 69000);
        expect(b.price.guestCount, 2);
        expect(b.careOptions, <CareOption>[CareOption.grooming, CareOption.oneOnOnePlay]);

        // Reopen from the same store: party and price survive a full round trip.
        final RetreatState reopened = RetreatState.open(store);
        final Booking back = reopened.engine.byId(b.id)!;
        expect(back.companionCatId, 'cat-taro');
        expect(back.catId, 'cat-mochi');
        expect(back.price.companionCents, 7200);
        expect(back.price.careCents, 33000);
        expect(back.price.totalCents, 69000);
        expect(back.price.guestCount, 2);

        // A solo booking in the same two-berth room is still allowed and has no companion.
        final Booking solo = reopened.create(_req(cat: 'cat-dill', room: RoomId.cedarDen, from: _d(1), to: _d(2)));
        expect(solo.companionCatId, isNull);
        expect(solo.price.companionCents, 0);
        expect(solo.price.totalCents, 10400);
        expect(solo.guestCatIds, <String>['cat-dill']);

        // A trial duo is stored with zero money but still two guests.
        final Booking comp = reopened.create(_req(cat: 'cat-juniper', companion: 'cat-pepper', room: RoomId.cedarDen, from: _d(15), to: _d(17), comp: true, care: <CareOption>[CareOption.grooming]));
        expect(comp.companionCatId, 'cat-pepper');
        expect(comp.price.guestCount, 2);
        expect(comp.price.totalCents, 0);
        expect(comp.price.lodgingCents, 0);
        expect(comp.price.companionCents, 0);
        expect(comp.price.careCents, 0);
        final Booking backComp = RetreatState.open(store).engine.byId(comp.id)!;
        expect(backComp.companionCatId, 'cat-pepper');
        expect(backComp.price.guestCount, 2);
        expect(backComp.price.totalCents, 0);
        // The document is marked as the new schema.
        final Map<String, dynamic> doc = jsonDecode(store.read()!) as Map<String, dynamic>;
        expect(doc['schemaVersion'], 2);
        print('VCHECK|N04_duo_booking_and_persistence|PASS');
      },
      'N05_bond_rules_reject': () async {
        final BookingEngine e = BookingEngine();
        // Pine Nook is one-berth: naming a companion must fail loudly, even a real partner.
        _expectRejected(() => e.createBooking(_req(cat: 'cat-mochi', companion: 'cat-taro', room: RoomId.pineNook)), 'companion on a 1-berth room');
        // Unrelated cats cannot share.
        _expectRejected(() => e.createBooking(_req(cat: 'cat-mochi', companion: 'cat-olive', room: RoomId.mossLoft)), 'unbonded pair');
        _expectRejected(() => e.createBooking(_req(cat: 'cat-olive', companion: 'cat-mochi', room: RoomId.cedarDen)), 'unbonded pair reversed');
        // A cat cannot be its own companion.
        _expectRejected(() => e.createBooking(_req(cat: 'cat-mochi', companion: 'cat-mochi', room: RoomId.mossLoft)), 'self companion');
        // Unknown roster ids.
        _expectRejected(() => e.createBooking(_req(cat: 'cat-mochi', companion: 'cat-ghost', room: RoomId.mossLoft)), 'unknown companion');
        _expectRejected(() => e.createBooking(_req(cat: 'cat-ghost', companion: 'cat-taro', room: RoomId.mossLoft)), 'unknown primary with companion');
        // Same name, wrong cat: a different cat is not bonded just because the name matches.
        _expectRejected(() => e.createBooking(_req(cat: 'cat-mochi', companion: 'cat-kiwi', room: RoomId.mossLoft)), 'different cat');
        // More than one companion cannot be smuggled as a list-like string.
        _expectRejected(() => e.createBooking(_req(cat: 'cat-mochi', companion: 'cat-taro,cat-luna', room: RoomId.mossLoft)), 'two companions in one string');
        expect(e.bookings, isEmpty, reason: 'no rejected request may be stored');
        // Valid pairs work both ways round and in both two-berth rooms.
        final Booking a = e.createBooking(_req(cat: 'cat-mochi', companion: 'cat-taro', room: RoomId.mossLoft, from: _d(0), to: _d(2)));
        final Booking b = e.createBooking(_req(cat: 'cat-taro', companion: 'cat-mochi', room: RoomId.cedarDen, from: _d(10), to: _d(12)));
        expect(a.companionCatId, 'cat-taro');
        expect(b.companionCatId, 'cat-mochi');
        expect(a.price.totalCents, 19200 + 4800);
        expect(b.price.totalCents, 20800 + 4800);
        // Another valid bond: Maple + Fern; and a single cat with a non-empty bond may travel solo.
        final Booking c = e.createBooking(_req(cat: 'cat-maple', companion: 'cat-fern', room: RoomId.cedarDen, from: _d(0), to: _d(2)));
        expect(c.companionCatId, 'cat-fern');
        expect(c.price.careCents, 0);
        final Booking d = e.createBooking(_req(cat: 'cat-maple', room: RoomId.pineNook, from: _d(3), to: _d(5)));
        expect(d.companionCatId, isNull);
        expect(d.price.totalCents, 17600);
        print('VCHECK|N05_bond_rules_reject|PASS');
      },
      'N06_companion_occupancy_conflicts': () async {
        // A companion occupies the suite just like the primary does.
        final BookingEngine e = BookingEngine();
        e.createBooking(_req(cat: 'cat-taro', companion: 'cat-mochi', room: RoomId.mossLoft, from: _d(0), to: _d(3)));
        expect(e.bookings.length, 1);
        // (a) Taro (companion in the first stay) as primary of another overlapping stay: blocked.
        _expectRejected(() => e.createBooking(_req(cat: 'cat-taro', room: RoomId.cedarDen, from: _d(2), to: _d(4))), 'companion Taro already occupied as companion');
        // (b) The same party cannot be booked again for overlapping nights in another room.
        _expectRejected(() => e.createBooking(_req(cat: 'cat-mochi', companion: 'cat-taro', room: RoomId.cedarDen, from: _d(2), to: _d(4))), 'already occupied party');
        // (c) A cat already holding a solo stay cannot be pulled in as somebody's companion.
        final BookingEngine e2 = BookingEngine();
        e2.createBooking(_req(cat: 'cat-taro', room: RoomId.pineNook, from: _d(0), to: _d(3)));
        _expectRejected(() => e2.createBooking(_req(cat: 'cat-mochi', companion: 'cat-taro', room: RoomId.cedarDen, from: _d(2), to: _d(4))), 'companion Taro is in a solo stay');
        // (d) A primary already in a duo cannot be booked solo elsewhere while it overlaps.
        final BookingEngine e3 = BookingEngine();
        e3.createBooking(_req(cat: 'cat-mochi', companion: 'cat-taro', room: RoomId.mossLoft, from: _d(0), to: _d(3)));
        _expectRejected(() => e3.createBooking(_req(cat: 'cat-mochi', room: RoomId.cedarDen, from: _d(1), to: _d(2))), 'primary Mochi already occupied');
        // (e) Rejected attempts stored nothing.
        expect(e.bookings.length, 1);
        expect(e2.bookings.length, 1);
        expect(e3.bookings.length, 1);
        // (f) Touching checkout/check-in nights do not conflict: both cats are free from day 3.
        final Booking t = e.createBooking(_req(cat: 'cat-taro', room: RoomId.cedarDen, from: _d(3), to: _d(5)));
        final Booking m = e.createBooking(_req(cat: 'cat-mochi', companion: 'cat-taro', room: RoomId.mossLoft, from: _d(6), to: _d(8)));
        expect(t.companionCatId, isNull);
        expect(m.companionCatId, 'cat-taro');
        // (g) An unrelated bonded pair is unaffected by the occupied cats.
        final Booking other = e.createBooking(_req(cat: 'cat-maple', companion: 'cat-fern', room: RoomId.cedarDen, from: _d(0), to: _d(2)));
        expect(other.companionCatId, 'cat-fern');
        expect(e.bookings.length, 4);
        print('VCHECK|N06_companion_occupancy_conflicts|PASS');
      },
      'N07_duo_cancel_releases_both': () async {
        final MemoryDocumentStore store = MemoryDocumentStore();
        final RetreatState state = RetreatState.open(store);
        final Booking duo = state.create(_req(cat: 'cat-mochi', companion: 'cat-taro', room: RoomId.mossLoft, from: _d(0), to: _d(3)));
        // While confirmed, neither cat can be booked elsewhere on those nights.
        expect(() => state.create(_req(cat: 'cat-taro', room: RoomId.cedarDen, from: _d(1), to: _d(2))), throwsArgumentError);
        final Booking cancelled = state.cancel(duo.id);
        expect(cancelled.isCancelled, isTrue);
        expect(cancelled.companionCatId, 'cat-taro');
        expect(cancelled.price.totalCents, duo.price.totalCents, reason: 'cancelling never reprices');
        expect(cancelled.price.companionCents, 7200);
        expect(() => state.cancel(duo.id), throwsArgumentError, reason: 'double cancel rejected');
        // The companion is now free: Taro can be the primary of a new overlapping stay in another room.
        final Booking taroNew = state.create(_req(cat: 'cat-taro', room: RoomId.cedarDen, from: _d(1), to: _d(2)));
        expect(taroNew.companionCatId, isNull);
        expect(taroNew.id, 'HP-1002');
        // And Mochi can arrive as Taro's companion if dates do not overlap with Taro's new solo stay.
        final Booking together = state.create(_req(cat: 'cat-mochi', companion: 'cat-taro', room: RoomId.mossLoft, from: _d(4), to: _d(6)));
        expect(together.companionCatId, 'cat-taro');
        // The room is free too: a different party can take the cancelled nights.
        final Booking roomReuse = state.create(_req(cat: 'cat-maple', companion: 'cat-fern', room: RoomId.mossLoft, from: _d(0), to: _d(3)));
        expect(roomReuse.roomId, RoomId.mossLoft);
        final RetreatState reopened = RetreatState.open(store);
        expect(reopened.engine.byId(duo.id)!.isCancelled, isTrue);
        expect(reopened.engine.byId(duo.id)!.price.totalCents, 28800 + 7200);
        expect(reopened.engine.byId(together.id)!.companionCatId, 'cat-taro');
        print('VCHECK|N07_duo_cancel_releases_both|PASS');
      },
      'N08_migration_and_frozen_legacy': () async {
        final MemoryDocumentStore store = MemoryDocumentStore(_legacyDoc);
        final RetreatState state = RetreatState.open(store, clock: () => DateTime.utc(2026, 8, 20));
        // All five legacy records survive with exact ids, flags and amounts.
        expect(state.bookings.length, 5);
        final Booking b0 = state.engine.byId('HP-1000')!;
        expect(b0.isConfirmed, isTrue);
        expect(b0.catId, 'cat-sesame');
        expect(b0.roomId, RoomId.pineNook);
        expect(b0.price.nights, 6);
        expect(b0.price.lodgingCents, 52800);
        expect(b0.price.careCents, 18000, reason: 'old per-night play sessions, single cat');
        expect(b0.price.discountCents, 0, reason: '6 nights was below the old 7-night threshold; must not be re-quoted at 5,280');
        expect(b0.price.totalCents, 70800, reason: 'sold under v1.4 rules; today it would be 655.20');
        expect(b0.companionCatId, isNull);
        expect(b0.price.companionCents, 0);
        expect(b0.price.guestCount, 1);
        final Booking b1 = state.engine.byId('HP-1001')!;
        final Booking b2 = state.engine.byId('HP-1002')!;
        final Booking b3 = state.engine.byId('HP-1003')!;
        final Booking b4 = state.engine.byId('HP-1004')!;
        expect(b1.isCancelled, isTrue);
        expect(b1.price.totalCents, 21200);
        expect(b1.companionCatId, isNull);
        expect(b1.price.guestCount, 1);
        expect(b1.price.companionCents, 0);
        expect(b2.price.totalCents, 77980, reason: 'old 7% / flat-care totals must not be recalculated');
        expect(b2.price.lodgingCents, 67200);
        expect(b2.price.careCents, 17500);
        expect(b2.price.discountCents, 6720);
        expect(b2.companionCatId, isNull);
        expect(b2.price.companionCents, 0);
        expect(b2.price.guestCount, 1);
        expect(b2.careOptions, <CareOption>[CareOption.grooming]);
        expect(b3.price.totalCents, 10400);
        expect(b4.compTrial, isTrue);
        expect(b4.price.totalCents, 0);
        expect(b4.price.nights, 2);
        expect(b4.compTrial, isTrue);
        expect(b4.careOptions, <CareOption>[CareOption.dentalTreats]);
        // Migration persisted: the store now holds a schema v2 document...
        final Map<String, dynamic> migrated = jsonDecode(store.read()!) as Map<String, dynamic>;
        expect(migrated['schemaVersion'], 2);
        final List<dynamic> rows = migrated['bookings'] as List<dynamic>;
        expect(rows.length, 5);
        final Map<String, dynamic> sesame = Map<String, dynamic>.from(rows[0] as Map<dynamic, dynamic>);
        expect(sesame['id'], 'HP-1000');
        expect(sesame['checkIn'], '2026-09-05');
        expect(sesame['checkOut'], '2026-09-11');
        final Map<String, dynamic> sp = Map<String, dynamic>.from(sesame['price'] as Map<dynamic, dynamic>);
        expect(sp['nights'], 6);
        expect(sp['lodgingCents'], 52800);
        expect(sp['careCents'], 18000);
        expect(sp['discountCents'], 0);
        expect(sp['totalCents'], 70800);
        expect(sp['companionCents'], 0);
        expect(sp['guestCount'], 1);
        expect(sesame['companionCatId'], isNull);
        final Map<String, dynamic> willow = Map<String, dynamic>.from(rows[2] as Map<dynamic, dynamic>);
        expect(willow['id'], 'HP-1002');
        expect(willow['catId'], 'cat-willow');
        expect(willow['checkIn'], '2026-09-10');
        expect(willow['checkOut'], '2026-09-17');
        expect(willow['status'], 'confirmed');
        expect(willow['careOptions'], <dynamic>['grooming']);
        final Map<String, dynamic> wp = Map<String, dynamic>.from(willow['price'] as Map<dynamic, dynamic>);
        expect(wp['nights'], 7);
        expect(wp['lodgingCents'], 67200);
        expect(wp['careCents'], 17500);
        expect(wp['discountCents'], 6720);
        expect(wp['totalCents'], 77980);
        // ...and reopening the migrated document is stable and still frozen.
        final String afterFirst = store.read()!;
        final RetreatState second = RetreatState.open(store, clock: () => DateTime.utc(2026, 8, 20));
        expect(second.engine.byId('HP-1002')!.price.totalCents, 77980);
        expect(second.engine.byId('HP-1000')!.price.totalCents, 70800);
        expect(second.engine.byId('HP-1000')!.price.discountCents, 0);
        expect(jsonDecode(store.read()!), jsonDecode(afterFirst), reason: 'migration must be idempotent');
        // A new booking created after migration gets the next id and NEW pricing rules.
        final Booking fresh = second.create(_req(cat: 'cat-juniper', companion: 'cat-pepper', room: RoomId.cedarDen, from: _d(0), to: _d(7), care: <CareOption>[CareOption.grooming]));
        expect(fresh.id, 'HP-1005');
        expect(fresh.price.totalCents, 72800 - 7280 + 16800 + 35000);
        // Legacy bookings still hold their rooms and cats.
        expect(() => second.create(_req(cat: 'cat-olive', room: RoomId.mossLoft, from: _day(2026, 9, 10), to: _day(2026, 9, 17))), throwsArgumentError);
        expect(() => second.create(_req(cat: 'cat-willow', room: RoomId.pineNook, from: _day(2026, 9, 15), to: _day(2026, 9, 16))), throwsArgumentError);
        print('VCHECK|N08_migration_and_frozen_legacy|PASS');
      },
      'N09_legacy_stays_after_reopen_and_cancel': () async {
        final MemoryDocumentStore store = MemoryDocumentStore(_legacyDoc);
        final RetreatState state = RetreatState.open(store, clock: () => DateTime.utc(2026, 8, 20));
        // Cancelling a legacy seven-night stay keeps its sold total, not today's 5-night rules or duo prices.
        final Booking cancelled = state.cancel('HP-1002');
        expect(cancelled.isCancelled, isTrue);
        expect(cancelled.price.totalCents, 77980);
        expect(cancelled.price.discountCents, 6720);
        expect(cancelled.price.careCents, 17500);
        expect(cancelled.price.companionCents, 0);
        expect(cancelled.price.guestCount, 1);
        // Cancelling a legacy comp keeps zero.
        final Booking comp = state.cancel('HP-1004');
        expect(comp.isCancelled, isTrue);
        expect(comp.price.totalCents, 0);
        // The cancelled legacy Moss Loft week can now be sold to a new duo at new prices.
        final Booking replacement = state.create(_req(cat: 'cat-mochi', companion: 'cat-taro', room: RoomId.mossLoft, from: _day(2026, 9, 10), to: _day(2026, 9, 17)));
        expect(replacement.id, 'HP-1005');
        expect(replacement.price.totalCents, 67200 - 6720 + 16800);
        // A legacy booking that was already cancelled cannot be cancelled twice.
        expect(() => state.cancel('HP-1001'), throwsArgumentError);
        final replaced = state.engine.byId('HP-1005')!;
        expect(replaced.companionCatId, 'cat-taro');
        // The stored document after these amends remains readable and consistent.
        final String raw = store.read()!;
        final RetreatState reopened = RetreatState.open(store, clock: () => DateTime.utc(2026, 8, 20));
        expect(reopened.bookings.length, 6);
        expect(reopened.engine.byId('HP-1000')!.price.totalCents, 70800);
        expect(reopened.engine.byId('HP-1002')!.isCancelled, isTrue);
        expect(reopened.engine.byId('HP-1002')!.price.totalCents, 77980);
        expect(reopened.engine.byId('HP-1005')!.companionCatId, 'cat-taro');
        expect((jsonDecode(raw) as Map<String, dynamic>)['schemaVersion'], 2);
        print('VCHECK|N09_legacy_stays_after_reopen_and_cancel|PASS');
      },
      'N10_schema_guards': () async {
        // Unknown or future schema markers must not be silently reinterpreted.
        final List<String> bad = <String>[
          '{"schemaVersion":3,"bookings":[]}',
          '{"schemaVersion":"2","bookings":[]}',
          '{"schemaVersion":99,"bookings":[{"id":"HP-1","catId":"cat-mochi","ownerName":"X","roomId":"mossLoft","checkIn":"2026-09-01","checkOut":"2026-09-02","careOptions":[],"price":{"nights":1,"lodgingCents":9600,"careCents":0,"discountCents":0,"totalCents":9600},"status":"confirmed","compTrial":false,"wroteOff":false}]}',
          '{"bookings":"nope"}',
          '{ not json',
        ];
        for (final String raw in bad) {
          _expectRejectedFormat(() => decodeBookings(raw), 'bad document ${raw.substring(0, raw.length > 40 ? 40 : raw.length)}');
        }
        // Missing or empty strings are a fresh device, as in v1.4.
        expect(decodeBookings(null), isEmpty);
        expect(decodeBookings(''), isEmpty);
        // The v2 writer output reloads to the same party and money.
        final MemoryDocumentStore store = MemoryDocumentStore();
        final RetreatState state = RetreatState.open(store);
        final Booking created = state.create(_req(cat: 'cat-mochi', companion: 'cat-taro', room: RoomId.cedarDen));
        final String v2 = store.read()!;
        expect((jsonDecode(v2) as Map<String, dynamic>)['schemaVersion'], 2);
        final RetreatState again = RetreatState.open(MemoryDocumentStore(v2));
        final Booking back = again.engine.byId(created.id)!;
        expect(back.companionCatId, 'cat-taro');
        expect(back.price.companionCents, 7200);
        expect(back.price.totalCents, created.price.totalCents);
        print('VCHECK|N10_schema_guards|PASS');
      },
    };
    cases.forEach((String name, Future<void> Function() body) {
      test(name, body);
    });
  });

  group('REGRESSION', () {
    final Map<String, Future<void> Function()> cases = <String, Future<void> Function()>{
      'R01_pricing_solo_and_care': () async {
        final PriceBreakdown p = _pricing.quote(room: roomById(RoomId.pineNook), checkIn: _d(0), checkOut: _d(3), careOptions: <CareOption>[CareOption.grooming, CareOption.oneOnOnePlay]);
        expect(p.nights, 3);
        expect(p.lodgingCents, 26400);
        expect(p.careCents, 16500);
        expect(p.discountCents, 0);
        expect(p.totalCents, 42900);
        final PriceBreakdown comp = _pricing.quote(room: roomById(RoomId.cedarDen), checkIn: _d(0), checkOut: _d(2), careOptions: <CareOption>[CareOption.grooming], compTrial: true);
        expect(comp.totalCents, 0);
        expect(comp.lodgingCents, 0);
        expect(comp.careCents, 0);
        expect(comp.discountCents, 0);
        expect(() => _pricing.quote(room: roomById(RoomId.pineNook), checkIn: _d(1), checkOut: _d(1), careOptions: const <CareOption>[]), throwsArgumentError);
        print('VCHECK|R01_pricing_solo_and_care|PASS');
      },
      'R02_solo_booking_rules': () async {
        final BookingEngine e = BookingEngine();
        final Booking first = e.createBooking(_req(cat: 'cat-olive', room: RoomId.pineNook, from: _d(0), to: _d(3)));
        expect(first.id, 'HP-1001');
        expect(first.companionCatId, isNull);
        _expectRejected(() => e.createBooking(_req(cat: 'cat-hazel', room: RoomId.pineNook, from: _d(2), to: _d(5))), 'room overlap');
        _expectRejected(() => e.createBooking(_req(cat: 'cat-olive', room: RoomId.cedarDen, from: _d(2), to: _d(5))), 'cat overlap');
        _expectRejected(() => e.createBooking(_req(cat: 'cat-hazel', room: RoomId.pineNook, from: _d(0), to: _d(3), owner: '   ')), 'blank owner');
        _expectRejected(() => e.createBooking(_req(cat: 'cat-hazel', room: RoomId.pineNook, from: _d(3), to: _d(3))), 'zero nights');
        final Booking next = e.createBooking(_req(cat: 'cat-hazel', room: RoomId.pineNook, from: _d(3), to: _d(5)));
        expect(next.id, 'HP-1002');
        expect(next.price.totalCents, 17600);
        print('VCHECK|R02_solo_booking_rules|PASS');
      },
      'R03_cancel_and_ids': () async {
        final BookingEngine e = BookingEngine();
        final Booking first = e.createBooking(_req(cat: 'cat-olive', room: RoomId.cedarDen, from: _d(0), to: _d(2)));
        final Booking cancelled = e.cancelBooking(first.id);
        expect(cancelled.isCancelled, isTrue);
        expect(cancelled.price.totalCents, first.price.totalCents);
        _expectRejected(() => e.cancelBooking(first.id), 'double cancel');
        _expectRejected(() => e.cancelBooking('HP-9999'), 'unknown id');
        final Booking second = e.createBooking(_req(cat: 'cat-hazel', room: RoomId.cedarDen, from: _d(0), to: _d(2)));
        expect(second.id, 'HP-1002');
        expect(e.confirmedBookings.length, 1);
        expect(e.bookings.length, 2);
        print('VCHECK|R03_cancel_and_ids|PASS');
      },
      'R04_legacy_persistence_round_trip': () async {
        final MemoryDocumentStore store = MemoryDocumentStore();
        final RetreatState state = RetreatState.open(store);
        final Booking created = state.create(_req(cat: 'cat-poppy', room: RoomId.mossLoft, from: _d(9), to: _d(11), care: <CareOption>[CareOption.dentalTreats]));
        final RetreatState reopened = RetreatState.open(store);
        final Booking back = reopened.engine.byId(created.id)!;
        expect(back.catId, 'cat-poppy');
        expect(back.roomId, RoomId.mossLoft);
        expect(back.price.totalCents, 19200 + 3600);
        expect(back.careOptions, <CareOption>[CareOption.dentalTreats]);
        expect(back.companionCatId, isNull);
        expect(reopened.engine.byId(created.id)!.ownerName, 'Verifier Owner');
        print('VCHECK|R04_legacy_persistence_round_trip|PASS');
      },
      'R05_money_format': () async {
        expect(money(8800), r'$88.00');
        expect(money(0), r'$0.00');
        expect(money(5), r'$0.05');
        expect(money(-6720), r'-$67.20');
        expect(money(42408), r'$424.08');
        print('VCHECK|R05_money_format|PASS');
      },
      'R08_legacy_document_still_loads_when_unchanged': () async {
        // The baseline's own suite must keep passing against the new code.
        final MemoryDocumentStore store = MemoryDocumentStore(_legacyDoc);
        final RetreatState loaded = RetreatState.open(store, clock: () => DateTime.utc(2026, 8, 20, 10, 30));
        expect(loaded.bookings.map((Booking b) => b.id).toList(), <String>['HP-1000', 'HP-1001', 'HP-1002', 'HP-1003', 'HP-1004']);
        // Active legacy bookings still contribute to occupancy and availability.
        expect(loaded.confirmedBookings.length, 4);
        expect(loaded.confirmedBookings.map((Booking b) => b.roomId).toSet().length, 3, reason: 'HP-1000 holds Pine Nook; all three rooms are in use');
        expect(loaded.engine.isRoomAvailable(RoomId.pineNook, _day(2026, 9, 5), _day(2026, 9, 8)), isFalse);
        expect(loaded.engine.isRoomAvailable(RoomId.pineNook, _day(2026, 9, 11), _day(2026, 9, 13)), isTrue);
        expect(loaded.engine.isCatDoubleBooked('cat-sesame', _day(2026, 9, 10), _day(2026, 9, 12)), isTrue);
        expect(loaded.engine.isRoomAvailable(RoomId.mossLoft, _day(2026, 9, 10), _day(2026, 9, 12)), isFalse);
        expect(loaded.engine.isCatDoubleBooked('cat-kiwi', _day(2026, 9, 12), _day(2026, 9, 13)), isTrue);
        // Clock is 20 Aug 2026: a 22 Aug check-in is exactly two days ahead (still free); 21 Aug is not.
        final DateTime now = DateTime.utc(2026, 8, 20, 10, 30);
        expect(loaded.engine.isWithinFreeCancellationWindow(_day(2026, 8, 22)), isTrue);
        expect(loaded.engine.isWithinFreeCancellationWindow(_day(2026, 8, 21)), isFalse);
        expect(now.year, 2026);
        print('VCHECK|R08_legacy_document_still_loads_when_unchanged|PASS');
      },
    };
    cases.forEach((String name, Future<void> Function() body) {
      test(name, body);
    });
  });
}
