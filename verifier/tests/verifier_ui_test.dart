// Verifier-owned widget tests (black box, public keys only).
// Test names start with their check id so verify.py can map results.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hushpine_retreat/data/store.dart';
import 'package:hushpine_retreat/main.dart';
import 'package:hushpine_retreat/models/booking.dart';
import 'package:hushpine_retreat/models/care_option.dart';
import 'package:hushpine_retreat/models/retreat_state.dart';
import 'package:hushpine_retreat/models/room.dart';
import 'package:hushpine_retreat/services/booking_engine.dart';

const String _legacyDoc = '''
{"bookings":[
 {"id":"HP-1000","catId":"cat-sesame","ownerName":"Ruth Alder","roomId":"pineNook","checkIn":"2026-09-05","checkOut":"2026-09-11","careOptions":["oneOnOnePlay"],"price":{"nights":6,"lodgingCents":52800,"careCents":18000,"discountCents":0,"totalCents":70800},"status":"confirmed","compTrial":false,"wroteOff":false},
 {"id":"HP-1001","catId":"cat-mochi","ownerName":"Nora Tulley","roomId":"pineNook","checkIn":"2026-08-10","checkOut":"2026-08-12","careOptions":["dentalTreats"],"price":{"nights":2,"lodgingCents":17600,"careCents":3600,"discountCents":0,"totalCents":21200},"status":"cancelled","compTrial":false,"wroteOff":false},
 {"id":"HP-1002","catId":"cat-willow","ownerName":"Ida Fairweather","roomId":"mossLoft","checkIn":"2026-09-10","checkOut":"2026-09-17","careOptions":["grooming"],"price":{"nights":7,"lodgingCents":67200,"careCents":17500,"discountCents":6720,"totalCents":77980},"status":"confirmed","compTrial":false,"wroteOff":false},
 {"id":"HP-1003","catId":"cat-kiwi","ownerName":"Owen Quarrie","roomId":"cedarDen","checkIn":"2026-09-12","checkOut":"2026-09-13","careOptions":[],"price":{"nights":1,"lodgingCents":10400,"careCents":0,"discountCents":0,"totalCents":10400},"status":"confirmed","compTrial":false,"wroteOff":false},
 {"id":"HP-1004","catId":"cat-dill","ownerName":"Margot Pell","roomId":"cedarDen","checkIn":"2026-09-20","checkOut":"2026-09-22","careOptions":["dentalTreats"],"price":{"nights":2,"lodgingCents":10400,"careCents":3600,"discountCents":0,"totalCents":0},"status":"confirmed","compTrial":true,"wroteOff":false}
]}
''';

Future<void> _phone(WidgetTester tester) async {
  tester.view.devicePixelRatio = 2.0;
  tester.view.physicalSize = const Size(412 * 2.0, 940 * 2.0);
  addTearDown(tester.view.reset);
}

Future<RetreatState> _open(WidgetTester tester, MemoryDocumentStore store) async {
  return (await tester.runAsync(() async => RetreatState.open(store, clock: () => DateTime.utc(2026, 8, 20))))!;
}

Future<void> _pumpForm(WidgetTester tester, RetreatState state) async {
  await tester.pumpWidget(HushpineApp(state: state));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('home-new-booking')));
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('confirm-booking')), findsOneWidget);
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _chooseRoom(WidgetTester tester, RoomId room) async {
  final Finder tile = find.byKey(Key('room-tile-${room.name}'));
  await tester.ensureVisible(tile);
  await tester.pumpAndSettle();
  await tester.tap(tile);
  await tester.pumpAndSettle();
}

Future<void> _choosePrimary(WidgetTester tester, String shownName) async {
  final Finder picker = find.byKey(const Key('guest-picker'));
  await tester.ensureVisible(picker);
  await tester.pumpAndSettle();
  await tester.tap(picker);
  await tester.pumpAndSettle();
  await tester.tap(find.textContaining(shownName).last);
  await tester.pumpAndSettle();
}

