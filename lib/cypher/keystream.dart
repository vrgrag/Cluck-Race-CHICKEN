import 'dart:typed_data';

// Keystream string hider — decodes secrets stored as byte lists.
//
// Wire format is a per-project keystream XORed byte-by-byte with the
// plaintext, plus a positional XOR so identical plaintext bytes at
// different offsets encode differently. Encoding is symmetric: the
// same routine that lives in `tool/seed_packer.dart` produces the
// bytes we decode below.
//
// This file is intentionally distinct — codec, seed and stream length
// are unique to this build to avoid a byte-level fingerprint shared
// with any other app under the same developer account.

// Fresh opaque phrase — do not reuse anywhere else.
const String _saltPhrase = 'Yq7!coop_Ra_92';

// Different from the sibling template's cycle length. Kept between
// 16..48 so the FNV-1a seed still produces enough entropy per byte.
const int _wheelSize = 33;

Uint8List _forgeWheel() {
  int hash = 0x811C9DC5;
  for (final int c in _saltPhrase.codeUnits) {
    hash = (hash ^ c) & 0xFFFFFFFF;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  int cog = hash == 0 ? 0x9E3779B9 : hash;
  final Uint8List wheel = Uint8List(_wheelSize);
  for (int i = 0; i < _wheelSize; i++) {
    cog ^= (cog << 13) & 0xFFFFFFFF;
    cog ^= cog >> 17;
    cog ^= (cog << 5) & 0xFFFFFFFF;
    cog &= 0xFFFFFFFF;
    wheel[i] = (cog >> 16) & 0xFF;
  }
  return wheel;
}

final Uint8List _wheel = _forgeWheel();

/// Decodes an encoded byte list back into the original string. Empty
/// input yields an empty string — the safe path we use while some
/// credentials have not landed yet (e.g. AppsFlyer key before launch).
String peel(List<int> packed) {
  if (packed.isEmpty) return '';
  final Uint8List out = Uint8List(packed.length);
  for (int i = 0; i < packed.length; i++) {
    out[i] = (packed[i] ^ _wheel[i % _wheelSize] ^ (i & 0xFF)) & 0xFF;
  }
  return String.fromCharCodes(out);
}
