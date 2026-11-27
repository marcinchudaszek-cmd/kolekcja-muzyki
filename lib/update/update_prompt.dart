import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Jeden wpis listy „Co nowego”. [items] — teksty w językach aplikacji
/// (klucz: kod języka, np. 'pl'); brakujący język bierze 'pl'.
class ChangelogEntry {
  const ChangelogEntry({required this.version, required this.items});
  final String version;
  final Map<String, List<String>> items;

  List<String> itemsFor(String lang) => items[lang] ?? items['pl'] ?? const [];
}

/// Aktualizacje z Google Play (In-App Updates) + okienko „Co nowego” po aktualizacji.
///
/// Wstaw w `MaterialApp.builder` (owija Navigator) i podaj ten sam [navigatorKey],
/// co w `MaterialApp.navigatorKey`. Sprawdza Play ~2,5 s po starcie i przy powrocie
/// do aplikacji; działa tylko w instalacji ze Sklepu Play — inaczej błędy po cichu.
class UpdatePrompt extends StatefulWidget {
  const UpdatePrompt({
    super.key,
    required this.child,
    required this.navigatorKey,
    required this.appName,
    required this.changelog,
    required this.accent,
    this.lang = 'pl',
    this.onAccent = Colors.white,
    this.prefsPrefix = 'update',
    this.isExistingUser,
    this.bottomOffset = 88,
  });

  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;
  final String appName;
  final List<ChangelogEntry> changelog;
  final Color accent;
  final Color onAccent;
  final String lang;
  final String prefsPrefix;

  /// Odstęp banera od dołu ekranu (nad paskiem nawigacji / odtwarzaczem).
  final double bottomOffset;

  /// Czy to dotychczasowy użytkownik (aktualizacja sprzed „Co nowego”), a nie nowa
  /// instalacja. Domyślnie: w preferencjach są już jakieś inne zapisane dane.
  final bool Function(SharedPreferences prefs)? isExistingUser;

  @override
  State<UpdatePrompt> createState() => _UpdatePromptState();
}

enum _Offer { none, available, downloading, ready }

class _UpdatePromptState extends State<UpdatePrompt> with WidgetsBindingObserver {
  static const _snoozeDuration = Duration(days: 2);

  _Offer _offer = _Offer.none;
  bool _flexible = true;
  int? _code;
  Timer? _startTimer;
  StreamSubscription<InstallStatus>? _installSub;
  bool _checking = false;

  bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  String get _snoozeKey => '${widget.prefsPrefix}.snooze';
  String get _seenKey => '${widget.prefsPrefix}.lastSeenVersion';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_whatsNew());
    if (_android) {
      _installSub = InAppUpdate.installUpdateListener.listen(_onInstallStatus, onError: (_) {});
      _startTimer = Timer(const Duration(milliseconds: 2500), _check);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _startTimer?.cancel();
    _installSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _android) _check();
  }

  // ───────────── Google Play ─────────────

  Future<void> _check() async {
    if (_checking || _offer == _Offer.downloading) return;
    _checking = true;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (!mounted) return;
      if (info.installStatus == InstallStatus.downloaded) {
        setState(() => _offer = _Offer.ready);
        return;
      }
      if (info.updateAvailability == UpdateAvailability.updateAvailable &&
          _offer == _Offer.none &&
          !await _snoozed(info.availableVersionCode)) {
        if (!mounted) return;
        setState(() {
          _offer = _Offer.available;
          _code = info.availableVersionCode;
          _flexible = info.flexibleUpdateAllowed || !info.immediateUpdateAllowed;
        });
      }
    } catch (_) {
      // Instalacja spoza Sklepu Play albo brak sieci — po cichu.
    } finally {
      _checking = false;
    }
  }

  void _onInstallStatus(InstallStatus s) {
    if (!mounted) return;
    switch (s) {
      case InstallStatus.downloaded:
        setState(() => _offer = _Offer.ready);
      case InstallStatus.pending:
      case InstallStatus.downloading:
        setState(() => _offer = _Offer.downloading);
      case InstallStatus.failed:
      case InstallStatus.canceled:
        setState(() => _offer = _Offer.none);
      default:
        break;
    }
  }

  Future<void> _startUpdate() async {
    try {
      if (_flexible) {
        setState(() => _offer = _Offer.downloading);
        final r = await InAppUpdate.startFlexibleUpdate();
        if (!mounted) return;
        if (r == AppUpdateResult.success) {
          setState(() => _offer = _Offer.ready);
        } else {
          setState(() => _offer = _Offer.none);
        }
      } else {
        setState(() => _offer = _Offer.none);
        await InAppUpdate.performImmediateUpdate();
      }
    } catch (_) {
      if (mounted) setState(() => _offer = _Offer.none);
    }
  }

  Future<void> _restart() async {
    try {
      await InAppUpdate.completeFlexibleUpdate();
    } catch (_) {
      if (mounted) setState(() => _offer = _Offer.none);
    }
  }

  Future<bool> _snoozed(int? code) async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_snoozeKey);
      if (raw == null) return false;
      final parts = raw.split('|');
      return parts.length == 2 &&
          parts[0] == '${code ?? ''}' &&
          (int.tryParse(parts[1]) ?? 0) > DateTime.now().millisecondsSinceEpoch;
    } catch (_) {
      return false;
    }
  }

  Future<void> _later() async {
    final code = _code;
    setState(() => _offer = _Offer.none);
    try {
      final p = await SharedPreferences.getInstance();
      final until = DateTime.now().add(_snoozeDuration).millisecondsSinceEpoch;
      await p.setString(_snoozeKey, '${code ?? ''}|$until');
    } catch (_) {}
  }

  // ───────────── Co nowego ─────────────

  static int _cmp(String a, String b) {
    final pa = a.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final pb = b.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    for (var i = 0; i < 3; i++) {
      final d = (i < pa.length ? pa[i] : 0) - (i < pb.length ? pb[i] : 0);
      if (d != 0) return d;
    }
    return 0;
  }

  /// Wersja z systemu; gdy wtyczka niedostępna (np. web) — pierwszy wpis listy zmian.
  Future<String> _currentVersion() async {
    try {
      final v = (await PackageInfo.fromPlatform()).version;
      if (v.isNotEmpty) return v;
    } catch (_) {}
    return widget.changelog.isEmpty ? '' : widget.changelog.first.version;
  }

  Future<void> _whatsNew() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = await _currentVersion();
      final seen = prefs.getString(_seenKey);
      if (seen == current) return;
      final existing = widget.isExistingUser?.call(prefs) ??
          prefs.getKeys().any((k) => !k.startsWith('${widget.prefsPrefix}.'));
      await prefs.setString(_seenKey, current);
      if (seen == null && !existing) return; // nowa instalacja — tylko zapamiętaj wersję
      final upTo = widget.changelog.where((e) => _cmp(e.version, current) <= 0);
      final entries = (seen == null
              ? upTo.take(2) // aktualizacja sprzed „Co nowego”: dwa ostatnie wydania
              : upTo.where((e) => _cmp(e.version, seen) > 0).take(4))
          .toList();
      if (entries.isEmpty) return;
      // Poczekaj, aż Navigator i ekran startowy będą gotowe.
      await Future<void>.delayed(const Duration(milliseconds: 800));
      final ctx = widget.navigatorKey.currentContext;
      if (!mounted || ctx == null || !ctx.mounted) return;
      await showDialog<void>(
        context: ctx,
        builder: (c) => _WhatsNewDialog(
          appName: widget.appName,
          version: current,
          entries: entries,
          lang: widget.lang,
          accent: widget.accent,
          onAccent: widget.onAccent,
        ),
      );
    } catch (_) {
      // Brak preferencji — bez okienka.
    }
  }

  // ───────────── Wygląd ─────────────

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_offer != _Offer.none)
          Positioned(
            left: 12,
            right: 12,
            bottom: MediaQuery.of(context).padding.bottom + widget.bottomOffset,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: _banner(context),
              ),
            ),
          ),
      ],
    );
  }

  Widget _banner(BuildContext context) {
    final t = _T(widget.lang);
    final (String title, String sub, IconData icon) = switch (_offer) {
      _Offer.available => (t.available, t.availableSub, Icons.system_update),
      _Offer.downloading => (t.downloading, t.downloadingSub, Icons.downloading),
      _ => (t.ready, t.readySub, Icons.restart_alt),
    };
    final button = TextButton.styleFrom(
      backgroundColor: widget.accent,
      foregroundColor: widget.onAccent,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      minimumSize: const Size(0, 36),
      shape: const StadiumBorder(),
      textStyle: const TextStyle(fontWeight: FontWeight.w600),
    );
    return Material(
      color: const Color(0xF2202230),
      elevation: 8,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: widget.accent,
              child: _offer == _Offer.downloading
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: widget.onAccent),
                    )
                  : Icon(icon, size: 19, color: widget.onAccent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14)),
                  const SizedBox(height: 2),
                  Text(sub, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
            ),
            if (_offer == _Offer.available) ...[
              const SizedBox(width: 8),
              TextButton(style: button, onPressed: _startUpdate, child: Text(t.update)),
              // Bez tooltipa: baner leży nad Navigatorem, gdzie nie ma Overlay.
              Semantics(
                button: true,
                label: t.later,
                child: IconButton(
                  onPressed: _later,
                  icon: const Icon(Icons.close, size: 18, color: Colors.white70),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
            if (_offer == _Offer.ready) ...[
              const SizedBox(width: 8),
              TextButton(style: button, onPressed: _restart, child: Text(t.restart)),
              const SizedBox(width: 4),
            ],
          ],
        ),
      ),
    );
  }
}

