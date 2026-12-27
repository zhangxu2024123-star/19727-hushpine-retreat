import 'dart:io';

import 'package:flutter/material.dart';

import 'data/store.dart';
import 'models/booking.dart';
import 'models/cat_profile.dart';
import 'models/room.dart';
import 'models/retreat_state.dart';
import 'screens/booking_detail_screen.dart';
import 'screens/home_screen.dart';
import 'theme.dart';
import 'widgets/atoms.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadHushpineFonts();
  runApp(HushpineApp(state: RetreatState.open(FileDocumentStore(defaultStorePath()))));
}

/// Where the device keeps its single JSON document.
String defaultStorePath() {
  final Map<String, String> env = Platform.environment;
  final String base = env['HUSHPINE_DATA_DIR'] ??
      '${env['LOCALAPPDATA'] ?? Directory.systemTemp.path}${Platform.pathSeparator}hushpine_retreat';
  return '$base${Platform.pathSeparator}retreat.json';
}

/// File-backed adapter for the counter tablet. Writes are synchronous and
/// atomic enough for a single-process counter app; tests use [MemoryDocumentStore].
class FileDocumentStore implements DocumentStore {
  FileDocumentStore(this.path);

  final String path;

  @override
  String? read() {
    final File file = File(path);
    if (!file.existsSync()) return null;
    return file.readAsStringSync();
  }

  @override
  void write(String document) {
    final File file = File(path);
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(document, flush: true);
  }
}

class HushpineApp extends StatefulWidget {
  const HushpineApp({super.key, required this.state});

  final RetreatState state;

  @override
  State<HushpineApp> createState() => _HushpineAppState();
}

class _HushpineAppState extends State<HushpineApp> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hushpine Cat Retreat',
      debugShowCheckedModeBanner: false,
      theme: hushpineTheme(),
      home: _CounterShell(state: widget.state, tab: _tab, onTab: (int t) => setState(() => _tab = t)),
    );
  }
}

class _CounterShell extends StatefulWidget {
  const _CounterShell({required this.state, required this.tab, required this.onTab});

  final RetreatState state;
  final int tab;
  final ValueChanged<int> onTab;

  @override
  State<_CounterShell> createState() => _CounterShellState();
}

class _CounterShellState extends State<_CounterShell> {
  void _refresh() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: widget.tab,
        children: <Widget>[
          HomeScreen(state: widget.state, onChanged: _refresh),
          _RosterTab(state: widget.state),
          _LedgerTab(state: widget.state, onChanged: _refresh),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: widget.tab,
        onDestinationSelected: widget.onTab,
        destinations: const <NavigationDestination>[
          NavigationDestination(key: Key('nav-board'), icon: Icon(Icons.grid_view_rounded, size: 22), label: 'Board'),
          NavigationDestination(key: Key('nav-cats'), icon: Icon(Icons.pets_rounded, size: 22), label: 'Cats'),
          NavigationDestination(key: Key('nav-bookings'), icon: Icon(Icons.receipt_long_rounded, size: 22), label: 'Bookings'),
        ],
      ),
    );
  }
}

class _RosterTab extends StatelessWidget {
  const _RosterTab({required this.state});

  final RetreatState state;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        children: <Widget>[
          Text('Guest cats', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 4),
          Text('${state.cats.length} cats on the roster', style: const TextStyle(color: HushpineColors.muted, fontSize: 13.5)),
          const SizedBox(height: 16),
          for (final CatProfile cat in state.cats) ...<Widget>[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: HushpineColors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: HushpineColors.line),
              ),
              child: Row(
                children: <Widget>[
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: HushpineColors.pineSoft,
                    child: Text(cat.name.substring(0, 1), style: const TextStyle(fontWeight: FontWeight.w800, color: HushpineColors.pine)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('${cat.name} · ${cat.breed}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                        const SizedBox(height: 2),
                        Text('${cat.ageYears} yrs · ${cat.notes}', style: const TextStyle(fontSize: 12.5, color: HushpineColors.muted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _LedgerTab extends StatelessWidget {
  const _LedgerTab({required this.state, required this.onChanged});

  final RetreatState state;
  final VoidCallback onChanged;

  int get _collected => state.confirmedBookings
      .where((Booking b) => b.isConfirmed)
      .fold<int>(0, (int s, Booking b) => s + b.price.totalCents);

  Future<void> _open(BuildContext context, Booking b) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => BookingDetailScreen(state: state, bookingId: b.id),
      ),
    );
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final List<Booking> all = state.bookings;
    return SafeArea(
      child: ListView(
        key: const Key('ledger-scroll'),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        children: <Widget>[
          Text('Bookings ledger', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 4),
          Text('${all.length} ${all.length == 1 ? 'record' : 'records'} · confirmed totals ${money(_collected)}',
              style: const TextStyle(color: HushpineColors.muted, fontSize: 13.5)),
          const SizedBox(height: 16),
          if (all.isEmpty)
            const Notice('No bookings on this device yet. Create one from the board.', tone: NoticeTone.info, icon: Icons.info_outline_rounded),
          for (final Booking b in all) ...<Widget>[
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: Key('ledger-row-${b.id}'),
                onTap: () => _open(context, b),
                borderRadius: BorderRadius.circular(16),
                child: Ink(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: HushpineColors.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: HushpineColors.line),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text('${b.id} · ${b.guestCatIds.map((String id) => state.cats.where((CatProfile c) => c.id == id).firstOrNull?.name ?? id).join(' & ')}',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                            const SizedBox(height: 2),
                            Text('${roomById(b.roomId).name} · ${formatDay(b.checkIn)} → ${formatDay(b.checkOut)}',
                                style: const TextStyle(fontSize: 12.5, color: HushpineColors.muted)),
                          ],
                        ),
                      ),
                      Pill(
                        b.isCancelled ? 'CANCELLED' : 'CONFIRMED',
                        background: b.isCancelled ? HushpineColors.roseSoft : HushpineColors.pineSoft,
                        foreground: b.isCancelled ? HushpineColors.rose : HushpineColors.pine,
                      ),
                      const SizedBox(width: 8),
                      Text(money(b.price.totalCents),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}
