/// Porownanie muzyki z telefonu z kolekcja: co jest nowe, a co tylko zmienilo
/// miejsce (przeniesione na karte, usunieta druga kopia).
library;

import '../models/album.dart';

/// Plik audio widziany przez telefon.
class DeviceSong {
  const DeviceSong({
    required this.path,
    required this.title,
    required this.albumId,
    this.durationSeconds = 0,
  });

  final String path;
  final String title;
  final int? albumId;
  final int durationSeconds;
}

/// Sciezka do porownan; null, gdy utwor nie ma pliku.
String? normalizePath(String? path) {
  if (path == null || path.trim().isEmpty) return null;
  return path
      .toLowerCase()
      .replaceAll('\\', '/')
      .trim()
      .replaceFirst(RegExp(r'^/sdcard/'), '/storage/emulated/0/');
}

class MusicDiff {
  const MusicDiff({required this.newByAlbum, required this.moved});

  /// Album z telefonu (id) -> liczba plikow, ktorych nie ma w kolekcji.
  final Map<int, int> newByAlbum;

  /// Utwory z kolekcji, ktorych plik zniknal, a taki sam lezy gdzie indziej.
  final Map<Track, String> moved;

  int get newTracks => newByAlbum.values.fold(0, (a, b) => a + b);

  static MusicDiff compare(
      Iterable<Album> collection, Iterable<DeviceSong> songs) {
    final onDevice = <String, DeviceSong>{
      for (final s in songs)
        if (normalizePath(s.path) != null) normalizePath(s.path)!: s,
    };
    final byName = <String, List<DeviceSong>>{};
    for (final s in onDevice.values) {
      byName.putIfAbsent(_fileKey(s.path), () => []).add(s);
    }

    final known = <String>{};
    final missing = <Track>[];
    for (final album in collection) {
      for (final t in album.tracks) {
        final p = normalizePath(t.filePath);
        if (p == null) continue;
        known.add(p);
        if (!onDevice.containsKey(p)) missing.add(t);
      }
    }

    final moved = <Track, String>{};
    for (final t in missing) {
      final same = (byName[_fileKey(t.filePath!)] ?? const <DeviceSong>[])
          .where((s) => _sameSong(t, s))
          .toList();
      if (same.isEmpty) continue;
      // Najpierw plik, ktorego kolekcja jeszcze nie zna.
      final pick = same.firstWhere(
          (s) => !known.contains(normalizePath(s.path)),
          orElse: () => same.first);
      moved[t] = pick.path;
      known.add(normalizePath(pick.path)!);
    }

    final fresh = <int, int>{};
    onDevice.forEach((path, s) {
      final id = s.albumId;
      if (id != null && !known.contains(path)) {
        fresh[id] = (fresh[id] ?? 0) + 1;
      }
    });
    return MusicDiff(newByAlbum: fresh, moved: moved);
  }

  /// Ta sama nazwa pliku to za malo ("01.mp3") — musi sie zgadzac tytul albo
  /// folder, a czas trwania, gdy jest znany, nie moze sie roznic.
  static bool _sameSong(Track t, DeviceSong s) {
    final a = t.durationSeconds ?? 0;
    final b = s.durationSeconds;
    final known = a > 0 && b > 0;
    if (known && (a - b).abs() > 2) return false;
    final sameFolder = _folder(t.filePath!) == _folder(s.path);
    final sameTitle =
        t.title.trim().toLowerCase() == s.title.trim().toLowerCase();
    return sameFolder || (known && sameTitle);
  }

  static List<String> _parts(String path) => normalizePath(path)!.split('/');

  static String _folder(String path) {
    final p = _parts(path);
    return p.length < 2 ? '' : p[p.length - 2];
  }

  /// Nazwa pliku bez dopisku kopii: "utwor (1).mp3" = "utwor.mp3".
  static String _fileKey(String path) =>
      _parts(path).last.replaceFirst(RegExp(r'\s*\(\d\)(?=\.\w+$)'), '');
}
