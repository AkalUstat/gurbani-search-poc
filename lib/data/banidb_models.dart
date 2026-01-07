enum SourceId { all, G, D, A }

enum SearchType {
  firstLetters, // uses Verse.FirstLetterStr (comma-separated ints)
  firstLettersAnywhere, // same, but looser matching
  mainLetters, // Verse.MainLetters
  gurmukhiWord, // Verse.Gurmukhi / Verse.GurmukhiUni
  englishWord, // Verse.English
  englishFirstLetters, // Verse.FirstLetterEng
  ang, // Verse.PageNo
}

class SearchRequest {
  final String query;
  final SearchType type;
  final SourceId source;
  final int limit;

  const SearchRequest({
    required this.query,
    required this.type,
    this.source = SourceId.all,
    this.limit = 50,
  });
}

class VerseLine {
  final int verseId;

  final String gurmukhi;
  final String? gurmukhiUni;
  final String? gurmukhiBisram;

  final String? transliteration;

  final String? english;
  final String? punjabi;

  final int? raagId;
  final String? raagEnglish;

  final int? writerId;
  final String? writerEnglish;

  final int? ang;
  final int? lineNo;

  final String sourceId;
  final String? sourceEnglish;

  final String? visraam;

  const VerseLine({
    required this.verseId,
    required this.gurmukhi,
    required this.gurmukhiUni,
    required this.gurmukhiBisram,
    required this.transliteration,
    required this.english,
    required this.punjabi,
    required this.raagId,
    required this.raagEnglish,
    required this.writerId,
    required this.writerEnglish,
    required this.ang,
    required this.lineNo,
    required this.sourceId,
    required this.sourceEnglish,
    required this.visraam,
  });
}

class ShabadInfo {
  final int shabadId;
  final int? raagId;
  final String? raagEnglish;
  final int? writerId;
  final String? writerEnglish;
  final int ang;
  final String sourceId;
  final String? sourceEnglish;

  const ShabadInfo({
    required this.shabadId,
    required this.raagId,
    required this.raagEnglish,
    required this.writerId,
    required this.writerEnglish,
    required this.ang,
    required this.sourceId,
    required this.sourceEnglish,
  });
}

class Shabad {
  final ShabadInfo info;
  final List<VerseLine> verses;

  const Shabad({required this.info, required this.verses});
}

class SearchHit {
  final int shabadId;
  final VerseLine line;

  const SearchHit({required this.shabadId, required this.line});
}
