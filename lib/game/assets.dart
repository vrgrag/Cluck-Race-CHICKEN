/// Central registry of all image assets bundled with the game.
///
/// Using constants (rather than sprinkling raw strings around the codebase)
/// makes it easier to precache all assets in the splash screen and detect
/// typos at compile time.
class GameAssets {
  static const String verticalLoading =
      'assets/Vertical_Loading_Screen.webp';
  static const String horizontalLoading =
      'assets/Horizontal_Loading_Screen.webp';

  static const String gameName = 'assets/Game_Name.webp';
  static const String icon = 'assets/Icon.png';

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
  static const String bigChickenCage = 'assets/big_chicken_cage_asset.webp';
  static const String smallStraw = 'assets/small_straw_asset.webp';
  static const String bigStraw = 'assets/big_straw_asset.webp';

  /// All assets that should be preloaded during the splash screen.
  static const List<String> allImages = <String>[
    verticalLoading,
    horizontalLoading,
    gameName,
    icon,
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
