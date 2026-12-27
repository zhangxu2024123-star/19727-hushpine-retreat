import 'package:flutter/material.dart';

import '../models/booking.dart';
import '../models/cat_profile.dart';
import '../models/price_breakdown.dart';
import '../models/retreat_state.dart';
import '../models/room.dart';
import '../theme.dart';
import '../widgets/atoms.dart';

/// A single reservation: the party, the suite, the dates, the frozen receipt
/// and the cancel action. The receipt is read straight from the booking; it
/// is never re-quoted, so older bookings keep the amounts they were sold at.
class BookingDetailScreen extends StatefulWidget {
  const BookingDetailScreen({super.key, required this.state, required this.bookingId});

  final RetreatState state;
  final String bookingId;

  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  String? _error;
  bool _busy = false;

  Future<void> _cancel(Booking booking) async {
    final String party = booking.guestCatIds.map(_nameOf).join(' and ');
    final bool? sure = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Cancel this stay?'),
        content: Text(
          'Cancelling frees ${roomById(booking.roomId).name} for those nights and releases $party. '
          'The recorded price stays on the booking for the house ledger.',
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('cancel-dialog-keep'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep booking'),
          ),
          FilledButton(
            key: const Key('cancel-dialog-confirm'),
            style: FilledButton.styleFrom(backgroundColor: HushpineColors.rose),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cancel stay'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      widget.state.cancel(booking.id);
    } on ArgumentError catch (e) {
      _error = e.message.toString();
    }
    if (mounted) {
      setState(() {
        _busy = false;
      });
    }
  }

  String _nameOf(String id) =>
      widget.state.cats.where((CatProfile c) => c.id == id).firstOrNull?.name ?? id;

  @override
  Widget build(BuildContext context) {
    final Booking? booking = widget.state.engine.byId(widget.bookingId);
    if (booking == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Booking')),
        body: const Center(child: Text('That booking no longer exists.')),
      );
    }
    final Room room = roomById(booking.roomId);
    final bool duo = booking.companionCatId != null;
    final PriceBreakdown price = booking.price;
    final int covered = price.guestCount;
    final bool freeWindow = widget.state.engine.isWithinFreeCancellationWindow(booking.checkIn);
    return Scaffold(
      backgroundColor: HushpineColors.paper,
      appBar: AppBar(
        title: Text('Booking ${booking.id}'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: booking.isCancelled
                  ? const Pill('CANCELLED', background: HushpineColors.roseSoft, foreground: HushpineColors.rose)
                  : const Pill('CONFIRMED'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          key: const Key('detail-scroll'),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Icon(Icons.pets_rounded, color: HushpineColors.pine),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              duo ? '$covered cats · bonded pair' : '1 cat · solo stay',
                              key: const Key('detail-party-count'),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (final String id in booking.guestCatIds)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 30,
                                height: 30,
                                decoration: const BoxDecoration(color: HushpineColors.pineSoft, shape: BoxShape.circle),
                                child: Center(
                                  child: Text(_nameOf(id).substring(0, 1),
                                      style: const TextStyle(fontWeight: FontWeight.w800, color: HushpineColors.pine, fontSize: 13)),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  id == booking.catId ? '${_nameOf(id)} · primary guest' : '${_nameOf(id)} · companion',
                                  key: Key('detail-guest-$id'),
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 4),
                      Text('Owner · ${booking.ownerName}', style: const TextStyle(color: HushpineColors.muted, fontSize: 13.5)),
                      const SizedBox(height: 14),
                      const HairLine(),
                      const SizedBox(height: 12),
                      _DetailRow(icon: Icons.meeting_room_outlined, label: 'Suite', value: '${room.name} · ${room.berths == 1 ? "1 berth" : "${room.berths} berths"}'),
                      _DetailRow(icon: Icons.nights_stay_outlined, label: 'Nights', value: '${dayRange(booking.checkIn, booking.checkOut)} · ${nightsLabel(price.nights)}'),
                      _DetailRow(icon: Icons.event_available_outlined, label: 'Free cancellation', value: freeWindow ? 'Yes — cancel up to 2 days before check-in' : 'Closed — within 2 days of check-in'),
                      if (booking.compTrial)
                        const _DetailRow(icon: Icons.card_giftcard_rounded, label: 'Trial night', value: 'Complimentary stay from the house'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                key: const Key('detail-receipt'),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: <Widget>[
                      MoneyRow('Room · ${nightsLabel(price.nights)}', price.lodgingCents),
                      if (price.companionCents > 0)
                        MoneyRow('Companion · ${nightsLabel(price.nights)}', price.companionCents),
                      MoneyRow(covered > 1 ? 'Care services · $covered cats' : 'Care services', price.careCents),
                      if (price.discountCents > 0)
                        MoneyRow('Long-stay discount', price.discountCents, negative: true),
                      const HairLine(),
                      MoneyRow('Total', price.totalCents, emphasize: true),
                    ],
                  ),
                ),
              ),
              if (price.guestCount == 1 && booking.isConfirmed) ...<Widget>[
                const SizedBox(height: 10),
                const Text(
                  'Solo booking — one cat, one berth.',
                  key: Key('detail-solo-note'),
                  style: TextStyle(fontSize: 12.5, color: HushpineColors.muted),
                ),
              ],
              if (_error != null) ...<Widget>[
                const SizedBox(height: 14),
                Notice(_error!),
              ],
              const SizedBox(height: 20),
              if (booking.isConfirmed) ...<Widget>[
                OutlinedButton.icon(
                  key: const Key('detail-cancel-booking'),
                  onPressed: _busy ? null : () => _cancel(booking),
                  style: OutlinedButton.styleFrom(foregroundColor: HushpineColors.rose, side: const BorderSide(color: HushpineColors.rose)),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('Cancel booking'),
                ),
                const SizedBox(height: 12),
                const Text(
                  'The room is released immediately. Cancellation never changes the price stored on this booking.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: HushpineColors.muted, height: 1.35),
                ),
              ] else
                const Notice('This stay was cancelled and its nights are back on the market.', tone: NoticeTone.info, icon: Icons.undo_rounded),
              const SizedBox(height: 16),
              TextButton(
                key: const Key('detail-back'),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Back to the board'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: HushpineColors.amber),
          const SizedBox(width: 10),
          SizedBox(
            width: 118,
            child: Text(label, style: const TextStyle(fontSize: 13, color: HushpineColors.muted, fontWeight: FontWeight.w600)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
