import 'package:flutter/material.dart';

import '../models/booking.dart';
import '../models/care_option.dart';
import '../models/cat_profile.dart';
import '../models/price_breakdown.dart';
import '../models/retreat_state.dart';
import '../models/room.dart';
import '../services/booking_engine.dart';
import '../services/pricing_service.dart';
import '../theme.dart';
import '../widgets/atoms.dart';

/// Counter form for a new stay.
///
/// Today the form takes one guest and any number of dated nights. The quote
/// in the footer is recomputed from the same [PricingService] the engine uses
/// when the booking is written, so the preview is always what gets charged.
class NewBookingScreen extends StatefulWidget {
  const NewBookingScreen({super.key, required this.state});

  final RetreatState state;

  @override
  State<NewBookingScreen> createState() => _NewBookingScreenState();
}

class _StayFormData {
  const _StayFormData({
    required this.catIds,
    required this.roomId,
    required this.checkIn,
    required this.checkOut,
    required this.careOptions,
    required this.compTrial,
  });

  final List<String> catIds;
  final RoomId roomId;
  final DateTime checkIn;
  final DateTime checkOut;
  final Set<CareOption> careOptions;
  final bool compTrial;
}

class _NewBookingScreenState extends State<NewBookingScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _owner = TextEditingController();
  String? _catId;
  RoomId? _roomId;
  DateTime _checkIn = DateTime.utc(2026, 9, 1);
  DateTime _checkOut = DateTime.utc(2026, 9, 4);
  final Set<CareOption> _care = <CareOption>{};
  bool _compTrial = false;
  String? _error;
  Booking? _created;

  @override
  void dispose() {
    _owner.dispose();
    super.dispose();
  }

  PricingService get _pricing => const PricingService();

  /// Nightly care subtotal shown in the footer, per guest-night.
  int get _carePerNight => _care.fold<int>(0, (int s, CareOption c) => s + c.priceCents);

  Future<void> _pickDate({required bool checkIn}) async {
    final DateTime initial = checkIn ? _checkIn : _checkOut;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.utc(2026, 1, 1),
      lastDate: DateTime.utc(2027, 12, 31),
    );
    if (picked == null) return;
    setState(() {
      final DateTime day = DateTime.utc(picked.year, picked.month, picked.day);
      if (checkIn) {
        _checkIn = day;
        if (!_checkOut.isAfter(day)) {
          _checkOut = day.add(const Duration(days: 1));
        }
      } else {
        _checkOut = day;
      }
      _error = null;
    });
  }

  PriceBreakdown? _quote(_StayFormData data) {
    final int nights = nightsBetween(data.checkIn, data.checkOut);
    if (nights <= 0) return null;
    return _pricing.quote(
      room: roomById(data.roomId),
      checkIn: data.checkIn,
      checkOut: data.checkOut,
      careOptions: data.careOptions.toList(),
      compTrial: data.compTrial,
    );
  }

  _StayFormData _snapshot() => _StayFormData(
        catIds: _catId == null ? <String>[] : <String>[_catId!],
        roomId: _roomId ?? RoomId.pineNook,
        checkIn: _checkIn,
        checkOut: _checkOut,
        careOptions: Set<CareOption>.of(_care),
        compTrial: _compTrial,
      );

  void _submit() {
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final String? catId = _catId;
    final RoomId? roomId = _roomId;
    if (catId == null) {
      setState(() => _error = 'Choose a guest for this stay.');
      return;
    }
    if (roomId == null) {
      setState(() => _error = 'Choose a suite for this stay.');
      return;
    }
    try {
      final Booking booking = widget.state.create(
        BookingRequest(
          catId: catId,
          ownerName: _owner.text,
          roomId: roomId,
          checkIn: _checkIn,
          checkOut: _checkOut,
          careOptions: _care.toList(),
          compTrial: _compTrial,
        ),
      );
      setState(() => _created = booking);
    } on ArgumentError catch (e) {
      setState(() => _error = e.message.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HushpineColors.paper,
      appBar: AppBar(
        title: Text(_created == null ? 'New booking' : 'Stay confirmed'),
      ),
      body: SafeArea(
        child: _created == null ? _buildForm(context) : _buildReceipt(context, _created!),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final _StayFormData snapshot = _snapshot();
    final PriceBreakdown? quote = _quote(snapshot);
    final int nights = nightsBetween(_checkIn, _checkOut);
    return Column(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            key: const Key('new-booking-scroll'),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const _SectionLabel('GUEST'),
                  DropdownButtonFormField<String>(
                    key: const Key('guest-picker'),
                    initialValue: _catId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Which cat is staying?'),
                    items: widget.state.cats
                        .map((CatProfile c) => DropdownMenuItem<String>(
                              value: c.id,
                              child: Text('${c.name} · ${c.breed}', overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (String? v) => setState(() {
                      _catId = v;
                      _error = null;
                    }),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const Key('owner-field'),
                    controller: _owner,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Owner name'),
                    validator: (String? v) =>
                        (v == null || v.trim().isEmpty) ? 'Owner name is required' : null,
                  ),
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Notice(_error!),
                  ],
                  const SizedBox(height: 22),
                  const _SectionLabel('SUITE'),
                  for (final Room room in widget.state.rooms) ...<Widget>[
                    _RoomTile(
                      room: room,
                      selected: _roomId == room.id,
                      onTap: () => setState(() {
                        _roomId = room.id;
                        _error = null;
                      }),
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 14),
                  const _SectionLabel('DATES'),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _DateTile(
                          key: const Key('checkin-tile'),
                          label: 'Check-in',
                          day: _checkIn,
                          onTap: () => _pickDate(checkIn: true),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _DateTile(
                          key: const Key('checkout-tile'),
                          label: 'Check-out',
                          day: _checkOut,
                          onTap: () => _pickDate(checkIn: false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    nights > 0 ? '${nightsLabel(nights)} · checkout day is not charged' : 'Check-out must be after check-in.',
                    key: const Key('nights-hint'),
                    style: const TextStyle(fontSize: 12.5, color: HushpineColors.muted),
                  ),
                  const SizedBox(height: 22),
                  const _SectionLabel('CARE, PER NIGHT'),
                  for (final CareOption option in CareOption.values) ...<Widget>[
                    _CareTile(
                      option: option,
                      selected: _care.contains(option),
                      onTap: () => setState(() {
                        if (!_care.remove(option)) _care.add(option);
                      }),
                    ),
                    const SizedBox(height: 6),
                  ],
                  const SizedBox(height: 10),
                  SwitchListTile.adaptive(
                    key: const Key('comp-trial-switch'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    title: const Text('Complimentary trial night', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    subtitle: const Text('House gift — the whole stay is free.', style: TextStyle(fontSize: 12.5, color: HushpineColors.muted)),
                    value: _compTrial,
                    activeThumbColor: HushpineColors.pine,
                    onChanged: (bool v) => setState(() => _compTrial = v),
                  ),
                ],
              ),
            ),
          ),
        ),
        _QuoteFooter(
          quote: quote,
          catCount: 1,
          carePerNight: _carePerNight,
          onContinue: _submit,
        ),
      ],
    );
  }

  Widget _buildReceipt(BuildContext context, Booking booking) {
    final Room room = roomById(booking.roomId);
    final CatProfile? cat = widget.state.cats.where((CatProfile c) => c.id == booking.catId).firstOrNull;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: HushpineColors.pine,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(Icons.nights_stay_rounded, color: Color(0xFFF5B971), size: 30),
                const SizedBox(height: 10),
                Text('Booking ${booking.id} is in the book',
                    key: const Key('receipt-title'),
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white, height: 1.2)),
                const SizedBox(height: 8),
                Text('${cat?.name ?? booking.catId} is expected on ${formatDay(booking.checkIn)} for ${nightsLabel(booking.price.nights)} in ${room.name}.',
                    style: const TextStyle(color: Color(0xFFD8E9DF), fontSize: 14, height: 1.4)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: <Widget>[
                  MoneyRow('Room · ${nightsLabel(booking.price.nights)}', booking.price.lodgingCents),
                  MoneyRow('Care services', booking.price.careCents),
                  MoneyRow('Long-stay discount', booking.price.discountCents, negative: true),
                  const HairLine(),
                  MoneyRow('Total due', booking.price.totalCents, emphasize: true),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('receipt-done'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Back to the board'),
          ),
        ],
      ),
    );
  }
}

const TextStyle _sectionLabelStyle = TextStyle(
  fontSize: 11.5,
  fontWeight: FontWeight.w800,
  letterSpacing: 1.6,
  color: HushpineColors.muted,
);

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(text, style: _sectionLabelStyle),
      );
}

