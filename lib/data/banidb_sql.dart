import 'package:sqflite/sqflite.dart';
import 'banidb_models.dart';
import 'banidb_wrapper.dart';

class SqliteBaniDBRepo implements BaniDBWrapper {
  final Database db;

  SqliteBaniDBRepo(this.db);

  // Your view: sggsvw selects shabadid + writerenglish + raagenglish + sourceenglish + vr.*
  static const _view = 'sggsvw';

  String _normalizeFirstLetters(String input) {
    // Keep only A–Z letters, collapse everything else.
    final lower = input.toLowerCase();
    final buf = StringBuffer();
    for (final r in lower.runes) {
      final c = String.fromCharCode(r);
      final isLetter = (r >= 97 && r <= 122); // a-z
      if (isLetter) buf.write(c);
    }
    return buf.toString();
  }

  @override
  Future<List<SearchHit>> search(SearchRequest request) async {
    final q = request.query.trim();
    if (q.isEmpty) return const [];

    // Source filter
    final whereParts = <String>[];
    final args = <Object?>[];

    if (request.source != SourceId.all) {
      whereParts.add('SourceID = ?');
      args.add(request.source.name); // enum name returns "G"/"D"/...
    }

    // Type-specific predicate (no UI ever sees SQL)
    switch (request.type) {
      case SearchType.ang:
        final ang = int.tryParse(q);
        if (ang == null) return const [];
        whereParts.add('PageNo = ?');
        args.add(ang);
        break;

      case SearchType.gurmukhiWord:
        // Prefer GurmukhiUni if your UI normalizes that way, but support both.
        whereParts.add('(Gurmukhi LIKE ? OR GurmukhiUni LIKE ?)');
        args.add('%$q%');
        args.add('%$q%');
        break;

      case SearchType.englishWord:
        whereParts.add('English LIKE ?');
        args.add('%$q%');
        break;

      case SearchType.englishFirstLetters:
        whereParts.add('FirstLetterEng LIKE ?');
        args.add('%$q%');
        break;

      case SearchType.mainLetters:
        whereParts.add('MainLetters LIKE ?');
        args.add('%$q%');
        break;

      case SearchType.firstLetters:
        {
          final fl = _normalizeFirstLetters(q);
          if (fl.isEmpty) return const [];
          // Prefix match: ssnh matches ssnhjslv etc.
          whereParts.add('FirstLetterEng LIKE ?');
          args.add('$fl%');
          break;
        }

      case SearchType.firstLettersAnywhere:
        {
          final fl = _normalizeFirstLetters(q);
          if (fl.isEmpty) return const [];
          // Substring match anywhere in the first-letter stream
          whereParts.add('FirstLetterEng LIKE ?');
          args.add('%$fl%');
          break;
        }
    }

    final where = whereParts.isEmpty ? null : whereParts.join(' AND ');

    // Keep ordering stable/useful
    final rows = await db.query(
      _view,
      columns: _selectColumnsForLine(),
      where: where,
      whereArgs: args,
      orderBy: 'PageNo ASC, LineNo ASC, ID ASC',
      limit: request.limit,
    );

    if (rows.isNotEmpty) print('keys: ${rows.first.keys}');
    return rows
        .map((r) {
          final line = _mapVerseLine(r);
          final shabadId = _asInt(r['ShabadID']) ?? -1;
          return SearchHit(shabadId: shabadId, line: line);
        })
        // .where((hit) => hit.shabadId >= 0)
        .toList(growable: false);
  }

  @override
  Future<Shabad> shabad(int shabadId) async {
    final rows = await db.query(
      _view,
      columns: _selectColumnsForLine(),
      where: 'ShabadID = ?',
      whereArgs: [shabadId],
      orderBy: 'PageNo ASC, LineNo ASC, ID ASC',
    );

    if (rows.isEmpty) {
      // Return an empty shabad object rather than throwing; adjust to taste.
      return Shabad(
        info: ShabadInfo(
          shabadId: shabadId,
          raagId: null,
          raagEnglish: null,
          writerId: null,
          writerEnglish: null,
          ang: 0,
          sourceId: 'G',
          sourceEnglish: null,
        ),
        verses: const [],
      );
    }

    final first = rows.first;
    final info = ShabadInfo(
      shabadId: shabadId,
      raagId: _asInt(first['RaagID']),
      raagEnglish: _asString(first['raagenglish']),
      writerId: _asInt(first['WriterID']),
      writerEnglish: _asString(first['writerenglish']),
      ang: _asInt(first['PageNo']) ?? 0,
      sourceId: _asString(first['SourceID']) ?? 'G',
      sourceEnglish: _asString(first['sourceenglish']),
    );

    final verses = rows.map(_mapVerseLine).toList(growable: false);
    return Shabad(info: info, verses: verses);
  }

