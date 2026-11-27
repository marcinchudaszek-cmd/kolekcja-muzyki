import 'update/update_prompt.dart';

/// Lista nowości w okienku „Co nowego” po aktualizacji.
/// Przy każdym wydaniu dopisz wpis NA POCZĄTKU (wersja = kAppVersion / `version:` z pubspec.yaml).
const List<ChangelogEntry> kChangelog = [
  ChangelogEntry(version: '1.11.0', items: {
    'pl': [
      'Powiadomienie o nowej wersji — aktualizację pobierzesz prosto z aplikacji',
      'Okienko „Co nowego” po każdej aktualizacji',
    ],
    'en': [
      'New version notice — download the update right from the app',
      '"What\'s new" window after every update',
    ],
    'de': [
      'Hinweis auf neue Versionen — Update direkt in der App laden',
      'Fenster „Neu in der App“ nach jedem Update',
    ],
  }),
];