class _RoomTile extends StatelessWidget {
  const _RoomTile({required this.room, required this.selected, required this.onTap});

  final Room room;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('room-tile-${room.id.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? HushpineColors.pineSoft : HushpineColors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? HushpineColors.pine : HushpineColors.line,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                color: selected ? HushpineColors.pine : HushpineColors.muted,
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(room.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text('${room.berths} ${room.berths == 1 ? "berth" : "berths"} · ${room.blurb}',
                        style: const TextStyle(fontSize: 12.5, color: HushpineColors.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text('${money(room.nightlyRateCents)}/nt',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: HushpineColors.pine)),
            ],
          ),
        ),
      ),
    );
  }
}

class _CareTile extends StatelessWidget {
  const _CareTile({required this.option, required this.selected, required this.onTap});

  final CareOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('care-tile-${option.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? HushpineColors.amberSoft : HushpineColors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? HushpineColors.amber : HushpineColors.line,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                selected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                color: selected ? HushpineColors.amber : HushpineColors.muted,
                size: 21,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(option.label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              ),
              Text('${money(option.priceCents)}/night',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: HushpineColors.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({super.key, required this.label, required this.day, required this.onTap});

  final String label;
  final DateTime day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: HushpineColors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: HushpineColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(label, style: const TextStyle(fontSize: 11.5, color: HushpineColors.muted, fontWeight: FontWeight.w600)),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.calendar_today_rounded, size: 15, color: HushpineColors.pine),
                    const SizedBox(width: 6),
                    Text(formatDay(day), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuoteFooter extends StatelessWidget {
  const _QuoteFooter({
    required this.quote,
    required this.catCount,
    required this.carePerNight,
    required this.onContinue,
  });

  final PriceBreakdown? quote;
  final int catCount;
  final int carePerNight;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final PriceBreakdown? q = quote;
    return Container(
      decoration: const BoxDecoration(
        color: HushpineColors.card,
        border: Border(top: BorderSide(color: HushpineColors.line)),
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text('ESTIMATED TOTAL', style: _sectionLabelStyle),
                    const SizedBox(height: 2),
                    Text(
                      q == null ? 'Pick dates' : money(q.totalCents),
                      key: const Key('quote-total'),
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: HushpineColors.pine),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      q == null
                          ? 'Check-out must be after check-in.'
                          : '${nightsLabel(q.nights)} · stay total',
                      key: const Key('quote-caption'),
                      style: const TextStyle(fontSize: 12.5, color: HushpineColors.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('confirm-booking'),
              onPressed: q == null ? null : onContinue,
              child: const Text('Confirm booking'),
            ),
          ),
        ],
      ),
    );
  }
}
