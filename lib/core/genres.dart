/// The genres of the library, version 1 (task 3.1): the ids a clip's `genre`
/// in `manifest.json` uses, in the order the app lists them. Nature sounds
/// are a genre too.
const libraryGenres = <String>[
  'pop',
  'rock',
  'hip-hop',
  'electronic',
  'lo-fi',
  'classical',
  'jazz',
  'acoustic',
  'nature',
];

/// [genres] with the known ones first, in the order of [libraryGenres], then
/// any other by name.
List<String> sortGenres(Iterable<String> genres) => [...genres]
  ..sort((a, b) {
    final ia = libraryGenres.indexOf(a);
    final ib = libraryGenres.indexOf(b);
    if (ia >= 0 && ib >= 0) return ia.compareTo(ib);
    if (ia >= 0) return -1;
    if (ib >= 0) return 1;
    return a.compareTo(b);
  });
