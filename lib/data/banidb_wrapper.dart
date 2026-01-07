import 'banidb_models.dart';

abstract class BaniDBWrapper {
  Future<List<SearchHit>> search(SearchRequest request);

  Future<Shabad> shabad(int shabadId);

  Future<List<VerseLine>> ang(int ang, {SourceId source = SourceId.G});

  Future<int?> shabadIdForVerse(int verseId);

  Future<(int ang, String sourceId)?> angForShabad(int shabadId);

  Future<int?> randomShabad({SourceId source = SourceId.G});
}
