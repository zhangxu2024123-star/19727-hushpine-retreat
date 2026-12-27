import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hushpine_retreat/data/store.dart';
import 'package:hushpine_retreat/main.dart';
import 'package:hushpine_retreat/models/booking.dart';
import 'package:hushpine_retreat/models/care_option.dart';
import 'package:hushpine_retreat/models/price_breakdown.dart';
import 'package:hushpine_retreat/models/retreat_state.dart';
import 'package:hushpine_retreat/models/room.dart';
import 'package:hushpine_retreat/services/booking_engine.dart';
import 'package:hushpine_retreat/services/pricing_service.dart';
import 'package:hushpine_retreat/widgets/atoms.dart';

Booker _engine({List<Booking>? seed, DateTime Function()? clock}) => Booker(initialBookings: seed, clock: clock);

class Booker {
  Booker({List<Booking>? initialBookings, DateTime Function()? clock})
      : engine = BookingEngine(initialBookings: initialBookings, clock: clock);
  final BookingEngine engine;
}

BookingRequest _req(String cat, RoomId room, String inDay, String outDay,
        {List<CareOption> care = const <CareOption>[], bool comp = false, String owner = 'Test Owner'}) =>
    BookingRequest(
      catId: cat,
      ownerName: owner,
      roomId: room,
      checkIn: DateTime.parse(inDay),
      checkOut: DateTime.parse(outDay),
      careOptions: care,
      compTrial: comp,
    );

