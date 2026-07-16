import '../cypher/keystream.dart';

// Encoded endpoints & credentials — each byte list is produced by
// `tool/seed_packer.dart` and decoded at runtime by `peel()`.
//
// The public gate endpoint (cluckrace.com/config.php) and the GCD
// retry URL are already packed. The AppsFlyer Dev Key and Firebase
// project number are intentionally left empty until the manager
// provides them; empty arrays decode to "" and the app degrades to
// the native game path safely.

/// POST target for the mode-decision gate.
const List<int> _gateEndpoint = <int>[
  71, 227, 8, 85, 96, 101, 178, 20, 247, 61, 9, 218, 65, 104, 237, 161, 175,
  213, 65, 108, 199, 1, 132, 189, 144, 200, 148, 137, 152, 88, 121, 161
];

/// GCD base URL for the Organic-status recheck.
const List<int> _gcdBase = <int>[
  71, 227, 8, 85, 96, 101, 178, 20, 243, 50, 24, 202, 78, 113, 162, 163, 186,
  139, 81, 101, 198, 87, 130, 160, 208, 205, 146, 131, 153, 65, 127, 162, 184,
  111, 216, 49, 93, 86, 29, 200, 117, 154, 4, 105, 176, 59, 22
];

/// Chrome major/build fragment for the forged User-Agent.
/// Fresh 149.x build per the .cursor/rules gray_user_agent contract.
const List<int> _chromeTag = <int>[
  30, 163, 69, 11, 35, 113, 170, 3, 166, 98, 82, 136, 30, 45
];

/// WebKit fragment for the forged User-Agent.
const List<int> _webkitTag = <int>[26, 164, 75, 11, 32, 105];

/// AppsFlyer Dev Key.
const List<int> _attributionKey = <int>[
  110, 248, 46, 65, 74, 20, 223, 8, 172, 43, 8, 227, 68, 80, 220, 171,
  172, 207, 22, 96, 220, 71,
];

/// Firebase project number (from google-services.json → project_number).
const List<int> _messagingProject = <int>[
  24, 160, 77, 29, 35, 103, 175, 10, 165, 100, 75, 141,
];

String liftGateEndpoint() => peel(_gateEndpoint);
String liftAttributionKey() => peel(_attributionKey);
String liftMessagingProject() => peel(_messagingProject);
String liftChromeTag() => peel(_chromeTag);
String liftWebkitTag() => peel(_webkitTag);

/// Composes the GCD retry URL for the given app + device identifiers.
/// Returns an empty string if either the base or the Dev Key are
/// still unset — callers must treat "" as "GCD retry unavailable".
String composeGcdUrl(String appId, String deviceId) {
  final String base = peel(_gcdBase);
  final String key = liftAttributionKey();
  if (base.isEmpty || key.isEmpty) return '';
  return '$base$appId?devkey=$key&device_id=$deviceId';
}
