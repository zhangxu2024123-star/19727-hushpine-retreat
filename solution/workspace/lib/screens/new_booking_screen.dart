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
/// Release 2.0 lets the counter add one bonded housemate to the party when
/// the chosen suite has a second berth. The quote in the footer is recomputed
/// from the same [PricingService] the engine uses when the booking is written,
/// so the preview is always what gets charged.
class NewBookingScreen extends StatefulWidget {
  const NewBookingScreen({super.key, required this.state});

  final RetreatState state;

  @override
  State<NewBookingScreen> createState() => _NewBookingScreenState();
}

class _StayFormData {
  const _StayFormData({
    required this.catIds,
    required this.room,
    required this.checkIn,
    required this.checkOut,
    required this.careOptions,
    required this.compTrial,
  });

  final List<String> catIds;
  /// Null until the counter has actually chosen a suite: an unpriced form
  /// must not silently quote (or book) the first suite in the list.
  final Room? room;
  final DateTime checkIn;
  final DateTime checkOut;
  final Set<CareOption> careOptions;
  final bool compTrial;
}

class _NewBookingScreenState extends State<NewBookingScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _owner = TextEditingController();
  String? _catId;
  String? _companionId;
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

  int get _guestCount => _companionId == null ? 1 : 2;

  List<CatProfile> get _eligibleCompanions =>
      widget.state.engine.eligibleCompanions(_catId, _roomId);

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

  /// Changes the primary or the room and drops a companion that is no longer
  /// eligible, so the form can never hold a party it could not book.
  void _selectParty({String? primary, RoomId? room, bool clearPrimary = false}) {
    setState(() {
      if (clearPrimary) _catId = primary;
      if (room != null) _roomId = room;
      final List<String> eligible = _eligibleCompanions.map((CatProfile c) => c.id).toList();
      if (_companionId != null && !eligible.contains(_companionId)) {
        _companionId = null;
      }
      _error = null;
    });
  }

  PriceBreakdown? _quote(_StayFormData data) {
    final Room? room = data.room;
    if (room == null) return null;
    final int nights = nightsBetween(data.checkIn, data.checkOut);
    if (nights <= 0) return null;
    return _pricing.quote(
      room: room,
      checkIn: data.checkIn,
      checkOut: data.checkOut,
      careOptions: data.careOptions.toList(),
      compTrial: data.compTrial,
      hasCompanion: data.catIds.length > 1,
    );
  }

  _StayFormData _snapshot() => _StayFormData(
        catIds: <String>[
          if (_catId != null) _catId!,
          if (_companionId != null) _companionId!,
        ],
        room: _roomId == null ? null : roomById(_roomId!),
        checkIn: _checkIn,
        checkOut: _checkOut,
        careOptions: Set<CareOption>.of(_care),
        compTrial: _compTrial,
      );

  void _submit() {
    setState(() => _error = null);
    // _submit only runs from the enabled footer button; re-check the form so
    // the owner name is still enforced when the keyboard action submits.
    if (!(_formKey.currentState?.validate() ?? true)) return;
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
          companionCatId: _companionId,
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

  String _guestName(String id) => widget.state.cats.where((CatProfile c) => c.id == id).firstOrNull?.name ?? id;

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
    final Room? room = _roomId == null ? null : roomById(_roomId!);
    final List<CatProfile> eligible = _eligibleCompanions;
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
                  const _SectionLabel('SUITE'),
                  for (final Room r in widget.state.rooms) ...<Widget>[
                    _RoomTile(
                      room: r,
                      selected: _roomId == r.id,
                      onTap: () => _selectParty(room: r.id),
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 14),
                  const _SectionLabel('GUESTS'),
                  DropdownButtonFormField<String>(
                    key: const Key('guest-picker'),
                    initialValue: _catId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Primary guest'),
                    items: widget.state.cats
                        .map((CatProfile c) => DropdownMenuItem<String>(
                              value: c.id,
                              child: Text('${c.name} · ${c.breed}', overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (String? v) => _selectParty(primary: v ?? '', clearPrimary: true),
                  ),
                  const SizedBox(height: 14),
                  _CompanionPicker(
                    primaryChosen: _catId != null,
                    room: room,
                    primaryBond: widget.state.cats.where((CatProfile c) => c.id == _catId).firstOrNull?.bondId,
                    eligible: eligible,
                    selectedId: _companionId,
                    onPick: (String? id) => setState(() {
                      _companionId = id;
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
                    Notice(_error!, key: const Key('form-error')),
                  ],
                  const SizedBox(height: 22),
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
                  const _SectionLabel('CARE, PER NIGHT, PER CAT'),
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
          catCount: _guestCount,
          carePerNight: _carePerNight,
          onContinue: _submit,
        ),
      ],
    );
  }

  Widget _buildReceipt(BuildContext context, Booking booking) {
    final Room room = roomById(booking.roomId);
    final String party = booking.guestCatIds.map(_guestName).join(' & ');
    final bool duo = booking.companionCatId != null;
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
                Text('$party ${duo ? 'are' : 'is'} expected on ${formatDay(booking.checkIn)} for ${nightsLabel(booking.price.nights)} in ${room.name}.',
                    key: const Key('receipt-summary'),
                    style: const TextStyle(color: Color(0xFFD8E9DF), fontSize: 14, height: 1.4)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            key: const Key('receipt-breakdown'),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: <Widget>[
                  MoneyRow('Room · ${nightsLabel(booking.price.nights)}', booking.price.lodgingCents),
                  if (duo) MoneyRow('Companion · ${nightsLabel(booking.price.nights)}', booking.price.companionCents),
                  MoneyRow(duo ? 'Care services · 2 cats' : 'Care services', booking.price.careCents),
                  if (booking.price.discountCents > 0)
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

/// Second-guest controls. Shows the solo choice plus exactly the housemates
/// the engine considers eligible for the current primary and room.
class _CompanionPicker extends StatelessWidget {
  const _CompanionPicker({
    required this.primaryChosen,
    required this.room,
    required this.primaryBond,
    required this.eligible,
    required this.selectedId,
    required this.onPick,
  });

  final bool primaryChosen;
  final Room? room;
  final String? primaryBond;
  final List<CatProfile> eligible;
  final String? selectedId;
  final ValueChanged<String?> onPick;

  @override
  Widget build(BuildContext context) {
    final Room? r = room;
    String helper;
    if (!primaryChosen) {
      helper = 'Choose the primary guest first. Then add one bonded housemate if the suite has a second berth.';
    } else if (r == null) {
      helper = 'Pick a suite to see whether a housemate can join.';
    } else if (r.berths < 2) {
      helper = '${r.name} has one berth — this stay is solo.';
    } else if (eligible.isEmpty) {
      helper = 'No bonded housemate on the roster can join this guest.';
    } else {
      helper = 'Optional. Only cats already bonded to this guest are shown.';
    }
    return Container(
      key: const Key('companion-picker'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: HushpineColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HushpineColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('BONDED HOUSEMATE', style: _sectionLabelStyle),
          const SizedBox(height: 6),
          Text(helper, key: const Key('companion-helper'), style: const TextStyle(fontSize: 12.5, color: HushpineColors.muted)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              ChoiceChip(
                key: const Key('companion-option-solo'),
                label: const Text('Solo stay'),
                selected: selectedId == null,
                onSelected: (_) => onPick(null),
              ),
              for (final CatProfile c in eligible)
                ChoiceChip(
                  key: Key('companion-option-${c.id}'),
                  label: Text(c.name),
                  selected: selectedId == c.id,
                  onSelected: (_) => onPick(selectedId == c.id ? null : c.id),
                ),
            ],
          ),
          if (room != null && eligible.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'With ${eligible.first.name}: room rate + ${money(PricingService.companionRateCents)} per night companion fee.',
              style: const TextStyle(fontSize: 12.5, color: HushpineColors.ink, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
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
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(room.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                        Pill(
                          room.berths == 1 ? '1 BERTH' : '${room.berths} BERTHS',
                          background: room.berths == 1 ? HushpineColors.amberSoft : HushpineColors.pineSoft,
                          foreground: room.berths == 1 ? HushpineColors.amber : HushpineColors.pine,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(room.blurb, style: const TextStyle(fontSize: 12.5, color: HushpineColors.muted)),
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
    final bool duo = catCount > 1;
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
                      q == null ? 'Select a suite' : money(q.totalCents),
                      key: const Key('quote-total'),
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: HushpineColors.pine),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      q == null
                          ? 'Pick a suite to see the stay total.'
                          : '${duo ? '2 cats' : '1 cat'} · ${nightsLabel(q.nights)} · stay total',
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
