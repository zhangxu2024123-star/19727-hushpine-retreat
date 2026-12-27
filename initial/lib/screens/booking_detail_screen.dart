import 'package:flutter/material.dart';

import '../models/booking.dart';
import '../models/cat_profile.dart';
import '../models/retreat_state.dart';
import '../models/room.dart';
import '../theme.dart';
import '../widgets/atoms.dart';

/// A single reservation: who, where, when, what it costs and the cancel action.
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
    final bool? sure = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Cancel this stay?'),
        content: Text(
          'Cancelling frees ${roomById(booking.roomId).name} for those nights. '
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
    final CatProfile? guest = widget.state.cats.where((CatProfile c) => c.id == booking.catId).firstOrNull;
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
                              guest == null ? booking.catId : '${guest.name} · ${guest.breed}',
                              key: const Key('detail-guest'),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('Owner · ${booking.ownerName}', style: const TextStyle(color: HushpineColors.muted, fontSize: 13.5)),
                      const SizedBox(height: 14),
                      const HairLine(),
                      const SizedBox(height: 12),
                      _DetailRow(icon: Icons.meeting_room_outlined, label: 'Suite', value: '${room.name} · ${room.berths == 1 ? "1 berth" : "${room.berths} berths"}'),
                      _DetailRow(icon: Icons.nights_stay_outlined, label: 'Nights', value: '${dayRange(booking.checkIn, booking.checkOut)} · ${nightsLabel(booking.price.nights)}'),
                      _DetailRow(icon: Icons.event_available_outlined, label: 'Free cancellation', value: freeWindow ? 'Yes — cancel up to 2 days before check-in' : 'Closed — within 2 days of check-in'),
                      if (booking.compTrial)
                        const _DetailRow(icon: Icons.card_giftcard_rounded, label: 'Trial night', value: 'Complimentary stay from the house'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: <Widget>[
                      MoneyRow('Room · ${nightsLabel(booking.price.nights)}', booking.price.lodgingCents),
                      MoneyRow('Care services', booking.price.careCents),
                      MoneyRow('Long-stay discount', booking.price.discountCents, negative: true),
                      const HairLine(),
                      MoneyRow('Total', booking.price.totalCents, emphasize: true),
                    ],
                  ),
                ),
              ),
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