Future<void> _pickCompanion(WidgetTester tester, String catId) async {
  await _tapVisible(tester, find.byKey(Key('companion-option-$catId')));
}

Future<void> _chooseCare(WidgetTester tester, CareOption option) async {
  await _tapVisible(tester, find.byKey(Key('care-tile-${option.name}')));
}

Future<void> _enterOwner(WidgetTester tester, String name) async {
  final Finder field = find.byKey(const Key('owner-field'));
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.enterText(field, name);
  // Dismiss any test keyboard so the footer button stays reachable.
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

Future<void> _confirm(WidgetTester tester) async {
  final Finder button = find.byKey(const Key('confirm-booking'));
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

String _quote(WidgetTester tester) => (tester.widget<Text>(find.byKey(const Key('quote-total'))).data ?? '').trim();

void main() {
  testWidgets('A11_ui_duo_quote_preview', (WidgetTester tester) async {
    await _phone(tester);
    final RetreatState state = await _open(tester, MemoryDocumentStore());
    await _pumpForm(tester, state);
    expect(find.text(r'$264.00'), findsNothing, reason: 'no implicit suite may be quoted before the counter picks one');
    expect(find.text(r'$0.00'), findsNothing, reason: 'an unchosen suite must never look like a priced stay');
    // Default dates 2026-09-01 -> 2026-09-04: 3 nights, short stay.
    await _chooseRoom(tester, RoomId.mossLoft);
    await _choosePrimary(tester, 'Mochi · Ragdoll');
    await _pickCompanion(tester, 'cat-taro');
    expect(_quote(tester), r'$360.00', reason: '3n Moss Loft: 28,800 + companion 7,200');
    await _chooseCare(tester, CareOption.grooming);
    expect(_quote(tester), r'$510.00', reason: 'care 2,500 must be charged to both cats: 28,800 + 7,200 + 15,000');
    await _pickCompanion(tester, 'cat-taro'); // toggle back to solo
    expect(_quote(tester), r'$363.00', reason: 'solo with grooming: 28,800 + 2,500 x 3 nights = 36,300');
    await _tapVisible(tester, find.byKey(const Key('room-tile-cedarDen')));
    await _pickCompanion(tester, 'cat-taro');
    expect(_quote(tester), r'$534.00', reason: 'Cedar Den duo with grooming: 31,200 + companion 7,200 + care 2,500 x 3 nights x 2 cats = 53,400');
  });

  testWidgets('A12_ui_submit_bonded_duo_receipt', (WidgetTester tester) async {
    await _phone(tester);
    final MemoryDocumentStore store = MemoryDocumentStore();
    final RetreatState state = await _open(tester, store);
    await _pumpForm(tester, state);
    await _chooseRoom(tester, RoomId.mossLoft);
    await _choosePrimary(tester, 'Mochi · Ragdoll');
    await _pickCompanion(tester, 'cat-taro');
    await _chooseCare(tester, CareOption.grooming);
    await _enterOwner(tester, 'Verifier Owner');
    await _confirm(tester);
    expect(find.textContaining('Booking HP-1001 is in the book'), findsOneWidget, reason: 'a valid duo must submit from the UI');
    expect(find.textContaining('Mochi & Taro'), findsOneWidget);
    expect(state.bookings.length, 1);
    final Booking b = state.bookings.single;
    expect(b.companionCatId, 'cat-taro');
    expect(b.catId, 'cat-mochi');
    expect(b.ownerName, 'Verifier Owner');
    expect(b.price.lodgingCents, 28800);
    expect(b.price.companionCents, 7200);
    expect(b.price.careCents, 15000);
    expect(b.price.discountCents, 0);
    expect(b.price.totalCents, 51000);
    // Persisted and reloadable with the party intact.
    final RetreatState reloaded = await _open(tester, store);
    final Booking back = reloaded.bookings.single;
    expect(back.companionCatId, 'cat-taro');
    expect(back.price.totalCents, 51000);
    expect(back.price.guestCount, 2);
    final Map<String, dynamic> doc = jsonDecode(store.read()!) as Map<String, dynamic>;
    expect(doc['schemaVersion'], 2);
    await tester.tap(find.byKey(const Key('receipt-done')));
    await tester.pumpAndSettle();
    expect(find.text('Mochi & Taro · Moss Loft'), findsOneWidget);
    expect(find.textContaining('2 cats'), findsWidgets);
  });

  testWidgets('A13_ui_duo_board_and_detail', (WidgetTester tester) async {
    await _phone(tester);
    final MemoryDocumentStore store = MemoryDocumentStore();
    final RetreatState state = await _open(tester, store);
    await tester.runAsync(() async {
      state.create(BookingRequest(
        catId: 'cat-maple',
        companionCatId: 'cat-fern',
        ownerName: 'Verifier Owner',
        roomId: RoomId.cedarDen,
        checkIn: DateTime.utc(2026, 9, 1),
        checkOut: DateTime.utc(2026, 9, 3),
        careOptions: const <CareOption>[CareOption.dentalTreats],
      ));
    });
    await tester.pumpWidget(HushpineApp(state: state));
    await tester.pumpAndSettle();
    expect(find.text('Maple & Fern · Cedar Den'), findsOneWidget, reason: 'the board must name both cats in the party');
    expect(find.text('1 of 3'), findsOneWidget, reason: 'a duo holds one room, not two');
    expect(find.text(r'$328.00'), findsOneWidget, reason: '2n Cedar Den: 20,800 + companion 4,800 + care 1,800 x 2 cats x 2 nights');
    await tester.tap(find.byKey(const Key('stay-card-HP-1001')));
    await tester.pumpAndSettle();
    final Finder detailScroll = find.byKey(const Key('detail-scroll'));
    expect(find.byKey(const Key('detail-receipt')), findsOneWidget);
    expect(find.textContaining('2 cats'), findsWidgets, reason: 'detail must show a two-cat party');
    expect(find.textContaining('Maple'), findsWidgets);
    expect(find.textContaining('Fern'), findsWidgets);
    expect(find.text(r'$328.00'), findsWidgets);
    expect(detailScroll, findsOneWidget);
    final Finder care = find.descendant(of: find.byKey(const Key('detail-receipt')), matching: find.text(r'$72.00'));
    expect(care, findsOneWidget, reason: 'care line must be 1,800 x 2 nights x 2 cats');
    final Finder companion = find.descendant(of: find.byKey(const Key('detail-receipt')), matching: find.text(r'$48.00'));
    expect(companion, findsOneWidget, reason: 'companion line must be 2,400 x 2 nights');
    final Finder lodging = find.descendant(of: find.byKey(const Key('detail-receipt')), matching: find.text(r'$208.00'));
    expect(lodging, findsOneWidget, reason: 'room line must stay the primary room charge');
    // Ledger tab shows the duo too.
    await tester.tap(find.byKey(const Key('detail-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nav-bookings')));
    await tester.pumpAndSettle();
    final Finder row = find.byKey(const Key('ledger-row-HP-1001'));
    expect(row, findsOneWidget);
    expect(find.descendant(of: row, matching: find.textContaining('Maple')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.textContaining('Fern')), findsOneWidget);
  });

  testWidgets('A14_ui_duo_cancel_via_ui', (WidgetTester tester) async {
    await _phone(tester);
    final MemoryDocumentStore store = MemoryDocumentStore();
    final RetreatState state = await _open(tester, store);
    final Booking duo = (await tester.runAsync(() async => state.create(BookingRequest(
          catId: 'cat-juniper',
          companionCatId: 'cat-pepper',
          ownerName: 'Verifier Owner',
          roomId: RoomId.mossLoft,
          checkIn: DateTime.utc(2026, 9, 1),
          checkOut: DateTime.utc(2026, 9, 2),
        ))))!;
    expect(duo.price.totalCents, 9600 + 2400);
    await tester.pumpWidget(HushpineApp(state: state));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('stay-card-HP-1001')));
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.byKey(const Key('detail-cancel-booking')));
    expect(find.byKey(const Key('cancel-dialog-confirm')), findsOneWidget);
    // Backing out of the dialog must not cancel anything.
    await tester.tap(find.byKey(const Key('cancel-dialog-keep')));
    await tester.pumpAndSettle();
    expect(state.bookings.single.isConfirmed, isTrue);
    await _tapVisible(tester, find.byKey(const Key('detail-cancel-booking')));
    await tester.tap(find.byKey(const Key('cancel-dialog-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('CANCELLED'), findsOneWidget);
    final Booking cancelled = state.bookings.single;
    expect(cancelled.isCancelled, isTrue);
    expect(cancelled.companionCatId, 'cat-pepper');
    expect(cancelled.price.totalCents, 12000, reason: 'cancelling freezes the duo receipt');
    expect(cancelled.price.companionCents, 2400);
    // Both cats are free again in the engine.
    final Booking again = state.create(BookingRequest(
      catId: 'cat-pepper',
      companionCatId: 'cat-juniper',
      ownerName: 'Verifier Owner',
      roomId: RoomId.cedarDen,
      checkIn: DateTime.utc(2026, 9, 1),
      checkOut: DateTime.utc(2026, 9, 2),
    ));
    expect(again.id, 'HP-1002');
    expect(again.price.totalCents, 10400 + 2400);
    final RetreatState reloaded = await _open(tester, MemoryDocumentStore(store.read()));
    expect(reloaded.bookings.length, 2);
    expect(reloaded.engine.byId('HP-1001')!.isCancelled, isTrue);
    expect(reloaded.engine.byId('HP-1001')!.price.totalCents, 12000);
    expect(reloaded.engine.byId('HP-1002')!.companionCatId, 'cat-juniper');
  });

  testWidgets('A15_ui_one_berth_no_companion', (WidgetTester tester) async {
    await _phone(tester);
    final MemoryDocumentStore store = MemoryDocumentStore();
    final RetreatState state = await _open(tester, store);
    await _pumpForm(tester, state);
    // Choose the primary first: Moss Loft is pre-highlighted as default, but no room is chosen yet.
    await _choosePrimary(tester, 'Mochi · Ragdoll');
    // No room chosen yet -> no companion choices can exist.
    expect(find.byKey(const Key('companion-option-cat-taro')), findsNothing);
    await _chooseRoom(tester, RoomId.pineNook);
    expect(find.byKey(const Key('companion-option-cat-taro')), findsNothing, reason: 'Pine Nook has one berth; Taro must not be offered');
    expect(find.byKey(const Key('companion-option-solo')), findsOneWidget);
    expect(find.textContaining('one berth'), findsWidgets);
    await _enterOwner(tester, 'Verifier Owner');
    await _confirm(tester);
    expect(find.textContaining('Booking HP-1001 is in the book'), findsOneWidget);
    final Booking b = state.bookings.single;
    expect(b.roomId, RoomId.pineNook);
    expect(b.companionCatId, isNull, reason: 'the stored party must be solo');
    expect(b.price.totalCents, 26400);
    expect(b.price.guestCount, 1);
    expect(b.price.companionCents, 0);
    // Engine refuses a forced companion on the one-berth room.
    expect(() => state.create(BookingRequest(
          catId: 'cat-mochi',
          companionCatId: 'cat-taro',
          ownerName: 'Forced',
          roomId: RoomId.pineNook,
          checkIn: DateTime.utc(2026, 9, 6),
          checkOut: DateTime.utc(2026, 9, 8),
        )), throwsArgumentError);
    expect(state.bookings.length, 1);
  });

  testWidgets('A16_ui_ineligible_companions_hidden', (WidgetTester tester) async {
    await _phone(tester);
    final RetreatState state = await _open(tester, MemoryDocumentStore());
    await _pumpForm(tester, state);
    // Pick the room first so the only variable is the primary.
    await _chooseRoom(tester, RoomId.cedarDen);
    await _choosePrimary(tester, 'Olive · Russian Blue');
    expect(find.byKey(const Key('companion-option-cat-taro')), findsNothing);
    expect(find.byKey(const Key('companion-option-cat-mochi')), findsNothing);
    expect(find.byKey(const Key('companion-option-cat-biscuit')), findsNothing);
    expect(find.byKey(const Key('companion-option-cat-olive')), findsNothing, reason: 'a cat cannot be its own companion');
    expect(find.byKey(const Key('companion-option-solo')), findsOneWidget);
    // Same name confusion guard: another cat with a different id never appears.
    await _choosePrimary(tester, 'Biscuit · Scottish Fold');
    expect(find.byKey(const Key('companion-option-cat-nori')), findsOneWidget, reason: 'Nori is bonded to Biscuit');
    expect(find.byKey(const Key('companion-option-cat-taro')), findsNothing);
    expect(find.byKey(const Key('companion-option-cat-mochi')), findsNothing);
    expect(find.byKey(const Key('companion-option-cat-biscuit')), findsNothing);
    // Whole roster sanity: only the bonded partner is offered for every cat.
    final Map<String, String?> partner = <String, String?>{
      'cat-mochi': 'cat-taro', 'cat-taro': 'cat-mochi',
      'cat-juniper': 'cat-pepper', 'cat-pepper': 'cat-juniper',
      'cat-olive': null, 'cat-biscuit': 'cat-nori', 'cat-nori': 'cat-biscuit',
      'cat-maple': 'cat-fern', 'cat-fern': 'cat-maple', 'cat-kiwi': null,
      'cat-willow': null, 'cat-sesame': null, 'cat-poppy': null,
      'cat-hazel': null, 'cat-inky': null, 'cat-pebble': null, 'cat-leo': null,
      'cat-dill': null, 'cat-luna': null, 'cat-clementine': null,
    };
    for (final MapEntry<String, String?> e in partner.entries) {
      final List<String> elig = state.engine.eligibleCompanions(e.key, RoomId.mossLoft).map((c) => c.id).toList();
      if (e.value == null) {
        expect(elig, isEmpty, reason: '${e.key} has no bonded housemate');
      } else {
        expect(elig, <String>[e.value!], reason: '${e.key} may only bring ${e.value}');
      }
      expect(state.engine.eligibleCompanions(e.key, RoomId.pineNook), isEmpty, reason: 'one-berth rooms never offer a companion');
    }
  });

  testWidgets('A17_ui_room_switch_drops_companion', (WidgetTester tester) async {
    await _phone(tester);
    final RetreatState state = await _open(tester, MemoryDocumentStore());
    await _pumpForm(tester, state);
    await _chooseRoom(tester, RoomId.mossLoft);
    await _choosePrimary(tester, 'Mochi · Ragdoll');
    await _pickCompanion(tester, 'cat-taro');
    expect(_quote(tester), r'$360.00');
    // Downgrade to the one-berth room: the companion choice must vanish and the quote drop to solo.
    await _chooseRoom(tester, RoomId.pineNook);
    expect(find.byKey(const Key('companion-option-cat-taro')), findsNothing);
    expect(_quote(tester), r'$264.00', reason: 'after switching to a one-berth room the form must not keep charging a companion');
    await _enterOwner(tester, 'Verifier Owner');
    await _confirm(tester);
    final Booking b = state.bookings.single;
    expect(b.roomId, RoomId.pineNook);
    expect(b.companionCatId, isNull);
    expect(b.price.totalCents, 26400);
    expect(b.price.guestCount, 1);
  });

  testWidgets('A18_ui_migrated_legacy_frozen_detail', (WidgetTester tester) async {
    await _phone(tester);
    final MemoryDocumentStore store = MemoryDocumentStore(_legacyDoc);
    final RetreatState state = await _open(tester, store);
    await tester.pumpWidget(HushpineApp(state: state));
    await tester.pumpAndSettle();
    // Board after silent migration: active legacy records only, frozen totals verbatim.
    expect(find.text('Willow · Moss Loft'), findsOneWidget);
    expect(find.text('Kiwi · Cedar Den'), findsOneWidget);
    expect(find.text('Dill · Cedar Den'), findsOneWidget);
    expect(find.text(r'$779.80'), findsOneWidget, reason: 'HP-1002 must still show its sold frozen total 779.80, not a re-quote at today\'s duo prices');
    expect(find.text(r'$104.00'), findsOneWidget);
    expect(find.text(r'$0.00'), findsOneWidget);
    expect(find.text('3 of 3'), findsOneWidget, reason: 'Pine Nook is held by legacy HP-1000; all three rooms are in use');
    // HP-1000: six-night stay sold before the threshold changed. New rules would
    // charge 655.20; the frozen legacy receipt is 708.00 with no discount.
    expect(find.text('Sesame · Pine Nook'), findsOneWidget);
    expect(find.text(r'$708.00'), findsOneWidget, reason: 'legacy six-night total must not be re-quoted with the new five-night rule');
    expect(find.text(r'$655.20'), findsNothing, reason: 'a re-quote at the new rules is a regression');
    expect(find.byKey(const Key('stay-card-HP-1000')), findsOneWidget);
    expect(find.textContaining('1 nights'), findsNothing, reason: 'singular one-night label is valid; merely ensure no ungrammatical plural');
    // Cancelled legacy row is not on the board.
    expect(find.byKey(const Key('stay-card-HP-1001')), findsNothing);
    await tester.tap(find.byKey(const Key('stay-card-HP-1002')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Willow'), findsWidgets);
    expect(find.text(r'$779.80'), findsWidgets);
    final Finder receipt = find.byKey(const Key('detail-receipt'));
    expect(receipt, findsOneWidget);
    expect(find.descendant(of: receipt, matching: find.text(r'$672.00')), findsOneWidget, reason: 'legacy lodging line is frozen at 672.00');
    expect(find.descendant(of: receipt, matching: find.text(r'$175.00')), findsOneWidget, reason: 'legacy care line 175.00 is frozen (old grooming 2,500 per night once)');
    expect(find.descendant(of: receipt, matching: find.text(r'-$67.20')), findsOneWidget, reason: 'legacy discount -67.20 stays as recorded');
    expect(find.descendant(of: receipt, matching: find.textContaining('Companion')), findsNothing, reason: 'legacy solo stay must not show a companion line');
    expect(find.textContaining('Taro'), findsNothing);
    expect(find.textContaining('bonded pair'), findsNothing);
    // Back, open the legacy comp: zero money, still one guest.
    await _tapVisible(tester, find.byKey(const Key('detail-back')));
    await tester.tap(find.byKey(const Key('stay-card-HP-1004')));
    await tester.pumpAndSettle();
    final Finder compReceipt = find.byKey(const Key('detail-receipt'));
    expect(compReceipt, findsOneWidget);
    expect(find.descendant(of: compReceipt, matching: find.text(r'$0.00')), findsWidgets);
    // Ledger shows all five records including the cancelled legacy one, with old totals.
    await _tapVisible(tester, find.byKey(const Key('detail-back')));
    await tester.tap(find.byKey(const Key('nav-bookings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ledger-row-HP-1000')), findsOneWidget);
    final Finder sesameRow = find.byKey(const Key('ledger-row-HP-1000'));
    expect(find.descendant(of: sesameRow, matching: find.text(r'$708.00')), findsOneWidget, reason: 'ledger keeps the legacy six-night total 708.00');
    expect(find.byKey(const Key('ledger-row-HP-1001')), findsOneWidget);
    expect(find.byKey(const Key('ledger-row-HP-1002')), findsOneWidget);
    expect(find.byKey(const Key('ledger-row-HP-1003')), findsOneWidget);
    expect(find.byKey(const Key('ledger-row-HP-1004')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('ledger-row-HP-1001')), matching: find.text(r'$212.00')), findsOneWidget, reason: 'cancelled legacy total stays 212.00');
    expect(find.descendant(of: find.byKey(const Key('ledger-row-HP-1002')), matching: find.text(r'$779.80')), findsOneWidget);
    // And the persisted document kept every legacy amount while adding the schema marker.
    final Map<String, dynamic> doc = jsonDecode(store.read()!) as Map<String, dynamic>;
    expect(doc['schemaVersion'], 2);
    final List<dynamic> rows = doc['bookings'] as List<dynamic>;
    final List<int> totals = rows.map((dynamic r) => ((r as Map<String, dynamic>)['price'] as Map<String, dynamic>)['totalCents'] as int).toList();
    expect(totals, <int>[70800, 21200, 77980, 10400, 0]);
    // Open HP-1000 itself: receipt lines are frozen at the old rules.
    await _tapVisible(tester, find.byKey(const Key('ledger-row-HP-1000')));
    final Finder pineReceipt = find.byKey(const Key('detail-receipt'));
    expect(pineReceipt, findsOneWidget);
    expect(find.descendant(of: pineReceipt, matching: find.text(r'$528.00')), findsOneWidget, reason: 'legacy room line 528.00');
    expect(find.descendant(of: pineReceipt, matching: find.text(r'$180.00')), findsOneWidget, reason: 'legacy care line 180.00');
    expect(find.descendant(of: pineReceipt, matching: find.text(r'$708.00')), findsOneWidget, reason: 'legacy total 708.00');
    expect(find.textContaining(r'-$'), findsNothing, reason: 'legacy six-night stay had no discount; a new-rule discount line would be a re-quote');
  });

  testWidgets('A19_ui_duplicate_bonded_blocked_with_message', (WidgetTester tester) async {
    await _phone(tester);
    final MemoryDocumentStore store = MemoryDocumentStore();
    final RetreatState state = await _open(tester, store);
    await tester.runAsync(() async {
      // An existing solo stay for Taro in Cedar Den 1-4 Sep.
      state.create(BookingRequest(
        catId: 'cat-taro',
        ownerName: 'Verifier Owner',
        roomId: RoomId.cedarDen,
        checkIn: DateTime.utc(2026, 9, 1),
        checkOut: DateTime.utc(2026, 9, 4),
      ));
    });
    await _pumpForm(tester, state);
    await _chooseRoom(tester, RoomId.mossLoft);
    await _choosePrimary(tester, 'Mochi · Ragdoll');
    await _pickCompanion(tester, 'cat-taro');
    expect(_quote(tester), r'$360.00', reason: 'the form may quote it, but the engine decides');
    await _enterOwner(tester, 'Verifier Owner');
    await _confirm(tester);
    // Must not create the booking: the companion already occupies those nights.
    expect(state.bookings.length, 1, reason: 'duplicate companion stay must not be stored');
    expect(find.byKey(const Key('form-error')), findsOneWidget, reason: 'the counter must see why it was refused');
    expect(find.textContaining('Booking HP-1002 is in the book'), findsNothing);
    expect(find.byKey(const Key('form-error')), findsOneWidget);
    final String shown = tester.widget<Text>(find.descendant(of: find.byKey(const Key('form-error')), matching: find.byType(Text))).data ?? '';
    expect(shown.toLowerCase(), contains('night'), reason: 'error should explain the night conflict');
    // Nothing extra written to the store.
    expect((jsonDecode(store.read()!) as Map<String, dynamic>)['bookings'], hasLength(1));
    // After cancelling Taro's solo stay the same form input succeeds.
    await tester.runAsync(() async {
      state.cancel('HP-1001');
    });
    await _confirm(tester);
    expect(find.textContaining('Booking HP-1002 is in the book'), findsOneWidget, reason: 'once the companion is released the duo books');
    final Booking booked = state.engine.byId('HP-1002')!;
    expect(booked.companionCatId, 'cat-taro');
    expect(booked.price.totalCents, 36000);
  });

  testWidgets('A20_ui_long_stay_duo_quote_and_persisted_breakdown', (WidgetTester tester) async {
    await _phone(tester);
    final MemoryDocumentStore store = MemoryDocumentStore();
    final RetreatState state = await _open(tester, store);
    // A five-night bonded stay: new long-stay threshold and duo pricing.
    final Booking b = (await tester.runAsync(() async => state.create(BookingRequest(
          catId: 'cat-biscuit',
          companionCatId: 'cat-nori',
          ownerName: 'Verifier Owner',
          roomId: RoomId.mossLoft,
          checkIn: DateTime.utc(2026, 9, 1),
          checkOut: DateTime.utc(2026, 9, 6),
          careOptions: const <CareOption>[CareOption.dentalTreats, CareOption.oneOnOnePlay],
        ))))!;
    expect(b.companionCatId, 'cat-nori');
    expect(b.price.nights, 5);
    expect(b.price.lodgingCents, 48000);
    expect(b.price.discountCents, 4800, reason: '10% of lodging only, truncating to whole cents');
    expect(b.price.companionCents, 12000, reason: 'flat 2,400 per night, never discounted');
    expect(b.price.careCents, (1800 + 3000) * 5 * 2, reason: 'both cats receive both services each night');
    expect(b.price.totalCents, 48000 - 4800 + 12000 + 48000);
    expect(b.price.guestCount, 2);
    await tester.pumpWidget(HushpineApp(state: state));
    await tester.pumpAndSettle();
    expect(find.text('Biscuit & Nori · Moss Loft'), findsOneWidget);
    expect(find.text(r'$1032.00'), findsOneWidget);
    expect(find.textContaining('5 nights'), findsWidgets);
    await tester.tap(find.byKey(const Key('stay-card-HP-1001')));
    await tester.pumpAndSettle();
    final Finder receipt = find.byKey(const Key('detail-receipt'));
    expect(receipt, findsOneWidget);
    expect(find.descendant(of: receipt, matching: find.text(r'$480.00')), findsNWidgets(2), reason: 'room line 480.00 and care line 480.00 (two cats) are both present');
    expect(find.descendant(of: receipt, matching: find.text(r'$120.00')), findsOneWidget, reason: 'companion line');
    expect(find.descendant(of: receipt, matching: find.text(r'-$48.00')), findsOneWidget, reason: 'discount line');
    expect(find.descendant(of: receipt, matching: find.text(r'$1032.00')), findsWidgets, reason: 'total');
    // The persisted document keeps the breakdown as integer cents.
    final Map<String, dynamic> doc = jsonDecode(store.read()!) as Map<String, dynamic>;
    final Map<String, dynamic> row = Map<String, dynamic>.from((doc['bookings'] as List<dynamic>).single as Map<dynamic, dynamic>);
    final Map<String, dynamic> price = Map<String, dynamic>.from(row['price'] as Map<dynamic, dynamic>);
    expect(row['companionCatId'], 'cat-nori');
    expect(price['nights'], 5);
    expect(price['lodgingCents'], 48000);
    expect(price['companionCents'], 12000);
    expect(price['careCents'], 48000);
    expect(price['discountCents'], 4800);
    expect(price['totalCents'], 103200);
    expect(price['guestCount'], 2);
  });
}
