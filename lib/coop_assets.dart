/// Central path registry for every packaged image.
///
/// Every widget that draws a bitmap should reference a constant here
/// so a folder rename is a one-file operation and typos become
/// compile-time errors.
class CoopAssets {
  const CoopAssets._();

  // ── Loading / status screens (orientation-aware pairs) ─────
  static const String verticalLoading =
      'assets/Vertical_Loading_Screen.webp';
  static const String horizontalLoading =
      'assets/Horizontal_Loading_Screen.webp';
  static const String verticalNoWifi =
      'assets/Vertical_Nowifi_Screen.webp';
  static const String horizontalNoWifi =
      'assets/Horizontal_Nowifi_Screen.webp';
  static const String verticalNotifications =
      'assets/Vertical_Notifications_Screen.webp';
  static const String horizontalNotifications =
      'assets/Horizontal_Notifications_Screen.webp';

  // ── Branding + native game art ─────────────────────────────
  static const String gameName = 'assets/Game_Name.webp';
  static const String badge = 'assets/Icon.png';

  static const String bg1 = 'assets/bg1_asset.webp';
  static const String bg2 = 'assets/bg2_asset.webp';
  static const String bg3 = 'assets/bg3_asset.webp';

  static const String coin = 'assets/coin_asset.webp';
  static const String egg1 = 'assets/egg1_asset.webp';
  static const String egg2 = 'assets/egg2_asset.webp';

  static const String barrel = 'assets/barrel_asset.webp';
  static const String smallBasket = 'assets/small_basket_asset.webp';
  static const String bigBasket = 'assets/big_basket_asset.webp';
  static const String smallStorage = 'assets/small_storage_asset.webp';
  static const String bigStorage = 'assets/big_storage_asset.webp';
  static const String smallChickenCage =
      'assets/small_chicken_cage_asset.webp';
  static const String bigChickenCage =
      'assets/big_chicken_cage_asset.webp';
  static const String smallStraw = 'assets/small_straw_asset.webp';
  static const String bigStraw = 'assets/big_straw_asset.webp';

  /// Everything precached during the loading stage.
  static const List<String> preloadAll = <String>[
    verticalLoading,
    horizontalLoading,
    verticalNoWifi,
    horizontalNoWifi,
    verticalNotifications,
    horizontalNotifications,
    gameName,
    badge,
    bg1,
    bg2,
    bg3,
    coin,
    egg1,
    egg2,
    barrel,
    smallBasket,
    bigBasket,
    smallStorage,
    bigStorage,
    smallChickenCage,
    bigChickenCage,
    smallStraw,
    bigStraw,
  ];

  /// Subset used by the native garden path (skips WebView-only art).
  static const List<String> gardenAll = <String>[
    gameName,
    badge,
    bg1,
    bg2,
    bg3,
    coin,
    egg1,
    egg2,
    barrel,
    smallBasket,
    bigBasket,
    smallStorage,
    bigStorage,
    smallChickenCage,
    bigChickenCage,
    smallStraw,
    bigStraw,
  ];
}
