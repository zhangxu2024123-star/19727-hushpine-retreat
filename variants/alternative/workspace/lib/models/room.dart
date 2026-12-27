/// A boarding room in the retreat.
///
/// The retreat is deliberately tiny: every room is a private suite with a
/// fixed number of cat berths. A berth is one cat's sleeping place. Rooms are
/// only ever sold as a whole to one party, never per berth and never shared
/// between parties.
///
/// Release 2.0: Moss Loft and Cedar Den were fitted with a second berth, so
/// they can host one primary cat plus one bonded companion. Pine Nook still
/// has a single berth.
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

  /// Number of sleeping berths. A room with two berths holds a primary cat
  /// and at most one bonded companion from the same booking.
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
    blurb: 'Upstairs loft with two perches, two berths and a slow sunbeam.',
    nightlyRateCents: 9600,
    berths: 2,
  ),
  Room(
    id: RoomId.cedarDen,
    name: 'Cedar Den',
    blurb: 'Quiet cedar-lined corner suite, two berths, near the catnip pots.',
    nightlyRateCents: 10400,
    berths: 2,
  ),
];

Room roomById(RoomId id) => kRooms.firstWhere((Room r) => r.id == id);
