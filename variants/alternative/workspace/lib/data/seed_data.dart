import '../models/cat_profile.dart';
import '../models/room.dart';

/// Fictional roster shipped with the counter app. No real customer data.
const List<CatProfile> kSeedCats = <CatProfile>[
  CatProfile(
    id: 'cat-mochi',
    name: 'Mochi',
    breed: 'Ragdoll',
    ageYears: 4,
    bondId: 'bond-yawn',
    notes: 'Sleeps through breakfast. Bonded to Taro.',
  ),
  CatProfile(
    id: 'cat-taro',
    name: 'Taro',
    breed: 'British Shorthair',
    ageYears: 5,
    bondId: 'bond-yawn',
    notes: 'Quiet groomer. Bonded to Mochi.',
  ),
  CatProfile(
    id: 'cat-juniper',
    name: 'Juniper',
    breed: 'Maine Coon',
    ageYears: 3,
    bondId: 'bond-lantern',
    notes: 'Chatty, likes the high perch.',
  ),
  CatProfile(
    id: 'cat-pepper',
    name: 'Pepper',
    breed: 'Domestic Shorthair',
    ageYears: 7,
    bondId: 'bond-lantern',
    notes: 'Senior lady. Bonded to Juniper.',
  ),
  CatProfile(
    id: 'cat-olive',
    name: 'Olive',
    breed: 'Russian Blue',
    ageYears: 2,
    bondId: 'bond-single-olive',
    notes: 'Shy with new cats, warms up after dinner.',
  ),
  CatProfile(
    id: 'cat-biscuit',
    name: 'Biscuit',
    breed: 'Scottish Fold',
    ageYears: 6,
    bondId: 'bond-cedar',
    notes: 'Needs medication at 8pm.',
  ),
  CatProfile(
    id: 'cat-nori',
    name: 'Nori',
    breed: 'Bengal',
    ageYears: 3,
    bondId: 'bond-cedar',
    notes: 'Athletic. Bonded to Biscuit.',
  ),
  CatProfile(
    id: 'cat-maple',
    name: 'Maple',
    breed: 'Persian',
    ageYears: 8,
    bondId: 'bond-fern',
    notes: 'Daily coat brushing is essential.',
  ),
  CatProfile(
    id: 'cat-fern',
    name: 'Fern',
    breed: 'Siberian',
    ageYears: 4,
    bondId: 'bond-fern',
    notes: 'Maple’s littermate. Bonded to Maple.',
  ),
  CatProfile(
    id: 'cat-kiwi',
    name: 'Kiwi',
    breed: 'American Curl',
    ageYears: 1,
    bondId: 'bond-kiwi',
    notes: 'First long stay. Needs a slow introduction.',
  ),
  CatProfile(
    id: 'cat-willow',
    name: 'Willow',
    breed: 'Turkish Angora',
    ageYears: 9,
    bondId: 'bond-willow',
    notes: 'Deaf. Approach from the front.',
  ),
  CatProfile(
    id: 'cat-sesame',
    name: 'Sesame',
    breed: 'Abyssinian',
    ageYears: 2,
    bondId: 'bond-sesame',
    notes: 'Boundless energy. Loves the play sessions.',
  ),
  CatProfile(
    id: 'cat-poppy',
    name: 'Poppy',
    breed: 'Norwegian Forest Cat',
    ageYears: 6,
    bondId: 'bond-single-poppy',
    notes: 'Gentle giant. Comes with her own blanket.',
  ),
  CatProfile(
    id: 'cat-hazel',
    name: 'Hazel',
    breed: 'Cornish Rex',
    ageYears: 5,
    bondId: 'bond-single-hazel',
    notes: 'Seeks warmth. Radiator access required.',
  ),
  CatProfile(
    id: 'cat-inky',
    name: 'Inky',
    breed: 'Bombay',
    ageYears: 10,
    bondId: 'bond-inky',
    notes: 'Slow eater. Dental treats approved by vet.',
  ),
  CatProfile(
    id: 'cat-pebble',
    name: 'Pebble',
    breed: 'Exotic Shorthair',
    ageYears: 3,
    bondId: 'bond-pebble',
    notes: 'Flat-faced. Needs a quiet, cool room.',
  ),
  CatProfile(
    id: 'cat-leo',
    name: 'Leo',
    breed: 'Savannah',
    ageYears: 4,
    bondId: 'bond-leo',
    notes: 'Likes heights. Cannot share with shy cats.',
  ),
  CatProfile(
    id: 'cat-dill',
    name: 'Dill',
    breed: 'Manx',
    ageYears: 11,
    bondId: 'bond-single-dill',
    notes: 'Retired therapy cat. Very mellow.',
  ),
  CatProfile(
    id: 'cat-luna',
    name: 'Luna',
    breed: 'Sphynx',
    ageYears: 5,
    bondId: 'bond-luna',
    notes: 'Needs sweaters and warm rooms.',
  ),
  CatProfile(
    id: 'cat-clementine',
    name: 'Clementine',
    breed: 'Oriental Shorthair',
    ageYears: 2,
    bondId: 'bond-clementine',
    notes: 'Curious and vocal. Loves the loft.',
  ),
];

CatProfile? findCat(String? id) {
  for (final CatProfile c in kSeedCats) {
    if (c.id == id) return c;
  }
  return null;
}

/// Default rooms from the catalogue. The retreat has fixed rooms.
List<Room> seedRooms() => List<Room>.of(kRooms);
