import 'package:flutter_test/flutter_test.dart';
import 'package:kolekcja_muzyki/services/cover_series.dart';

void main() {
  SeriesTitle p(String s) => SeriesTitle.parse(s);
  final years = [for (var y = 1982; y <= 2006; y++) y];
  final mb = p('25 lat listy przebojów Trójki: 1987');

  test('rozdziela nazwe serii i czesc', () {
    expect(mb.base, '25 lat listy przebojow trojki');
    expect(mb.year, 1987);
    for (final t in [
      '25 lat przebojów trójki 6',
      '25 lat przebojów trójki CD 06',
      '25 lat przebojów trójki (cz. 6)',
      '25 lat przebojów trójki 1982-2006 CD6',
      '06 - 25 lat przebojów trójki',
    ]) {
      expect(p(t).number, 6, reason: t);
      expect(p(t).year, null, reason: t);
      expect(p(t).base, '25 lat przebojow trojki', reason: t);
    }
    expect(p('25 lat przebojów trójki').hasPart, false);
    expect(p('Bravo Hits vol. 12').number, 12);
    expect(p('2007 - 25 lat przebojów trójki 1987').year, 1987);
  });

  test('sama liczba to tytul, nie czesc serii', () {
    expect(p('1999').hasPart, false);
    expect(p('21').hasPart, false);
    expect(p('1999').base, '1999');
  });

  test('rozpoznaje serie mimo brakujacego slowa, ale nie inna liczbe', () {
    expect(p('25 lat przebojow trojki 1987').sameSeries(mb), true);
    expect(p('30 lat listy przebojów trójki 1987').sameSeries(mb), false);
    expect(p('Moje piosenki 1987').sameSeries(mb), false);
  });

  test('porownuje czesci', () {
    expect(p('25 lat przebojów trójki 1987').compare(mb), PartMatch.same);
    expect(p('25 lat przebojów trójki 1988').compare(mb), PartMatch.different);
    expect(p('25 lat przebojów trójki 6').compare(mb), PartMatch.unknown);
  });

  test('numer plyty zamienia na rok', () {
    ({int year, bool certain})? y(String t, List<int> ys) =>
        p(t).yearForNumber(ys);
    expect(y('25 lat przebojów trójki 25', years), (year: 2006, certain: true));
    expect(y('25 lat przebojów trójki CD 1', years),
        (year: 1982, certain: true));
    // Niepelna seria — numeracja moze byc przesunieta.
    expect(y('25 lat przebojów trójki CD 1', years.sublist(3)),
        (year: 1985, certain: false));
    // Dziura w serii albo numer spoza zakresu.
    expect(y('Lista przebojów 4', [1982, 1983, 1984, 1986, 1987]), null);
    expect(y('25 lat przebojów trójki 26', years), null);
  });
}
