// ignore_for_file: avoid_print
//
// SEED PACKER — encodes plaintext into byte lists that
// `lib/cypher/keystream.dart` can decode at runtime.
//
// Run with:
//   dart run tool/seed_packer.dart
// then paste the printed arrays into `lib/setup/veiled_strings.dart`.
//
// The salt phrase / wheel size below MUST match `keystream.dart` — the
// scheme is symmetric.

const String saltPhrase = 'Yq7!coop_Ra_92';
const int wheelSize = 33;

List<int> forgeWheel() {
  int hash = 0x811C9DC5;
  for (final int c in saltPhrase.codeUnits) {
    hash = (hash ^ c) & 0xFFFFFFFF;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  int cog = hash == 0 ? 0x9E3779B9 : hash;
  final List<int> wheel = List<int>.filled(wheelSize, 0);
  for (int i = 0; i < wheelSize; i++) {
    cog ^= (cog << 13) & 0xFFFFFFFF;
    cog ^= cog >> 17;
    cog ^= (cog << 5) & 0xFFFFFFFF;
    cog &= 0xFFFFFFFF;
    wheel[i] = (cog >> 16) & 0xFF;
  }
  return wheel;
}

final List<int> wheel = forgeWheel();

List<int> pack(String plain) {
  final List<int> bytes = plain.codeUnits;
  final List<int> out = List<int>.filled(bytes.length, 0);
  for (int i = 0; i < bytes.length; i++) {
    out[i] = (bytes[i] ^ wheel[i % wheelSize] ^ (i & 0xFF)) & 0xFF;
  }
  return out;
}

void emit(String label, String plain) {
  if (plain.isEmpty) {
    print('// $label — (empty, populate later)');
    print('const <int>[]; // $label\n');
    return;
  }
  final List<int> packed = pack(plain);
  print('// $label  <= "$plain"');
  print('const <int>[${packed.join(', ')}]; // $label\n');
}

void main() {
  // ────── plaintext values (fill AppsFlyer / Firebase in later) ──────
  const String gateEndpoint = 'https://cluckrace.com/config.php';
  const String gcdBase = 'https://gcdsdk.appsflyer.com/install_data/v4.0/';
  const String chromeTag = '149.0.7823.147';
  const String webkitTag = '537.36';
  const String attributionKey = 'AoRdYKB38ztZnJPif44cvi';
  const String messagingProject = '771808211574';

  print('=== Cluck Race seed_packer ===\n');
  emit('gate endpoint', gateEndpoint);
  emit('gcd base', gcdBase);
  emit('chrome tag', chromeTag);
  emit('webkit tag', webkitTag);
  emit('attribution key', attributionKey);
  emit('messaging project', messagingProject);
}