  @override
  Future<List<VerseLine>> ang(int ang, {SourceId source = SourceId.G}) async {
    final whereParts = <String>['PageNo = ?'];
    final args = <Object?>[ang];

    if (source != SourceId.all) {
      whereParts.add('SourceID = ?');
      args.add(source.name);
    }

    final rows = await db.query(
      _view,
      columns: _selectColumnsForLine(),
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'LineNo ASC, ID ASC',
    );

    return rows.map(_mapVerseLine).toList(growable: false);
  }

  @override
  Future<int?> shabadIdForVerse(int verseId) async {
    // Your table Shabad(VerseID, ShabadID) is the mapping.
    final rows = await db.query(
      'Shabad',
      columns: ['ShabadID'],
      where: 'VerseID = ?',
      whereArgs: [verseId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _asInt(rows.first['ShabadID']);
  }

  @override
  Future<(int ang, String sourceId)?> angForShabad(int shabadId) async {
    final rows = await db.query(
      _view,
      columns: ['PageNo', 'SourceID'],
      where: 'ShabadID = ?',
      whereArgs: [shabadId],
      orderBy: 'PageNo ASC, LineNo ASC, ID ASC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final ang = _asInt(rows.first['PageNo']);
    final sourceId = _asString(rows.first['SourceID']);
    if (ang == null || sourceId == null) return null;
    return (ang, sourceId);
  }

  @override
  Future<int?> randomShabad({SourceId source = SourceId.G}) async {
    final whereParts = <String>[];
    final args = <Object?>[];

    if (source != SourceId.all) {
      whereParts.add('SourceID = ?');
      args.add(source.name);
    }

    // random() is fine for SQLite. For large DBs, this can be slower, but usually acceptable.
    final rows = await db.query(
      _view,
      columns: ['ShabadID'],

      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'RANDOM()',
      limit: 1,
    );

    if (rows.isEmpty) return null;
    return _asInt(rows.first['ShabadID']);
  }

  // -----------------------
  // Helpers
  // -----------------------

  static List<String> _selectColumnsForLine() => const [
    'ShabadID',
    'ID',
    'Gurmukhi',
    'GurmukhiUni',
    'GurmukhiBisram',
    'Transliteration',
    'English',
    'Punjabi',
    'RaagID',
    'WriterID',
    'PageNo',
    'LineNo',
    'SourceID',
    // join columns from the view:
    'writerenglish',
    'raagenglish',
    'sourceenglish',
    // optional, if you later decide to include Verse.Visraam:
    'Visraam',
  ];

  static VerseLine _mapVerseLine(Map<String, Object?> r) {
    return VerseLine(
      verseId: _asInt(r['ID']) ?? -1,
      gurmukhi: _asString(r['Gurmukhi']) ?? '',
      gurmukhiUni: _asString(r['GurmukhiUni']),
      gurmukhiBisram: _asString(r['GurmukhiBisram']),
      transliteration: _asString(r['Transliteration']),
      english: _asString(r['English']),
      punjabi: _asString(r['Punjabi']),
      raagId: _asInt(r['RaagID']),
      raagEnglish: _asString(r['raagenglish']),
      writerId: _asInt(r['WriterID']),
      writerEnglish: _asString(r['writerenglish']),
      ang: _asInt(r['PageNo']),
      lineNo: _asInt(r['LineNo']),
      sourceId: _asString(r['SourceID']) ?? 'G',
      sourceEnglish: _asString(r['sourceenglish']),
      visraam: _asString(r['Visraam']),
    );
  }

  static int? _asInt(Object? v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString());
  }

  static String? _asString(Object? v) {
    if (v == null) return null;
    final s = v.toString();
    return s.isEmpty ? null : s;
  }

  /// Converts a string into your DB’s FirstLetterStr format:
  /// comma + integer codepoints separated by commas.
  /// Example: ",106,103,103" style.
  static String _encodeFirstLetterStr(String text) {
    final codes = text.runes.map((r) => r.toString()).join(',');
    return ',$codes';
  }
}
