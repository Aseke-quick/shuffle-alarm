import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shuffle_alarm/core/wav.dart';

void main() {
  test('wraps PCM16 in a 44-byte WAV header', () {
    final pcm = Uint8List.fromList([1, 0, 2, 0, 3, 0, 4, 0]);
    final wav = wavFromPcm16(pcm, sampleRate: 22050);
    final data = ByteData.sublistView(wav);
    expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(wav.sublist(8, 16)), 'WAVEfmt ');
    expect(data.getUint32(4, Endian.little), 36 + 8);
    expect(data.getUint16(20, Endian.little), 1); // PCM
    expect(data.getUint16(22, Endian.little), 1); // mono
    expect(data.getUint32(24, Endian.little), 22050);
    expect(data.getUint32(28, Endian.little), 44100); // bytes per second
    expect(String.fromCharCodes(wav.sublist(36, 40)), 'data');
    expect(data.getUint32(40, Endian.little), 8);
    expect(wav.sublist(44), pcm);
  });

  test('pcmDuration is the length of the samples', () {
    expect(
      pcm16Duration(44100 * 3, sampleRate: 22050),
      const Duration(seconds: 3),
    );
  });
}
