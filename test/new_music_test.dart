import 'package:flutter_test/flutter_test.dart';
import 'package:kolekcja_muzyki/models/album.dart';
import 'package:kolekcja_muzyki/services/new_music.dart';

void main() {
  Track t(String path, {String title = 'x', int d = 200}) =>
      Track(title: title, filePath: path, durationSeconds: d);
  Album al(List<Track> tracks) =>
      Album(id: 'a', artist: 'A', title: 'T', tracks: tracks);
  DeviceSong s(String path, int album, {String title = 'x', int d = 200}) =>
      DeviceSong(path: path, title: title, albumId: album, durationSeconds: d);

  test('tylko nowe pliki, liczone na album', () {
    final diff = MusicDiff.compare([
      al([t('/storage/emulated/0/mp3/A/01.mp3'), t('/sdcard/mp3/A/02.mp3')]),
    ], [
      s('/storage/emulated/0/mp3/A/01.mp3', 1),
      s('/storage/emulated/0/mp3/A/02.MP3', 1),
      s('/storage/emulated/0/mp3/A/03.mp3', 1),
      s('/storage/emulated/0/mp3/B/01.mp3', 2),
    ]);
    expect(diff.newByAlbum, {1: 1, 2: 1});
    expect(diff.newTracks, 2);
    expect(diff.moved, isEmpty);
  });

  test('przeniesiony plik nie jest nowoscia', () {
    final gone = t('/sdcard/Music/Golden Life - Zycie.mp3', title: 'Zycie');
    final diff = MusicDiff.compare([
      al([gone])
    ], [
      s('/storage/6535-6231/mp3/Golden Life - Zycie.mp3', 5,
          title: 'Zycie', d: 201),
    ]);
    expect(diff.newByAlbum, isEmpty);
    expect(diff.moved, {gone: '/storage/6535-6231/mp3/Golden Life - Zycie.mp3'});
  });

  test('sama nazwa pliku nie wystarcza', () {
    final diff = MusicDiff.compare([
      al([t('/sdcard/A/01.mp3', title: 'Inny'), t('/sdcard/C/02.mp3', d: 100)])
    ], [
      s('/sdcard/B/01.mp3', 5),
      s('/sdcard/D/02.mp3', 5),
    ]);
    expect(diff.newByAlbum, {5: 2});
    expect(diff.moved, isEmpty);
  });

  test('pusta kolekcja — wszystko nowe', () {
    expect(MusicDiff.compare([], [s('/a/1.mp3', 1)]).newByAlbum, {1: 1});
  });
}
