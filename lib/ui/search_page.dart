import 'dart:async';
import 'package:flutter/material.dart';
import '../data/banidb_models.dart';
import '../data/banidb_sql.dart';

import 'shabad_page.dart';

class SearchPage extends StatefulWidget {
  final SqliteBaniDBRepo repo;
  const SearchPage({super.key, required this.repo});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _controller = TextEditingController();
  Timer? _debounce;

  bool _loading = false;
  String? _error;
  List<SearchHit> _results = const [];

  // Pick a default search type. You can later add a dropdown.
  SearchType _searchType = SearchType.gurmukhiWord;
  SourceId _source = SourceId.all;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onQueryChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.removeListener(_onQueryChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), () {
      _runSearch(_controller.text);
    });
  }

  Future<void> _runSearch(String q) async {
    final query = q.trim();
    if (query.isEmpty) {
      setState(() {
        _results = const [];
        _error = null;
        _loading = false;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final hits = await widget.repo.search(
        SearchRequest(
          query: query,
          type: _searchType,
          source: _source,
          limit: 50,
        ),
      );

      if (!mounted) return;
      setState(() {
        _results = hits;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Search Gurbani')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _controller,
              decoration: InputDecoration(
                hintText: _hintForType(_searchType),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _controller.clear();
                          setState(() => _results = const []);
                        },
                      ),
                border: const OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.search,
              onSubmitted: _runSearch,
            ),
          ),

          // Optional quick toggles (keep it basic but useful)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                DropdownButton<SearchType>(
                  value: _searchType,
                  items: const [
                    DropdownMenuItem(
                      value: SearchType.gurmukhiWord,
                      child: Text('Gurmukhi'),
                    ),
                    DropdownMenuItem(
                      value: SearchType.englishWord,
                      child: Text('English'),
                    ),
                    DropdownMenuItem(
                      value: SearchType.firstLetters,
                      child: Text('First letters'),
                    ),
                    DropdownMenuItem(
                      value: SearchType.mainLetters,
                      child: Text('Main letters'),
                    ),
                    DropdownMenuItem(value: SearchType.ang, child: Text('Ang')),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _searchType = v);
                    _runSearch(_controller.text);
                  },
                ),
                const SizedBox(width: 12),
                DropdownButton<SourceId>(
                  value: _source,
                  items: const [
                    DropdownMenuItem(value: SourceId.all, child: Text('All')),
                    DropdownMenuItem(value: SourceId.G, child: Text('SGGS')),
                    DropdownMenuItem(value: SourceId.D, child: Text('Dasam')),
                    DropdownMenuItem(value: SourceId.A, child: Text('Amrit')),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _source = v);
                    _runSearch(_controller.text);
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          if (_loading) const LinearProgressIndicator(minHeight: 2),

          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                _error!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),

          Expanded(
            child:
                _results.isEmpty &&
                    !_loading &&
                    _controller.text.trim().isNotEmpty
                ? const Center(child: Text('No results'))
                : ListView.separated(
                    itemCount: _results.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final hit = _results[i];
                      final line = hit.line;

                      final title = line.gurmukhiUni?.isNotEmpty == true
                          ? line.gurmukhiUni!
                          : line.gurmukhi;

                      final subtitleBits = <String>[
                        if (line.raagEnglish?.isNotEmpty == true)
                          line.raagEnglish!,
                        'Ang ${line.ang ?? '-'}',
                        'Line ${line.lineNo ?? '-'}',
                        if (line.writerEnglish?.isNotEmpty == true)
                          line.writerEnglish!,
                        if (line.sourceId.isNotEmpty) line.sourceId,
                      ];

                      return ListTile(
                        title: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          subtitleBits.join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ShabadPage(
                                repo: widget.repo,
                                shabadId: hit.shabadId,
                                highlightVerseId: line.verseId,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  String _hintForType(SearchType t) {
    switch (t) {
      case SearchType.gurmukhiWord:
        return 'Search Gurmukhi text…';
      case SearchType.englishWord:
        return 'Search English text…';
      case SearchType.firstLetters:
        return 'Type first letters (Gurmukhi)…';
      case SearchType.mainLetters:
        return 'Type main letters…';
      case SearchType.ang:
        return 'Enter Ang (page number)…';
      case SearchType.firstLettersAnywhere:
        return 'Type first letters (anywhere)…';
      case SearchType.englishFirstLetters:
        return 'Type English first letters…';
    }
  }
}

/// A tiny loader page so SearchPage stays simple.
/// Replace with a real ShabadPage if you want.
class _ShabadLoaderPage extends StatefulWidget {
  final SqliteBaniDBRepo repo;
  final int shabadId;
  final int? highlightVerseId;

  const _ShabadLoaderPage({
    required this.repo,
    required this.shabadId,
    required this.highlightVerseId,
  });

  @override
  State<_ShabadLoaderPage> createState() => _ShabadLoaderPageState();
}

class _ShabadLoaderPageState extends State<_ShabadLoaderPage> {
  late final Future<Shabad> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.repo.shabad(widget.shabadId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Shabad ${widget.shabadId}')),
      body: FutureBuilder<Shabad>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.all(12),
              child: Text('Error: ${snap.error}'),
            );
          }
          final shabad = snap.data!;
          return ListView.separated(
            itemCount: shabad.verses.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final v = shabad.verses[i];
              final isHighlight =
                  widget.highlightVerseId != null &&
                  v.verseId == widget.highlightVerseId;

              final text = v.gurmukhiUni?.isNotEmpty == true
                  ? v.gurmukhiUni!
                  : v.gurmukhi;

              return ListTile(
                tileColor: isHighlight
                    ? Theme.of(context).colorScheme.primary.withOpacity(0.08)
                    : null,
                title: Text(text),
                subtitle: v.english == null ? null : Text(v.english!),
              );
            },
          );
        },
      ),
    );
  }
}
