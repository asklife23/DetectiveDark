/// Names of the placeholder drawings.
///
/// Until real artwork exists, every scene, inspection and item names one of
/// these styles and the game draws it with a `CustomPainter`. When an
/// asset path is set in the content JSON, the style is no longer used.
abstract final class PlaceholderStyles {
  static const villaExterior = 'villa_exterior';
  static const villaDoorClosed = 'villa_door_closed';
  static const villaDoorOpen = 'villa_door_open';
  static const statueCloseup = 'statue_closeup';
  static const villaHall = 'villa_hall';
  static const statuePlaque = 'statue_plaque';
  static const marketSquare = 'market_square';
  static const itemBrassKey = 'item_brass_key';
  static const itemPillBottle = 'item_pill_bottle';
  static const itemPhotoHalf = 'item_photo_half';
  static const itemPhotoHalfRight = 'item_photo_half_right';
  static const itemPhotoRestored = 'item_photo_restored';

  /// Close-ups that puzzles are played on (ADR 0020).
  static const strongboxCloseup = 'strongbox_closeup';

  /// Objects drawn on top of a scene (hotspot sprites, ADR 0012). They
  /// fill their own small box and have a transparent background.
  static const spriteBrassKey = 'sprite_brass_key';
  static const spriteLetter = 'sprite_letter';
  static const spritePillBottle = 'sprite_pill_bottle';
  static const spriteMarketSign = 'sprite_market_sign';
  static const spriteStrongbox = 'sprite_strongbox';
  static const spritePhotoHalf = 'sprite_photo_half';

  /// Characters as figures standing in a scene.
  static const silhouettePharmacist = 'silhouette_pharmacist';
  static const silhouetteCafeOwner = 'silhouette_cafe_owner';

  /// Characters as portraits in the dialogue panel: head and shoulders.
  static const portraitPharmacist = 'portrait_pharmacist';
  static const portraitCafeOwner = 'portrait_cafe_owner';

  /// Every style name content may use.
  static const Set<String> names = {
    villaExterior,
    villaDoorClosed,
    villaDoorOpen,
    statueCloseup,
    villaHall,
    statuePlaque,
    marketSquare,
    itemBrassKey,
    itemPillBottle,
    itemPhotoHalf,
    itemPhotoHalfRight,
    itemPhotoRestored,
    strongboxCloseup,
    spriteBrassKey,
    spriteLetter,
    spritePillBottle,
    spriteMarketSign,
    spriteStrongbox,
    spritePhotoHalf,
    silhouettePharmacist,
    silhouetteCafeOwner,
    portraitPharmacist,
    portraitCafeOwner,
  };
}