class _WhatsNewDialog extends StatelessWidget {
  const _WhatsNewDialog({
    required this.appName,
    required this.version,
    required this.entries,
    required this.lang,
    required this.accent,
    required this.onAccent,
  });

  final String appName;
  final String version;
  final List<ChangelogEntry> entries;
  final String lang;
  final Color accent;
  final Color onAccent;

  @override
  Widget build(BuildContext context) {
    final t = _T(lang);
    final theme = Theme.of(context);
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 440,
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.auto_awesome, color: accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.whatsNew(appName),
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                        Text('${t.version} $version', style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final e in entries) ...[
                        if (entries.length > 1)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text('${t.version.toUpperCase()} ${e.version}',
                                style: TextStyle(
                                    color: accent, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
                          ),
                        for (final it in e.itemsFor(lang))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('•  ', style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
                                Expanded(child: Text(it, style: theme.textTheme.bodyMedium)),
                              ],
                            ),
                          ),
                        const SizedBox(height: 6),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: onAccent,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(t.gotIt, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Teksty w trzech językach (pl / en / de).
class _T {
  _T(String lang) : _i = lang == 'en' ? 1 : (lang == 'de' ? 2 : 0);
  final int _i;
  String _p(String pl, String en, String de) => [pl, en, de][_i];

  String get available => _p('Dostępna nowa wersja', 'New version available', 'Neue Version verfügbar');
  String get availableSub =>
      _p('Zaktualizuj, żeby mieć nowości i poprawki', 'Update to get the latest features and fixes',
          'Aktualisiere für neue Funktionen und Korrekturen');
  String get update => _p('Aktualizuj', 'Update', 'Aktualisieren');
  String get later => _p('Później', 'Later', 'Später');
  String get downloading => _p('Pobieranie aktualizacji…', 'Downloading update…', 'Update wird geladen…');
  String get downloadingSub =>
      _p('Możesz dalej korzystać z aplikacji', 'You can keep using the app', 'Du kannst die App weiter nutzen');
  String get ready => _p('Aktualizacja pobrana', 'Update downloaded', 'Update geladen');
  String get readySub =>
      _p('Uruchom ponownie, żeby ją zainstalować', 'Restart to install it', 'Neu starten, um es zu installieren');
  String get restart => _p('Uruchom ponownie', 'Restart', 'Neu starten');
  String whatsNew(String app) => _p('Co nowego w $app', "What's new in $app", 'Neu in $app');
  String get version => _p('Wersja', 'Version', 'Version');
  String get gotIt => _p('Super, dzięki!', 'Got it, thanks!', 'Super, danke!');
}
