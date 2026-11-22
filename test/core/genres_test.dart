import 'package:flutter_test/flutter_test.dart';
import 'package:shuffle_alarm/core/genres.dart';

void main() {
  test('Genres v1 are the nine of the plan, in this order', () {
    expect(libraryGenres, [
      'pop',
      'rock',
      'hip-hop',
      'electronic',
      'lo-fi',
      'classical',
      'jazz',
      'acoustic',
      'nature',
    ]);
  });

  test('sortGenres puts the known genres first, in order, then the rest', () {
    expect(sortGenres(['zen', 'jazz', 'acoustic', 'ambient', 'pop']), [
      'pop',
      'jazz',
      'acoustic',
      'ambient',
      'zen',
    ]);
  });
}
