/// A boarding room in the retreat.
///
/// The retreat is deliberately tiny: every room is a private suite with a
/// fixed number of cat berths. A berth is one cat's sleeping place. Rooms are
/// only ever sold as a whole, never per berth.
enum RoomId { pineNook, mossLoft, cedarDen }

class Room {
  const Room({
    required this.id,
    required this.name,
    required this.blurb,
    required this.nightlyRateCents,
    required this.berths,
  });

  final RoomId id;
  final String name;
  final String blurb;

  /// Whole-room rate for one night, in integer cents.
  final int nightlyRateCents;

  /// Number of sleeping berths. Any room sleeps at most one cat today.
  final int berths;
}

const List<Room> kRooms = <Room>[
  Room(
    id: RoomId.pineNook,
    name: 'Pine Nook',
    blurb: 'Ground floor, south window, radiators as pillows.',
    nightlyRateCents: 8800,
    berths: 1,
  ),
  Room(
    id: RoomId.mossLoft,
    name: 'Moss Loft',
    blurb: 'Upstairs loft with two perches and a slow sunbeam.',
    nightlyRateCents: 9600,
    berths: 1,
  ),
  Room(
    id: RoomId.cedarDen,
    name: 'Cedar Den',
    blurb: 'Quiet corner suite, cedar-lined, next to the catnip pots.',
    nightlyRateCents: 10400,
    berths: 1,
  ),
];

Room roomById(RoomId id) => kRooms.firstWhere((Room r) => r.id == id);
