import 'package:flutter/material.dart';

import '../models/booking.dart';
import '../models/retreat_state.dart';
import '../theme.dart';
import '../widgets/atoms.dart';
import 'booking_detail_screen.dart';
import 'new_booking_screen.dart';

/// The nightly overview: occupancy at a glance and the upcoming stays.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.state, required this.onChanged});

  final RetreatState state;
  final VoidCallback onChanged;

  Future<void> _openNew(BuildContext context) async {
    final bool? created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) => NewBookingScreen(state: state),
      ),
    );
    if (created == true) onChanged();
  }

  Future<void> _openDetail(BuildContext context, String id) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => BookingDetailScreen(state: state, bookingId: id),
      ),
    );
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final List<Booking> confirmed = state.confirmedBookings;
    final int occupiedRooms = confirmed.map((Booking b) => b.roomId).toSet().length;
    return Scaffold(
      backgroundColor: HushpineColors.paper,
      body: SafeArea(
        child: CustomScrollView(
          key: const Key('home-scroll'),
          slivers: <Widget>[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('HUSHPINE', style: _brandStyle),
                          const SizedBox(height: 4),
                          Text('The nightly board', style: Theme.of(context).textTheme.headlineMedium),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: HushpineColors.pine,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.pets_rounded, color: Colors.white, size: 22),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: _OccupancyCard(
                  rooms: state.rooms.length,
                  occupied: occupiedRooms,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Confirmed stays (${confirmed.length})',
                        key: const Key('confirmed-count'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    FilledButton.icon(
                      key: const Key('home-new-booking'),
                      onPressed: () => _openNew(context),
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: const Text('New booking'),
                    ),
                  ],
                ),
              ),
            ),
            if (confirmed.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: _EmptyBoard(),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                sliver: SliverList.separated(
                  itemCount: confirmed.length,
                  separatorBuilder: (BuildContext context, int index) => const SizedBox(height: 12),
                  itemBuilder: (BuildContext context, int index) {
                    final Booking b = confirmed[index];
                    return _StayCard(booking: b, state: state,
                        onTap: () => _openDetail(context, b.id));
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

const TextStyle _brandStyle = TextStyle(
  fontSize: 12,
  fontWeight: FontWeight.w800,
  letterSpacing: 2.4,
  color: HushpineColors.amber,
);

class _OccupancyCard extends StatelessWidget {
  const _OccupancyCard({required this.rooms, required this.occupied});

  final int rooms;
  final int occupied;

  @override
  Widget build(BuildContext context) {
    final int free = rooms - occupied;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: HushpineColors.pine,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'ROOMS IN USE',
                  style: TextStyle(fontSize: 11, letterSpacing: 1.8, fontWeight: FontWeight.w700,
                      color: Color(0xFFB9D7C7)),
                ),
                const SizedBox(height: 6),
                Text(
                  '$occupied of $rooms',
                  key: const Key('occupancy-value'),
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Colors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  free == 0 ? 'Every suite is holding a guest.' : '$free ${free == 1 ? 'suite' : 'suites'} still free to book.',
                  style: const TextStyle(fontSize: 13, color: Color(0xFFD8E9DF)),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 58,
            height: 58,
            child: CircularProgressIndicator(
              value: rooms == 0 ? 0 : occupied / rooms,
              strokeWidth: 7,
              strokeCap: StrokeCap.round,
              backgroundColor: const Color(0xFF3F6E5A),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFF5B971)),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyBoard extends StatelessWidget {
  const _EmptyBoard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
      decoration: BoxDecoration(
        color: HushpineColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: HushpineColors.line),
      ),
      child: Column(
        children: <Widget>[
          const Icon(Icons.nightlight_round, size: 34, color: HushpineColors.amber),
          const SizedBox(height: 10),
          Text('No cats checked in yet', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          const Text(
            'Tap New booking to reserve a suite for a guest.',
            textAlign: TextAlign.center,
            style: TextStyle(color: HushpineColors.muted, fontSize: 13.5),
          ),
        ],
      ),
    );
  }
}

class _StayCard extends StatelessWidget {
  const _StayCard({required this.booking, required this.state, required this.onTap});

  final Booking booking;
  final RetreatState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final room = state.rooms.firstWhere((r) => r.id == booking.roomId);
    final String party = booking.guestCatIds
        .map((String id) => state.cats.where((c) => c.id == id).firstOrNull?.name ?? id)
        .join(' & ');
    final bool duo = booking.companionCatId != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('stay-card-${booking.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: HushpineColors.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: HushpineColors.line),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: HushpineColors.pineSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Text(
                    booking.id.replaceFirst('HP-', ''),
                    style: const TextStyle(fontWeight: FontWeight.w800, color: HushpineColors.pine),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '$party · ${room.name}',
                      key: Key('stay-title-${booking.id}'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${dayRange(booking.checkIn, booking.checkOut)} · ${nightsLabel(booking.price.nights)}${duo ? ' · 2 cats' : ''}',
                      style: const TextStyle(fontSize: 13, color: HushpineColors.muted),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    money(booking.price.totalCents),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: HushpineColors.ink),
                  ),
                  const SizedBox(height: 4),
                  const Icon(Icons.chevron_right_rounded, color: HushpineColors.muted, size: 20),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
