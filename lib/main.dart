import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:audio_service/audio_service.dart' as audio_service;
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';

import 'l10n/app_localizations.dart';
import 'models/album.dart';
import 'models/listening_history.dart';
import 'services/audio_service.dart';
import 'services/audio_player_handler.dart';
import 'services/database_service.dart';
import 'services/history_service.dart';
import 'services/backup_service.dart';
import 'screens/home_screen.dart';
import 'changelog.dart';
import 'update/update_prompt.dart';

final _navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicjalizacja Hive (lokalna baza danych)
  await Hive.initFlutter();
  Hive.registerAdapter(AlbumAdapter());
  Hive.registerAdapter(TrackAdapter());
  Hive.registerAdapter(ListeningRecordAdapter());
  await Hive.openBox<Album>('albums');
  await Hive.openBox<ListeningRecord>('listening_history');

  // Sesja medialna: ekran blokady, powiadomienie i Android Auto.
  // Box 'albums' jest juz otwarty, wiec drzewo przegladania ma dostep do
  // kolekcji od razu po starcie.
  final audioHandler = await audio_service.AudioService.init(
    builder: () => AudioPlayerHandler(),
    config: const audio_service.AudioServiceConfig(
      androidNotificationChannelId: 'com.beagleappsstudio.kolekcjamuzyki.audio',
      androidNotificationChannelName: 'Odtwarzanie',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
      // Android Auto: albumy jako siatka okladek, utwory jako lista.
      androidBrowsableRootExtras: {
        audio_service.AndroidContentStyle.supportedKey: true,
        audio_service.AndroidContentStyle.browsableHintKey:
            audio_service.AndroidContentStyle.gridItemHintValue,
        audio_service.AndroidContentStyle.playableHintKey:
            audio_service.AndroidContentStyle.listItemHintValue,
        // BEZ tego Android Auto nie udostepnia wyszukiwania — zamyka pole
        // po pierwszej literze, bo uznaje, ze aplikacja go nie obsluguje.
        // audio_service nie ustawia tego klucza samo; extras roota pochodza
        // w calosci stad (AudioService.onGetRoot -> getBrowsableRootExtras).
        'android.media.browse.SEARCH_SUPPORTED': true,
      },
    ),
  );

  // Wczytaj zapisany jezyk aplikacji.
  final localeProvider = LocaleProvider();
  await localeProvider.load();
  // Juz tutaj, nie dopiero w build(): przy starcie z Android Auto UI nie
  // powstaje, a drzewo w aucie i tak powinno byc w jezyku uzytkownika.
  applyAutoLabels(audioHandler, localeProvider.l);

  // Ustaw orientacje na portrait
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Ustaw kolor paska systemowego
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));

  runApp(MyApp(audioHandler: audioHandler, localeProvider: localeProvider));
}

/// Na szerokich ekranach (web/desktop) ogranicz aplikację do
/// wycentrowanej kolumny o proporcjach telefonu.
Widget _phoneFrame(BuildContext context, Widget? child) {
  final width = MediaQuery.of(context).size.width;
  if (width <= 600 || child == null) return child ?? const SizedBox();
  return ColoredBox(
    color: const Color(0xFF070710),
    child: Center(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              size: Size(480, MediaQuery.of(context).size.height),
            ),
            child: child,
          ),
        ),
      ),
    ),
  );
}

void applyAutoLabels(AudioPlayerHandler handler, L l) {
  handler
    ..randomAlbumLabel = l.randomTitle
    ..autoAlbumsLabel = l.autoAlbums
    ..autoArtistsLabel = l.autoArtists
    ..autoPlayRandomAlbumLabel = l.playRandomAlbum
    ..autoPlayRandomArtistLabel = l.playRandomArtist;
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    required this.audioHandler,
    required this.localeProvider,
  });

  final AudioPlayerHandler audioHandler;
  final LocaleProvider localeProvider;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: localeProvider),
        ChangeNotifierProvider(create: (_) => AudioService(audioHandler)),
        ChangeNotifierProvider(create: (_) => DatabaseService()),
        ChangeNotifierProvider(create: (_) => HistoryService()),
        ChangeNotifierProvider(create: (_) => BackupService()),
      ],
      child: Consumer<LocaleProvider>(
        builder: (context, localeProvider, _) {
        // Etykiety drzewa Android Auto musza znac aktualny jezyk.
        applyAutoLabels(audioHandler, localeProvider.l);
        return MaterialApp(
        title: 'Kolekcja Muzyki',
        navigatorKey: _navigatorKey,
        debugShowCheckedModeBanner: false,
        locale: localeProvider.locale,
        supportedLocales: AppLang.values.map((l) => l.locale),
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        // Aktualizacje z Play + „Co nowego”; w środku ramka telefonu na szerokich ekranach.
        builder: (context, child) => UpdatePrompt(
          navigatorKey: _navigatorKey,
          // „Co nowego w …” — w polskim z odmianą.
          appName: localeProvider.lang == AppLang.pl
              ? 'Kolekcji Muzyki'
              : localeProvider.l.appTitle,
          changelog: kChangelog,
          lang: localeProvider.lang.code,
          accent: const Color(0xFF4ade80),
          onAccent: Colors.black,
          prefsPrefix: 'kolekcja.update',
          bottomOffset: 156,
          // Dotychczasowy użytkownik = ma już albumy w kolekcji.
          isExistingUser: (_) => Hive.box<Album>('albums').isNotEmpty,
          child: _phoneFrame(context, child),
        ),
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          colorScheme: ColorScheme.dark(
            primary: const Color(0xFF4ade80),
            secondary: const Color(0xFF22d3ee),
            surface: const Color(0xFF1a1a2e),
            background: const Color(0xFF0f0f1a),
            error: const Color(0xFFef4444),
          ),
          scaffoldBackgroundColor: const Color(0xFF0f0f1a),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFF1a1a2e),
            elevation: 0,
          ),
          cardTheme: CardThemeData(
            color: const Color(0xFF1a1a2e),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          textTheme: GoogleFonts.interTextTheme(
            ThemeData.dark().textTheme,
          ),
          floatingActionButtonTheme: const FloatingActionButtonThemeData(
            backgroundColor: Color(0xFF4ade80),
            foregroundColor: Colors.black,
          ),
        ),
        home: const HomeScreen(),
      );
        },
      ),
    );
  }
}