void main() {
  group('v1 regression - pricing', () {
    const PricingService pricing = PricingService();
    test('single cat, short stay: lodging plus per-night care', () {
      final PriceBreakdown p = pricing.quote(
        room: roomById(RoomId.pineNook),
        checkIn: DateTime.utc(2026, 9, 1),
        checkOut: DateTime.utc(2026, 9, 4),
        careOptions: <CareOption>[CareOption.grooming, CareOption.oneOnOnePlay],
      );
      expect(p.nights, 3);
      expect(p.lodgingCents, 26400);
      expect(p.careCents, (2500 + 3000) * 3);
      expect(p.discountCents, 0);
      expect(p.totalCents, 26400 + 16500);
    });

    test('seven nights earns ten percent off lodging only', () {
      final PriceBreakdown p = pricing.quote(
        room: roomById(RoomId.mossLoft),
        checkIn: DateTime.utc(2026, 9, 1),
        checkOut: DateTime.utc(2026, 9, 8),
        careOptions: <CareOption>[CareOption.dentalTreats],
      );
      expect(p.nights, 7);
      expect(p.lodgingCents, 67200);
      expect(p.careCents, 12600);
      expect(p.discountCents, 6720);
      expect(p.totalCents, 67200 - 6720 + 12600);
    });

    test('complimentary trial is entirely free while recording the nights', () {
      final PriceBreakdown p = pricing.quote(
        room: roomById(RoomId.cedarDen),
        checkIn: DateTime.utc(2026, 9, 1),
        checkOut: DateTime.utc(2026, 9, 3),
        careOptions: <CareOption>[CareOption.grooming],
        compTrial: true,
      );
      expect(p.nights, 2);
      expect(p.lodgingCents, 0);
      expect(p.careCents, 0);
      expect(p.discountCents, 0);
      expect(p.totalCents, 0);
    });

    test('zero or negative stay is rejected', () {
      expect(
        () => pricing.quote(
          room: roomById(RoomId.pineNook),
          checkIn: DateTime.utc(2026, 9, 1),
          checkOut: DateTime.utc(2026, 9, 1),
          careOptions: const <CareOption>[],
        ),
        throwsArgumentError,
      );
    });

    test('money formatting uses whole cents and negatives', () {
      expect(money(8800), r'$88.00');
      expect(money(6720), r'$67.20');
      expect(money(0), r'$0.00');
      expect(money(5), r'$0.05');
      expect(money(-6720), r'-$67.20');
    });
  });

  group('v1 regression - booking engine', () {
    test('create assigns sequential ids and stores sorted care', () {
      final Booker b = _engine();
      final Booking first = b.engine.createBooking(_req('cat-olive', RoomId.pineNook, '2026-09-01', '2026-09-04',
          care: <CareOption>[CareOption.oneOnOnePlay, CareOption.grooming, CareOption.grooming]));
      expect(first.id, 'HP-1001');
      expect(first.careOptions, <CareOption>[CareOption.grooming, CareOption.oneOnOnePlay]);
      expect(first.price.totalCents, 26400 + 16500);
      final Booking second = b.engine.createBooking(_req('cat-hazel', RoomId.mossLoft, '2026-09-01', '2026-09-03'));
      expect(second.id, 'HP-1002');
    });

    test('a taken room rejects an overlapping stay', () {
      final Booker b = _engine();
      b.engine.createBooking(_req('cat-olive', RoomId.pineNook, '2026-09-01', '2026-09-04'));
      expect(() => b.engine.createBooking(_req('cat-hazel', RoomId.pineNook, '2026-09-03', '2026-09-06')),
          throwsA(isA<ArgumentError>()));
      final Booking after = b.engine.createBooking(_req('cat-hazel', RoomId.pineNook, '2026-09-04', '2026-09-06'));
      expect(after.id, 'HP-1002');
    });

    test('same cat cannot be in two overlapping stays, even in other rooms', () {
      final Booker b = _engine();
      b.engine.createBooking(_req('cat-olive', RoomId.pineNook, '2026-09-01', '2026-09-04'));
      expect(() => b.engine.createBooking(_req('cat-olive', RoomId.cedarDen, '2026-09-03', '2026-09-05')),
          throwsA(isA<ArgumentError>()));
    });

    test('cancelling frees the room but not the next id', () {
      final Booker b = _engine();
      final Booking first = b.engine.createBooking(_req('cat-olive', RoomId.cedarDen, '2026-09-01', '2026-09-04'));
      final Booking cancelled = b.engine.cancelBooking(first.id);
      expect(cancelled.isCancelled, isTrue);
      expect(cancelled.price.totalCents, first.price.totalCents);
      expect(() => b.engine.cancelBooking(first.id), throwsA(isA<ArgumentError>()));
      final Booking next = b.engine.createBooking(_req('cat-hazel', RoomId.cedarDen, '2026-09-02', '2026-09-03'));
      expect(next.id, 'HP-1002');
    });

    test('blank owner names are rejected', () {
      final Booker b = _engine();
      expect(() => b.engine.createBooking(_req('cat-olive', RoomId.pineNook, '2026-09-01', '2026-09-02', owner: '   ')),
          throwsA(isA<ArgumentError>()));
      expect(b.engine.bookings, isEmpty);
    });
  });

  group('v1 regression - persistence', () {
    test('a created booking is written to the store and reloaded', () {
      final MemoryDocumentStore store = MemoryDocumentStore();
      final RetreatState state = RetreatState.open(store);
      final Booking created = state.create(_req('cat-poppy', RoomId.mossLoft, '2026-09-10', '2026-09-12',
          care: <CareOption>[CareOption.dentalTreats]));
      expect(store.read(), isNotNull);
      final RetreatState reopened = RetreatState.open(store);
      final Booking back = reopened.engine.byId(created.id)!;
      expect(back.catId, 'cat-poppy');
      expect(back.roomId, RoomId.mossLoft);
      expect(back.price.totalCents, 19200 + 3600);
      expect(back.careOptions, <CareOption>[CareOption.dentalTreats]);
    });

    test('corrupt documents are rejected, absent ones start empty', () {
      final MemoryDocumentStore store = MemoryDocumentStore('not json');
      expect(() => RetreatState.open(store), throwsFormatException);
      expect(RetreatState.open(MemoryDocumentStore()).bookings, isEmpty);
    });
  });

  testWidgets('v1 regression - board, create and cancel through the UI', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final MemoryDocumentStore store = MemoryDocumentStore();
    final RetreatState state = RetreatState.open(store);
    await tester.pumpWidget(HushpineApp(state: state));
    await tester.pumpAndSettle();

    expect(find.text('The nightly board'), findsOneWidget);
    expect(find.byKey(const Key('occupancy-value')), findsOneWidget);
    expect(find.text('0 of 3'), findsOneWidget);

    await tester.tap(find.byKey(const Key('home-new-booking')));
    await tester.pumpAndSettle();
    expect(find.text('New booking'), findsOneWidget);
    expect(find.text('1 berth · Ground floor, south window, radiators as pillows.'), findsWidgets);

    await tester.tap(find.byKey(const Key('guest-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Olive · Russian Blue').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('owner-field')), 'Test Owner');
    await tester.tap(find.byKey(const Key('room-tile-pineNook')));
    await tester.pumpAndSettle();
    await tester.drag(find.byKey(const Key('new-booking-scroll')).first, const Offset(0, -420));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('care-tile-grooming')));
    await tester.pumpAndSettle();
    await tester.drag(find.byKey(const Key('new-booking-scroll')).first, const Offset(0, -420));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('confirm-booking')), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-booking')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Booking HP-1001 is in the book'), findsOneWidget);

    await tester.tap(find.byKey(const Key('receipt-done')));
    await tester.pumpAndSettle();
    expect(find.text('1 of 3'), findsOneWidget);
    expect(find.byKey(const Key('stay-card-HP-1001')), findsOneWidget);

    await tester.tap(find.byKey(const Key('stay-card-HP-1001')));
    await tester.pumpAndSettle();
    expect(find.text('Booking HP-1001'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('detail-cancel-booking')));
    await tester.tap(find.byKey(const Key('detail-cancel-booking')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cancel-dialog-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('CANCELLED'), findsOneWidget);
    expect(state.bookings.single.isCancelled, isTrue);
    expect(state.bookings.single.price.totalCents, 26400 + 7500);
  });
}
