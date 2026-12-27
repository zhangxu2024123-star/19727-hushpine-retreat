import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hushpine_retreat/data/store.dart';
import 'package:hushpine_retreat/main.dart';
import 'package:hushpine_retreat/models/retreat_state.dart';
import 'package:hushpine_retreat/models/room.dart';
import 'package:hushpine_retreat/services/booking_engine.dart';

/// Real widget rendering of the counter app into PNG files.
///
/// Run with the folder for the images in HUSHPINE_RENDER_DIR (absolute).
/// Rendered by flutter_tester's Skia backend at a 412x915 logical-pixel phone
/// canvas, 2x device pixels. Roboto comes from the bundled assets in
/// pubspec.yaml; the Material icon glyphs come from the flutter_test font
/// manifest. This is a widget-test rendering, not an Android emulator capture.
const String _tag = 'render';

/// flutter_test starts with only the Ahem placeholder face. Load the app's
/// bundled Roboto faces and the SDK's MaterialIcons glyph font the same way
/// the engine does on a device, so the capture shows real typography.
Future<void> _loadRealFonts() async {
  final String flutterRoot = Platform.environment['FLUTTER_ROOT']!;
  final FontLoader roboto = FontLoader('Roboto');
  for (final String face in <String>['roboto-regular.ttf', 'roboto-medium.ttf', 'roboto-bold.ttf', 'roboto-black.ttf']) {
    final ByteData bytes = ByteData.sublistView(File('assets/fonts/$face').readAsBytesSync());
    roboto.addFont(Future<ByteData>.value(bytes));
  }
  await roboto.load();
  final FontLoader icons = FontLoader('MaterialIcons');
  final File iconFile = File('$flutterRoot/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
  icons.addFont(Future<ByteData>.value(ByteData.sublistView(iconFile.readAsBytesSync())));
  await icons.load();
}

Future<void> _setPhone(WidgetTester tester, {double height = 915}) async {
  tester.view.devicePixelRatio = 2.0;
  tester.view.physicalSize = Size(412 * 2.0, height * 2.0);
  addTearDown(tester.view.reset);
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  final String dir = Platform.environment['HUSHPINE_RENDER_DIR'] ?? 'renders';
  Directory(dir).createSync(recursive: true);
  await tester.runAsync(() async {
    final RenderRepaintBoundary boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw StateError('No PNG bytes for $name');
    File('$dir${Platform.pathSeparator}$name.png').writeAsBytesSync(data.buffer.asUint8List());
    image.dispose();
  });
}

Widget _stage(GlobalKey key, Widget child, {double height = 915}) {
  return RepaintBoundary(
    key: key,
    child: SizedBox(
      width: 412,
      height: height,
      child: MediaQuery(
        data: MediaQueryData(size: Size(412, height), devicePixelRatio: 2.0),
        child: child,
      ),
    ),
  );
}

/// A v1.4 document exactly as the old app wrote it: no schemaVersion, no
/// party fields. `HP-1002` is a seven-night solo stay with a stored 10%
/// lodging discount (6,720) and grooming; `HP-1001` is cancelled.
const String legacyDocument = '''
{"bookings":[
 {"id":"HP-1001","catId":"cat-mochi","ownerName":"Nora Tulley","roomId":"pineNook","checkIn":"2026-08-10","checkOut":"2026-08-12","careOptions":["dentalTreats"],"price":{"nights":2,"lodgingCents":17600,"careCents":3600,"discountCents":0,"totalCents":21200},"status":"cancelled","compTrial":false,"wroteOff":false},
 {"id":"HP-1002","catId":"cat-willow","ownerName":"Ida Fairweather","roomId":"mossLoft","checkIn":"2026-09-10","checkOut":"2026-09-17","careOptions":["grooming"],"price":{"nights":7,"lodgingCents":67200,"careCents":17500,"discountCents":6720,"totalCents":77980},"status":"confirmed","compTrial":false,"wroteOff":false},
 {"id":"HP-1003","catId":"cat-kiwi","ownerName":"Owen Quarrie","roomId":"cedarDen","checkIn":"2026-09-12","checkOut":"2026-09-13","careOptions":[],"price":{"nights":1,"lodgingCents":10400,"careCents":0,"discountCents":0,"totalCents":10400},"status":"confirmed","compTrial":false,"wroteOff":false},
 {"id":"HP-1004","catId":"cat-dill","ownerName":"Margot Pell","roomId":"cedarDen","checkIn":"2026-09-20","checkOut":"2026-09-22","careOptions":["dentalTreats"],"price":{"nights":2,"lodgingCents":10400,"careCents":3600,"discountCents":0,"totalCents":0},"status":"confirmed","compTrial":true,"wroteOff":false}
]}
''';

void main() {
  testWidgets('$_tag 01 migrated board', (WidgetTester tester) async {
    await _setPhone(tester);
    await tester.runAsync(_loadRealFonts);
    final GlobalKey key = GlobalKey();
    final MemoryDocumentStore store = MemoryDocumentStore(legacyDocument);
    final RetreatState state = (await tester.runAsync(() async => RetreatState.open(store, clock: () => DateTime.utc(2026, 8, 20))))!;
    await tester.pumpWidget(_stage(key, HushpineApp(state: state)));
    await tester.pumpAndSettle();
    await _capture(tester, key, '01_board_after_migration');
    // The board is a migration in place: the store is now v2, amounts frozen.
    final Map<String, dynamic> doc = jsonDecode(store.read()!) as Map<String, dynamic>;
    expect(doc['schemaVersion'], 2);
    final Map<String, dynamic> willow = (doc['bookings'] as List<dynamic>)[1] as Map<String, dynamic>;
    expect(willow['companionCatId'], isNull);
    final Map<String, dynamic> wp = willow['price'] as Map<String, dynamic>;
    expect(wp['lodgingCents'], 67200);
    expect(wp['discountCents'], 6720);
    expect(wp['careCents'], 17500);
    expect(wp['totalCents'], 77980);
    expect(find.text('2 of 3'), findsOneWidget);
    // Legacy totals are shown verbatim: HP-1002 keeps its old 779.80 receipt.
    expect(find.text(r'$772.80'), findsOneWidget);
    expect(find.text(r'$104.00'), findsOneWidget);
    expect(find.text(r'$0.00'), findsOneWidget);
  });

  testWidgets('$_tag 02 duo quote in progress', (WidgetTester tester) async {
    await _setPhone(tester);
    await tester.runAsync(_loadRealFonts);
    final GlobalKey key = GlobalKey();
    final MemoryDocumentStore store = MemoryDocumentStore(legacyDocument);
    final RetreatState state = (await tester.runAsync(() async => RetreatState.open(store, clock: () => DateTime.utc(2026, 8, 20))))!;
    await tester.pumpWidget(_stage(key, HushpineApp(state: state)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-new-booking')));
    await tester.pumpAndSettle();
    // room first, then primary, then companion
    await tester.tap(find.byKey(const Key('room-tile-mossLoft')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('guest-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mochi · Ragdoll').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('companion-option-cat-taro')));
    await tester.pumpAndSettle();
    await tester.drag(find.byKey(const Key('new-booking-scroll')), const Offset(0, -330));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('owner-field')), 'Nora Tulley');
    await tester.tap(find.byKey(const Key('care-tile-grooming')));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await _capture(tester, key, '02_new_booking_duo_quote');
    // 3 nights: room 28,800 + companion 7,200 + grooming 2,500 x 3 nights x 2 cats = 51,000.
    expect(find.text(r'$510.00'), findsOneWidget);
    expect(find.text('2 cats · 3 nights · stay total'), findsOneWidget);
    await tester.drag(find.byKey(const Key('new-booking-scroll')), const Offset(0, 320));
    await tester.pumpAndSettle();
    await _capture(tester, key, '03_new_booking_duo_party');
  });

  testWidgets('$_tag 04 receipt then board shows duo', (WidgetTester tester) async {
    await _setPhone(tester);
    await tester.runAsync(_loadRealFonts);
    final GlobalKey key = GlobalKey();
    final MemoryDocumentStore store = MemoryDocumentStore(legacyDocument);
    final RetreatState state = (await tester.runAsync(() async => RetreatState.open(store, clock: () => DateTime.utc(2026, 8, 20))))!;
    await tester.pumpWidget(_stage(key, HushpineApp(state: state)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-new-booking')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('room-tile-mossLoft')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('guest-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mochi · Ragdoll').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('companion-option-cat-taro')));
    await tester.pumpAndSettle();
    await tester.drag(find.byKey(const Key('new-booking-scroll')), const Offset(0, -330));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('owner-field')), 'Nora Tulley');
    await tester.tap(find.byKey(const Key('care-tile-grooming')));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('confirm-booking')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-booking')));
    await tester.pumpAndSettle();
    expect(find.text('Booking HP-1005 is in the book'), findsOneWidget);
    await _capture(tester, key, '04_duo_receipt');
    await tester.tap(find.byKey(const Key('receipt-done')));
    await tester.pumpAndSettle();
    await _capture(tester, key, '05_board_with_duo');
    expect(find.byKey(const Key('stay-card-HP-1005')), findsOneWidget);
  });

  testWidgets('$_tag 06 detail of duo and legacy', (WidgetTester tester) async {
    await _setPhone(tester, height: 1000);
    await tester.runAsync(_loadRealFonts);
    final GlobalKey key = GlobalKey();
    final MemoryDocumentStore store = MemoryDocumentStore(legacyDocument);
    final RetreatState state = (await tester.runAsync(() async => RetreatState.open(store, clock: () => DateTime.utc(2026, 8, 20))))!;
    await tester.pumpWidget(_stage(key, HushpineApp(state: state), height: 1000));
    await tester.pumpAndSettle();
    // Create via the engine so this test is independent of form scrolling.
    await tester.runAsync(() async {
      state.create(BookingRequest(
        catId: 'cat-juniper',
        companionCatId: 'cat-pepper',
        ownerName: 'Nora Tulley',
        roomId: RoomId.mossLoft,
        checkIn: DateTime.utc(2026, 9, 1),
        checkOut: DateTime.utc(2026, 9, 8),
        careOptions: const [],
      ));
    });
    await tester.tap(find.byKey(const Key('nav-bookings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ledger-row-HP-1005')));
    await tester.pumpAndSettle();
    await _capture(tester, key, '06_duo_detail_long_stay');
    expect(find.textContaining('Juniper · primary guest'), findsOneWidget);
    expect(find.textContaining('Pepper · companion'), findsOneWidget);
    // 7 nights: room 67,200 + companion 16,800 - discount 6,720 = 77,280.
    expect(find.text(r'$772.80'), findsWidgets);
  });
}
