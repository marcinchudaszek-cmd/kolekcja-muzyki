import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kolekcja_muzyki/services/cover_service.dart';
import 'package:kolekcja_muzyki/l10n/app_localizations.dart';
import 'package:kolekcja_muzyki/widgets/cover_suggestions_sheet.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('puste propozycje, wpisana fraza, wybor okladki', (tester) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? picked;
    String? searched;
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => LocaleProvider(),
      child: MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => picked = await showModalBottomSheet<String>(
              context: context,
              isScrollControlled: true,
              builder: (_) => CoverSuggestionsSheet(
                initialQuery: 'Trójka',
                loadInitial: () async => const [],
                search: (q) async {
                  searched = q;
                  return [
                    CoverSuggestion(
                        url: 'https://example.com/a.jpg',
                        artist: 'Various Artists',
                        album: 'Seria 1987',
                        source: 'MusicBrainz'),
                  ];
                },
              ),
            ),
            child: const Text('otworz'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('otworz'));
    await tester.pumpAndSettle();
    expect(find.text('Seria 1987'), findsNothing);

    await tester.enterText(find.byType(TextField), 'Seria 1987 ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(searched, 'Seria 1987');

    await tester.tap(find.text('MusicBrainz'));
    await tester.pumpAndSettle();
    expect(picked, 'https://example.com/a.jpg');
  });
}
