/// Rozpoznawanie serii plytowych: "25 lat Listy Przebojow Trojki: 1987",
/// "Bravo Hits vol. 12", "Przeboje CD 3". Nazwa serii i oznaczenie czesci
/// sa rozdzielane, zeby kazda plyta dostala wlasna okladke.
library;

import 'dart:math';

const _diacritics = <String, String>{
  'ą': 'a', 'ć': 'c', 'ę': 'e', 'ł': 'l', 'ń': 'n', 'ó': 'o',
  'ś': 's', 'ź': 'z', 'ż': 'z',
  'ä': 'a', 'ö': 'o', 'ü': 'u', 'ß': 'ss',
  'á': 'a', 'é': 'e', 'í': 'i', 'ú': 'u', 'à': 'a', 'è': 'e',
  'ì': 'i', 'ò': 'o', 'ù': 'u', 'â': 'a', 'ê': 'e', 'î': 'i',
  'ô': 'o', 'û': 'u', 'ç': 'c', 'ñ': 'n', 'ø': 'o', 'å': 'a',
};

/// Male litery bez znakow diakrytycznych.
String foldText(String s) {
  final buf = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    buf.write(_diacritics[ch] ?? ch);
  }
  return buf.toString();
}

enum PartMatch {
  /// Ta sama czesc serii.
  same,

  /// Inna czesc serii — na pewno nie ta okladka.
  different,

  /// Nie da sie porownac (np. brak numeru po jednej ze stron).
  unknown,
}

/// Tytul rozlozony na nazwe serii i czesc (numer i/lub rok).
class SeriesTitle {
  const SeriesTitle(this.base, {this.number, this.isDisc = false, this.year});

  final String base;
  final int? number;

  /// Numer pochodzi z "CD 2" / "plyta 2" — moze to byc tez druga plyta
  /// jednego albumu, a nie czesc serii.
  final bool isDisc;
  final int? year;

  bool get hasPart => number != null || year != null;

  static final _range =
      RegExp(r'\b(19|20)\d\d\s*[-–—]\s*(19|20)\d\d\b');
  static final _dotted = RegExp(r'\w\s?\.(?=\w)');
  static final _marker = RegExp(
      r'\b(cd|disc|disk|dysk|plyta|volume|vol|czesc|cz|part|pt|teil|tom|nr)'
      r'[\s._:#-]*0*(\d{1,3})\b');
  static final _year = RegExp(r'\b(19[5-9]\d|20\d\d)\b');
  static final _trailing = RegExp(r'[\s._:#(\[-]0*(\d{1,3})\s*[)\]]?\s*$');
  static final _leading = RegExp(r'^\s*0*(\d{1,3})\s*[-–_.)]\s*(?=\D)');
  static const _discWords = {'cd', 'disc', 'disk', 'dysk', 'plyta'};

