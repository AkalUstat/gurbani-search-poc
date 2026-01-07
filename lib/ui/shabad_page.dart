import 'package:flutter/material.dart';
import '../data/banidb_models.dart';
import '../data/banidb_wrapper.dart';

class ShabadPage extends StatefulWidget {
  final BaniDBWrapper repo;
  final int shabadId;
  final int? highlightVerseId;

  const ShabadPage({
    super.key,
    required this.repo,
    required this.shabadId,
    this.highlightVerseId,
  });

  @override
  State<ShabadPage> createState() => _ShabadPageState();
}

class _ShabadPageState extends State<ShabadPage> {
  late final Future<Shabad> _future;
  final ScrollController _controller = ScrollController();
  bool _didAutoScroll = false;

  @override
  void initState() {
    super.initState();
    _future = widget.repo.shabad(widget.shabadId);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
          if (shabad.verses.isEmpty) {
            return const Center(
              child: Text('No verses found for this shabad.'),
            );
          }

          // Auto-scroll to highlighted verse once (best-effort)
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_didAutoScroll) return;
            final target = widget.highlightVerseId;
            if (target == null) return;

            final idx = shabad.verses.indexWhere((v) => v.verseId == target);
            if (idx < 0) return;

            _didAutoScroll = true;
            _scrollToIndex(idx);
          });

          return Column(
            children: [
              _Header(info: shabad.info),
              const Divider(height: 1),
              Expanded(
                child: ListView.separated(
                  controller: _controller,
                  itemCount: shabad.verses.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final v = shabad.verses[i];
                    final isHighlight =
                        widget.highlightVerseId != null &&
                        v.verseId == widget.highlightVerseId;

                    final gurmukhi =
                        (v.gurmukhiUni != null && v.gurmukhiUni!.isNotEmpty)
                        ? v.gurmukhiUni!
                        : v.gurmukhi;

                    return _VerseTile(
                      verse: v,
                      gurmukhiText: gurmukhi,
                      highlight: isHighlight,
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _scrollToIndex(int index) async {
    if (!_controller.hasClients) return;

    // Heuristic row height. Good enough to land near the highlight.
    const estimatedRowHeight = 96.0;
    final target = index * estimatedRowHeight;

    final max = _controller.position.maxScrollExtent;
    final offset = target.clamp(0.0, max);

    await _controller.animateTo(
      offset,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }
}

class _Header extends StatelessWidget {
  final ShabadInfo info;
  const _Header({required this.info});

  @override
  Widget build(BuildContext context) {
    final bits = <String>[
      if (info.raagEnglish != null && info.raagEnglish!.isNotEmpty)
        info.raagEnglish!,
      if (info.ang > 0) 'Ang ${info.ang}',
      if (info.writerEnglish != null && info.writerEnglish!.isNotEmpty)
        info.writerEnglish!,
      if (info.sourceEnglish != null && info.sourceEnglish!.isNotEmpty)
        info.sourceEnglish!,
      info.sourceId,
    ];

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              bits.join(' • '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _VerseTile extends StatefulWidget {
  final VerseLine verse;
  final String gurmukhiText;
  final bool highlight;

  const _VerseTile({
    required this.verse,
    required this.gurmukhiText,
    required this.highlight,
  });

  @override
  State<_VerseTile> createState() => _VerseTileState();
}

class _VerseTileState extends State<_VerseTile> {
  bool _showEnglish = true;
  bool _showTransliteration = false;
  bool _showPunjabi = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final subtitleLines = <Widget>[];

    if (_showEnglish && (widget.verse.english?.isNotEmpty ?? false)) {
      subtitleLines.add(Text(widget.verse.english!));
    }
    if (_showTransliteration &&
        (widget.verse.transliteration?.isNotEmpty ?? false)) {
      subtitleLines.add(Text(widget.verse.transliteration!));
    }
    if (_showPunjabi && (widget.verse.punjabi?.isNotEmpty ?? false)) {
      subtitleLines.add(Text(widget.verse.punjabi!));
    }

    final meta =
        'Line ${widget.verse.lineNo ?? '-'} • Verse ${widget.verse.verseId}';

    return Ink(
      color: widget.highlight
          ? theme.colorScheme.primary.withOpacity(0.08)
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.gurmukhiText, style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            if (subtitleLines.isNotEmpty)
              DefaultTextStyle(
                style: theme.textTheme.bodyMedium!,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: subtitleLines
                      .map(
                        (w) => Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: w,
                        ),
                      )
                      .toList(growable: false),
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    meta,
                    style: theme.textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Display options',
                  onSelected: (v) {
                    setState(() {
                      if (v == 'en') _showEnglish = !_showEnglish;
                      if (v == 'tr')
                        _showTransliteration = !_showTransliteration;
                      if (v == 'pa') _showPunjabi = !_showPunjabi;
                    });
                  },
                  itemBuilder: (_) => [
                    CheckedPopupMenuItem(
                      value: 'en',
                      checked: _showEnglish,
                      child: const Text('English'),
                    ),
                    CheckedPopupMenuItem(
                      value: 'tr',
                      checked: _showTransliteration,
                      child: const Text('Transliteration'),
                    ),
                    CheckedPopupMenuItem(
                      value: 'pa',
                      checked: _showPunjabi,
                      child: const Text('Punjabi'),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
