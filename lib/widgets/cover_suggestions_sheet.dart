import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../services/cover_service.dart';

/// Propozycje okladek z polem wyszukiwania. Zwraca (Navigator.pop) adres
/// wybranej okladki.
class CoverSuggestionsSheet extends StatefulWidget {
  const CoverSuggestionsSheet({
    super.key,
    required this.initialQuery,
    required this.loadInitial,
    this.search = CoverService.searchByPhrase,
  });

  final String initialQuery;
  final Future<List<CoverSuggestion>> Function() loadInitial;
  final Future<List<CoverSuggestion>> Function(String phrase) search;

  @override
  State<CoverSuggestionsSheet> createState() => _CoverSuggestionsSheetState();
}

class _CoverSuggestionsSheetState extends State<CoverSuggestionsSheet> {
  late final TextEditingController _query =
      TextEditingController(text: widget.initialQuery);
  List<CoverSuggestion> _items = const [];
  bool _loading = true;

  /// Numer ostatniego wyszukiwania — spozniony wynik starszego jest pomijany.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load(widget.loadInitial);
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _load(Future<List<CoverSuggestion>> Function() source) async {
    final request = ++_request;
    setState(() => _loading = true);
    final items = await source();
    if (!mounted || request != _request) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  void _search() {
    final phrase = _query.text.trim();
    if (phrase.isEmpty) return;
    FocusScope.of(context).unfocus();
    _load(() => widget.search(phrase));
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, scrollController) => Column(
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[600],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Text(
              l.chooseCover,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: _query,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                  labelText: l.coverSearchLabel,
                  helperText: l.coverSearchHint,
                  helperMaxLines: 2,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.search),
                    tooltip: l.coverSearchLabel,
                    onPressed: _search,
                  ),
                ),
              ),
            ),
            Expanded(child: _buildResults(l, scrollController)),
          ],
        ),
      ),
    );
  }

  Widget _buildResults(L l, ScrollController scrollController) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(l.loadingSuggestions),
          ],
        ),
      );
    }
    if (_items.isEmpty) return Center(child: Text(l.noSuggestions));
    return GridView.builder(
      controller: scrollController,
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.72,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: _items.length,
      itemBuilder: (_, index) => _buildTile(_items[index]),
    );
  }

  Widget _buildTile(CoverSuggestion s) {
    return GestureDetector(
      onTap: () => Navigator.pop(context, s.url),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Image.network(
                s.url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Center(
                  child: Icon(Icons.broken_image, size: 48),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Dwie linie — w seriach rok/numer stoi na koncu tytulu.
                  Text(
                    s.album,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    s.artist,
                    style: TextStyle(fontSize: 11, color: Colors.grey[400]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    s.source,
                    style: TextStyle(
                      fontSize: 10,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
