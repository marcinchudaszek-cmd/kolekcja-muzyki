import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';
import '../l10n/app_localizations.dart';
import '../models/album.dart';
import '../services/database_service.dart';
import '../services/new_music.dart';
import '../services/cover_service.dart';
import '../services/web_blob_stub.dart'
    if (dart.library.html) '../services/web_blob_html.dart';

class ScanFolderScreen extends StatefulWidget {
  const ScanFolderScreen({super.key});

  @override
  State<ScanFolderScreen> createState() => _ScanFolderScreenState();
}

class _ScanFolderScreenState extends State<ScanFolderScreen> {
  bool _isScanning = false;
  String? _status;
  List<Map<String, dynamic>> _foundAlbums = [];
  Set<int> _selectedIndexes = {};

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.scanFolderTitle),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                ElevatedButton.icon(
                  onPressed: _isScanning
                      ? null
                      : (kIsWeb ? _selectFilesWeb : _selectFolder),
                  icon: Icon(kIsWeb ? Icons.upload_file : Icons.folder_open),
                  label: Text(kIsWeb ? l.pickFromDisk : l.chooseFolder),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 50),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _status ?? (kIsWeb ? l.pickFromDiskSub : l.selectFolder),
                  textAlign: TextAlign.center,
                ),
                if (kIsWeb) ...[
                  const SizedBox(height: 4),
                  Text(
                    l.webSessionNote,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[500], fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          
          if (_isScanning)
            const LinearProgressIndicator(),
          
          if (_foundAlbums.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(l.foundAlbums(_foundAlbums.length)),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        if (_selectedIndexes.length == _foundAlbums.length) {
                          _selectedIndexes.clear();
                        } else {
                          _selectedIndexes = Set.from(List.generate(_foundAlbums.length, (i) => i));
                        }
                      });
                    },
                    child: Text(_selectedIndexes.length == _foundAlbums.length ? l.deselectAll : l.selectAll),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: _foundAlbums.length,
                itemBuilder: (context, index) {
                  final album = _foundAlbums[index];
                  final isSelected = _selectedIndexes.contains(index);
                  final trackCount = (album['tracks'] as List?)?.length ?? 0;
                  return CheckboxListTile(
                    value: isSelected,
                    onChanged: (val) {
                      setState(() {
                        if (val == true) {
                          _selectedIndexes.add(index);
                        } else {
                          _selectedIndexes.remove(index);
                        }
                      });
                    },
                    title: Text(album['title'] ?? l.unknownAlbum),
                    subtitle: Text('${album['artist'] ?? l.unknownArtist} - ${l.tracksCount(trackCount)}'),
                    secondary: const Icon(Icons.album),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: ElevatedButton.icon(
                onPressed: _selectedIndexes.isEmpty ? null : _importSelected,
                icon: const Icon(Icons.download),
                label: Text(l.importCount(_selectedIndexes.length)),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _selectFolder() async {
    final l = L.read(context);
    try {
      final result = await FilePicker.platform.getDirectoryPath();

      if (result == null) return;

      setState(() {
        _isScanning = true;
        _status = l.scanningFolder;
        _foundAlbums = [];
        _selectedIndexes = {};
      });

      await _scanDirectory(result);

    } catch (e) {
      setState(() {
        _isScanning = false;
        _status = l.errorGeneric(e);
      });
    }
  }

  /// Web: nie ma dostepu do folderow ani sciezek — user wybiera pliki,
  /// a odtwarzanie dziala przez blob URL (do zamkniecia karty).
  Future<void> _selectFilesWeb() async {
    final l = L.read(context);
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: ['mp3', 'flac', 'm4a', 'wav', 'ogg'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;

      final tracks = <Map<String, String>>[];
      final artists = <String>{};
      for (final f in result.files) {
        final bytes = f.bytes;
        if (bytes == null) continue;
        final url = createBlobUrl(bytes, 'audio/mpeg');
        final name = f.name.replaceAll(
            RegExp(r'\.(mp3|flac|m4a|wav|ogg)$', caseSensitive: false), '');
        final parts = name.split(' - ');
        if (parts.length >= 2) artists.add(parts[0].trim());
        tracks.add({'title': name, 'path': url});
      }
      if (tracks.isEmpty) return;

      tracks.sort((a, b) => a['title']!.compareTo(b['title']!));
      final artist =
          artists.length == 1 ? artists.first : l.variousArtists;

      setState(() {
        _foundAlbums = [
          {
            'artist': artist,
            'title': l.importFromDisk,
            'path': '',
            'tracks': tracks,
          }
        ];
        _selectedIndexes = {0};
        _status = l.foundAlbums(1);
      });
    } catch (e) {
      setState(() {
        _status = l.errorGeneric(e);
      });
    }
  }

  Future<void> _scanDirectory(String path) async {
    final l = L.read(context);
    final dir = Directory(path);
    final albums = <String, Map<String, dynamic>>{};
    
    try {
      await for (var entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          final ext = entity.path.toLowerCase();
          if (ext.endsWith('.mp3') || ext.endsWith('.flac') || ext.endsWith('.m4a') || ext.endsWith('.wav') || ext.endsWith('.ogg')) {
            final file = entity;
            final parentDir = file.parent.path;
            final parentName = file.parent.path.split(Platform.pathSeparator).last;
            
            if (!albums.containsKey(parentDir)) {
              final parts = parentName.split(' - ');
              String artist = l.unknownArtist;
              String title = parentName;
              
              if (parts.length >= 2) {
                artist = parts[0].trim();
                title = parts.sublist(1).join(' - ').trim();
              }
              
              albums[parentDir] = {
                'artist': artist,
                'title': title,
                'path': parentDir,
                'tracks': <Map<String, String>>[],
              };
            }
            
            final fileName = file.path.split(Platform.pathSeparator).last;
            final trackName = fileName.replaceAll(RegExp(r'\.(mp3|flac|m4a|wav|ogg)$', caseSensitive: false), '');
            
            (albums[parentDir]!['tracks'] as List).add({
              'title': trackName,
              'path': file.path,
            });
          }
        }
      }
      
      for (var album in albums.values) {
        (album['tracks'] as List).sort((a, b) => (a['title'] as String).compareTo(b['title'] as String));
      }
      
      setState(() {
        _isScanning = false;
        _foundAlbums = albums.values.toList();
        _selectedIndexes = Set.from(List.generate(_foundAlbums.length, (i) => i));
        if (_foundAlbums.isEmpty) {
          _status = l.noAlbumsInFolder;
        } else {
          _status = l.foundAlbums(_foundAlbums.length);
        }
      });

    } catch (e) {
      setState(() {
        _isScanning = false;
        _status = '${l.scanError}: $e';
      });
    }
  }

  Future<void> _importSelected() async {
    final l = L.read(context);
    final db = Provider.of<DatabaseService>(context, listen: false);

    setState(() {
      _isScanning = true;
      _status = l.importing;
    });
    
    int addedTracks = 0;
    int newAlbums = 0;
    int skippedTracks = 0;
    int done = 0;
    final total = _selectedIndexes.length;

    // Zbior sciezek juz w kolekcji — jeden raz, nie per plik.
    final existingPaths = db.allTrackPaths;

    for (var index in _selectedIndexes) {
      final albumData = _foundAlbums[index];
      final artist = albumData['artist'] as String;
      final title = albumData['title'] as String;

      // Odsiej pliki, ktore juz sa w kolekcji (gdziekolwiek).
      final tracks = <Track>[];
      for (final t in (albumData['tracks'] as List)) {
        final path = t['path'] as String;
        final key = normalizePath(path) ?? path;
        if (existingPaths.contains(key)) {
          skippedTracks++;
          continue;
        }
        existingPaths.add(key);
        tracks.add(Track(
          title: t['title'] as String,
          filePath: path,
          durationSeconds: 0,
          trackNumber: 0,
        ));
      }

      if (tracks.isNotEmpty) {
        final existingAlbum = db.findAlbumByName(artist, title);
        if (existingAlbum != null) {
          // Album juz jest — dopisz tylko nowe utwory.
          addedTracks += await db.addTracksToAlbum(existingAlbum, tracks);
        } else {
          String? coverUrl;
          try {
            coverUrl = await CoverService.fetchCover(artist, title,
                paths: [for (final t in tracks) t.filePath!],
                trackCount: tracks.length);
          } catch (_) {}

          final album = Album(
            id: 'folder_${DateTime.now().millisecondsSinceEpoch}_$index',
            artist: artist,
            title: title,
            genre: 'other',
            format: 'digital',
            rating: 3,
            tracks: tracks,
            coverUrl: coverUrl,
          );
          await db.addAlbum(album);
          newAlbums++;
          addedTracks += tracks.length;
        }
      }

      done++;
      setState(() {
        _status = '${l.importing} $done/$total';
      });
    }

    final summary = addedTracks > 0
        ? l.importSummary(addedTracks, newAlbums, skippedTracks)
        : l.nothingNew;

    setState(() {
      _isScanning = false;
      _status = summary;
      _foundAlbums = [];
      _selectedIndexes = {};
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(summary),
          backgroundColor: addedTracks > 0 ? Colors.green : Colors.orange,
        ),
      );
    }
  }
}