  factory SeriesTitle.parse(String title) {
    // Zakres "1982-2006" opisuje cala serie, nie konkretna plyte.
    var s = foldText(title).replaceAll('_', ' ').replaceAll(_range, ' ');
    // "25.Lat.Listy.Przebojow-1998" — kropki zamiast spacji, a nie "25." jako
    // numer plyty.
    if (_dotted.allMatches(s).length >= 3) s = s.replaceAll('.', ' ');
    int? number;
    int? year;
    var isDisc = false;

    String cut(String text, Match m) =>
        text.replaceRange(m.start, m.end, ' ');

    final marker = _marker.firstMatch(s);
    if (marker != null) {
      number = int.parse(marker.group(2)!);
      isDisc = _discWords.contains(marker.group(1));
      s = cut(s, marker);
    }
    // Przy dwoch latach ("2007 - Seria 1987") czesc oznacza ostatni.
    final years = _year.allMatches(s).toList();
    if (years.isNotEmpty) {
      year = int.parse(years.last.group(0)!);
      s = s.replaceAll(_year, ' ');
    }
    if (number == null) {
      final m = _trailing.firstMatch(s.trimRight()) ?? _leading.firstMatch(s);
      if (m != null) {
        number = int.parse(m.group(1)!);
        s = cut(s, m);
      }
    }

    final base = s
        .replaceAll(RegExp(r'\(.*?\)'), ' ')
        .replaceAll(RegExp(r'\[.*?\]'), ' ')
        .replaceAll(RegExp(r'[^\w\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    // Tytul zlozony z samej liczby ("1999", "21") to nie czesc serii.
    if (base.isEmpty) return SeriesTitle(foldText(title).trim());
    return SeriesTitle(base, number: number, isDisc: isDisc, year: year);
  }

  PartMatch compare(SeriesTitle other) {
    if (year != null && other.year != null) {
      return year == other.year ? PartMatch.same : PartMatch.different;
    }
    if (number != null && other.number != null) {
      return number == other.number ? PartMatch.same : PartMatch.different;
    }
    return PartMatch.unknown;
  }

  static Set<String> _words(String s) =>
      s.split(' ').where((w) => w.isNotEmpty).toSet();

  static final _digits = RegExp(r'^\d+$');

  /// Ta sama seria: prawie te same slowa ("25 lat przebojow trojki" =
  /// "25 lat listy przebojow trojki") i identyczne liczby — "25 lat" i
  /// "30 lat" to dwie rozne serie.
  bool sameSeries(SeriesTitle other) {
    if (base == other.base) return true;
    final a = _words(base);
    final b = _words(other.base);
    final na = a.where(_digits.hasMatch).toSet();
    final nb = b.where(_digits.hasMatch).toSet();
    if (na.length != nb.length || !na.containsAll(nb)) return false;
    final common =
        a.where((w) => b.contains(w) || b.any((x) => _typo(w, x))).length;
    return common >= 3 && 2 * common / (a.length + b.length) >= 0.85;
  }

  /// To samo slowo z literowka albo uciete: "przebow" = "przebojow".
  static bool _typo(String a, String b) {
    final shorter = min(a.length, b.length);
    if (shorter < 5 || _digits.hasMatch(a) || _digits.hasMatch(b)) return false;
    final limit = shorter >= 7 ? 2 : 1;
    if ((a.length - b.length).abs() > limit) return false;
    var prev = [for (var j = 0; j <= b.length; j++) j];
    for (var i = 1; i <= a.length; i++) {
      final row = [i];
      for (var j = 1; j <= b.length; j++) {
        row.add(min(min(row[j - 1], prev[j]) + 1,
            prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)));
      }
      prev = row;
    }
    return prev.last <= limit;
  }

  static const _seriesWords = {
    'lat', 'lata', 'lista', 'listy', 'przeboje', 'przebojow', 'przeboj',
    'hit', 'hits', 'hity', 'hitow', 'skladanka', 'skladanki', 'ballady',
    'various',
  };

  bool get _hasSeriesWord => _words(base).any(_seriesWords.contains);

  /// Pole wykonawcy powtarza nazwe skladanki ("25 lat listy przebojow
  /// Trojki" w obu polach) — to nie jest wykonawca. Zespol z plyta
  /// zatytulowana tak jak on nie ma w nazwie slow typu "przeboje".
  static bool artistIsSeries(String artist, String album) {
    if (artist.trim().isEmpty) return false;
    final a = SeriesTitle.parse(artist);
    return a._hasSeriesWord && a.sameSeries(SeriesTitle.parse(album));
  }

  /// Tytul wyglada na serie skladanek ("25 lat listy przebojow..."), nawet
  /// gdy jako wykonawca wpisany jest ktos z jednego z utworow.
  bool get looksLikeSeries {
    final w = _words(base);
    return w.length >= 4 && _hasSeriesWord && w.any(_digits.hasMatch);
  }

  /// Rok plyty z nazw folderow, w ktorych leza jej utwory — tylko gdy
  /// wszystkie wskazuja ten sam (w jednym albumie moga byc zlepione rozne
  /// plyty serii).
  int? yearFromPaths(Iterable<String> paths) {
    final mine = _words(base);
    if (mine.length < 3) return null;
    final years = <int>{};
    for (final path in paths) {
      final dirs = path.replaceAll('\\', '/').split('/');
      int? year;
      // Od najglebszego folderu; ostatni czlon to nazwa pliku.
      for (final dir in dirs.take(dirs.length - 1).toList().reversed) {
        final d = SeriesTitle.parse(dir);
        final theirs = _words(d.base);
        if (d.year != null &&
            mine.every((w) =>
                theirs.contains(w) || theirs.any((x) => _typo(w, x)))) {
          year = d.year;
          break;
        }
      }
      if (year == null) return null;
      years.add(year);
    }
    return years.length == 1 ? years.first : null;
  }

  /// Nazwa na tyle charakterystyczna, ze wystarcza bez wykonawcy.
  bool get isDistinctive => _words(base).length >= 3;

  /// Zamienia numer plyty na rok, gdy czesci serii sa oznaczone kolejnymi
  /// latami: plyta 6 z serii 1982–2006 to rok 1987. [certain], gdy komplet
  /// potwierdza liczba w nazwie ("25 lat..." i dokladnie 25 plyt) — inaczej
  /// moze brakowac poczatku serii i numeracja bylaby przesunieta.
  ({int year, bool certain})? yearForNumber(Iterable<int> seriesYears) {
    final n = number;
    if (n == null || year != null) return null;
    final sorted = seriesYears.toSet().toList()..sort();
    if (sorted.length < 3 || n < 1 || n > sorted.length) return null;
    if (sorted.last - sorted.first != sorted.length - 1) return null;
    return (
      year: sorted[n - 1],
      certain: _words(base).contains('${sorted.length}'),
    );
  }
}
