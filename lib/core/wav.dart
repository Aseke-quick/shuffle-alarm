import 'dart:typed_data';

/// Wraps [pcm], 16-bit little-endian mono samples, in a WAV file, which every
/// platform's player can read.
Uint8List wavFromPcm16(Uint8List pcm, {required int sampleRate}) {
  const header = 44;
  final out = Uint8List(header + pcm.length);
  final data = ByteData.sublistView(out);
  void text(int at, String s) => out.setRange(at, at + s.length, s.codeUnits);
  text(0, 'RIFF');
  data
    ..setUint32(4, 36 + pcm.length, Endian.little)
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little) // PCM
    ..setUint16(22, 1, Endian.little) // mono
    ..setUint32(24, sampleRate, Endian.little)
    ..setUint32(28, sampleRate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little)
    ..setUint32(40, pcm.length, Endian.little);
  text(8, 'WAVEfmt ');
  text(36, 'data');
  out.setRange(header, out.length, pcm);
  return out;
}

/// How long [byteCount] bytes of 16-bit mono PCM at [sampleRate] last.
Duration pcm16Duration(int byteCount, {required int sampleRate}) =>
    Duration(microseconds: byteCount * 1000000 ~/ (sampleRate * 2));
