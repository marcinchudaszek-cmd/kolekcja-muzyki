import 'update/update_prompt.dart';

/// Lista nowości w okienku „Co nowego” po aktualizacji.
/// Przy każdym wydaniu dopisz wpis NA POCZĄTKU (wersja = kAppVersion / `version:` z pubspec.yaml).
const List<ChangelogEntry> kChangelog = [
  ChangelogEntry(version: '1.13.0', items: {
    'pl': [
      'Skanowanie muzyki pokazuje tylko to, czego nie ma jeszcze w kolekcji — nowe albumy i nowe utwory',
      'Przełącznik „Pokaż też już dodane”, gdy chcesz zobaczyć wszystko',
      'Utwory przeniesione w inne miejsce telefonu albo na kartę odnajdują się przy skanowaniu',
    ],
    'en': [
      'Music scan shows only what is not in your collection yet — new albums and new tracks',
      '"Show already added too" switch when you want to see everything',
      'Tracks moved elsewhere on the phone or to the card are found again when scanning',
    ],
    'de': [
      'Der Musik-Scan zeigt nur, was noch nicht in der Sammlung ist — neue Alben und Titel',
      'Schalter „Auch bereits hinzugefügte zeigen“ für die komplette Liste',
      'Verschobene Titel (z. B. auf die Speicherkarte) werden beim Scannen wiedergefunden',
    ],
  }),
  ChangelogEntry(version: '1.12.1', items: {
    'pl': [
      'Okładki serii działają także wtedy, gdy nazwa serii jest wpisana jako wykonawca',
      'Brakujący rok płyty aplikacja odczytuje z nazwy folderu, a literówki w tytule już nie przeszkadzają',
      'Gdy okładki nie ma, od razu możesz otworzyć propozycje',
    ],
    'en': [
      'Series covers now work when the series name is entered as the artist',
      'A missing year is read from the folder name, and typos in titles are tolerated',
      'When no cover is found, you can open suggestions right away',
    ],
    'de': [
      'Reihen-Cover funktionieren auch, wenn der Reihenname als Interpret eingetragen ist',
      'Ein fehlendes Jahr wird aus dem Ordnernamen gelesen, Tippfehler im Titel stören nicht mehr',
      'Wird kein Cover gefunden, lassen sich die Vorschläge direkt öffnen',
    ],
  }),
  ChangelogEntry(version: '1.12.0', items: {
    'pl': [
      'Okładki składanek i serii płytowych, np. „25 lat Listy Przebojów Trójki” — każda płyta dostaje własną',
      'Nowe źródło okładek: MusicBrainz, także dla starszych polskich wydań',
      'Pole wyszukiwania w propozycjach okładek — wpisz własną nazwę',
    ],
    'en': [
      'Covers for compilations and CD series — every volume gets its own',
      'New cover source: MusicBrainz, including older releases',
      'Search field in cover suggestions — type any title you like',
    ],
    'de': [
      'Cover für Sampler und CD-Reihen — jede Ausgabe bekommt ihr eigenes',
      'Neue Cover-Quelle: MusicBrainz, auch für ältere Veröffentlichungen',
      'Suchfeld in den Cover-Vorschlägen — eigenen Titel eingeben',
    ],
  }),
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
