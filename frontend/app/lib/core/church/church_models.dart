class HymnAudioOption {
  const HymnAudioOption({
    required this.type,
    required this.label,
    required this.url,
    this.durationMs = 0,
  });

  final String type;
  final String label;
  final String url;
  final int durationMs;

  Duration get duration => Duration(milliseconds: durationMs);

  factory HymnAudioOption.fromJson(Map<String, dynamic> json) {
    return HymnAudioOption(
      type: (json['type'] ?? '').toString(),
      label: (json['label'] ?? 'Áudio').toString(),
      url: (json['url'] ?? '').toString(),
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
    );
  }
}

class HymnSummary {
  const HymnSummary({
    required this.number,
    required this.slug,
    required this.title,
    required this.section,
    required this.authors,
    required this.composers,
    required this.thumbnailUrl,
    required this.tags,
    required this.audio,
    required this.hasSheetMusic,
  });

  final String number;
  final String slug;
  final String title;
  final String section;
  final List<String> authors;
  final List<String> composers;
  final String? thumbnailUrl;
  final List<String> tags;
  final List<HymnAudioOption> audio;
  final bool hasSheetMusic;

  bool get hasAudio => audio.isNotEmpty;

  String get subtitle {
    final parts = <String>[
      if (section.isNotEmpty) section,
      if (authors.isNotEmpty) authors.first,
    ];
    return parts.join(' • ');
  }

  factory HymnSummary.fromJson(Map<String, dynamic> json) {
    return HymnSummary(
      number: (json['number'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      title: (json['title'] ?? 'Hino').toString(),
      section: (json['section'] ?? '').toString(),
      authors: _stringList(json['authors']),
      composers: _stringList(json['composers']),
      thumbnailUrl: _nullableString(json['thumbnailUrl']),
      tags: _stringList(json['tags']),
      audio: _audioList(json['audio']),
      hasSheetMusic: json['hasSheetMusic'] == true,
    );
  }
}

class HymnCollectionInfo {
  const HymnCollectionInfo({
    required this.id,
    required this.label,
    required this.description,
  });

  final String id;
  final String label;
  final String description;

  factory HymnCollectionInfo.fromJson(Map<String, dynamic> json) {
    return HymnCollectionInfo(
      id: (json['id'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
    );
  }
}

class HymnCollection {
  const HymnCollection({
    required this.collection,
    required this.collections,
    required this.items,
    this.sections = const [],
    this.page = 1,
    this.limit = 0,
    this.total = 0,
    this.pages = 1,
  });

  final String collection;
  final List<HymnCollectionInfo> collections;
  final List<HymnSummary> items;
  final List<String> sections;
  final int page;
  final int limit;
  final int total;
  final int pages;

  bool get hasMore => page < pages;

  factory HymnCollection.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final rawCollections = json['collections'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map(
              (item) => HymnSummary.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList()
        : const <HymnSummary>[];
    final rawSections = json['sections'];
    return HymnCollection(
      collection: (json['collection'] ?? '').toString(),
      collections: rawCollections is List
          ? rawCollections
              .whereType<Map>()
              .map(
                (item) => HymnCollectionInfo.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
          : const [],
      items: items,
      sections: rawSections is List
          ? rawSections.map((item) => item.toString()).toList()
          : const [],
      page: (json['page'] as num?)?.toInt() ?? 1,
      limit: (json['limit'] as num?)?.toInt() ?? items.length,
      total: (json['total'] as num?)?.toInt() ?? items.length,
      pages: (json['pages'] as num?)?.toInt() ?? 1,
    );
  }
}

class HymnVerse {
  const HymnVerse({
    required this.number,
    required this.type,
    required this.text,
  });

  final int number;
  final String type;
  final String text;

  factory HymnVerse.fromJson(Map<String, dynamic> json) {
    return HymnVerse(
      number: (json['number'] as num?)?.toInt() ?? 0,
      type: (json['type'] ?? 'Verse').toString(),
      text: (json['text'] ?? '').toString(),
    );
  }
}

class HymnDetail {
  const HymnDetail({
    required this.number,
    required this.slug,
    required this.title,
    required this.description,
    required this.credits,
    required this.verses,
    required this.audio,
    required this.pdfUrl,
    required this.sourceUrl,
    required this.thumbnailUrl,
  });

  final String number;
  final String slug;
  final String title;
  final String description;
  final String credits;
  final List<HymnVerse> verses;
  final List<HymnAudioOption> audio;
  final String? pdfUrl;
  final String sourceUrl;
  final String? thumbnailUrl;

  factory HymnDetail.fromJson(Map<String, dynamic> json) {
    final rawVerses = json['verses'];
    return HymnDetail(
      number: (json['number'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      title: (json['title'] ?? 'Hino').toString(),
      description: (json['description'] ?? '').toString(),
      credits: (json['credits'] ?? '').toString(),
      verses: rawVerses is List
          ? rawVerses
              .whereType<Map>()
              .map(
                (item) => HymnVerse.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList()
          : const [],
      audio: _audioList(json['audio']),
      pdfUrl: _nullableString(json['pdfUrl']),
      sourceUrl: (json['sourceUrl'] ?? '').toString(),
      thumbnailUrl: _nullableString(json['thumbnailUrl']),
    );
  }
}

class ChurchFileCategory {
  const ChurchFileCategory({required this.id, required this.label});

  final String id;
  final String label;

  factory ChurchFileCategory.fromJson(Map<String, dynamic> json) {
    return ChurchFileCategory(
      id: (json['id'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
    );
  }
}

class ChurchFileItem {
  const ChurchFileItem({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.type,
    required this.url,
    required this.sizeLabel,
    this.reader,
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final String type;
  final String url;
  final String? sizeLabel;
  final String? reader;

  bool get isPdf => type == 'pdf';

  factory ChurchFileItem.fromJson(Map<String, dynamic> json) {
    return ChurchFileItem(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Arquivo').toString(),
      description: (json['description'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      type: (json['type'] ?? 'link').toString(),
      url: (json['url'] ?? '').toString(),
      sizeLabel: _nullableString(json['sizeLabel']),
      reader: _nullableString(json['reader']),
    );
  }
}

class ChurchFilesCatalog {
  const ChurchFilesCatalog({
    required this.categories,
    required this.items,
    required this.sourceName,
    required this.sourceUrl,
    this.page = 1,
    this.limit = 0,
    this.total = 0,
    this.pages = 1,
  });

  final List<ChurchFileCategory> categories;
  final List<ChurchFileItem> items;
  final String sourceName;
  final String sourceUrl;
  final int page;
  final int limit;
  final int total;
  final int pages;

  bool get hasMore => page < pages;

  factory ChurchFilesCatalog.fromJson(Map<String, dynamic> json) {
    final rawCategories = json['categories'];
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map(
              (item) => ChurchFileItem.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .toList()
        : const <ChurchFileItem>[];
    return ChurchFilesCatalog(
      categories: rawCategories is List
          ? rawCategories
              .whereType<Map>()
              .map(
                (item) => ChurchFileCategory.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
          : const [],
      items: items,
      sourceName: (json['sourceName'] ?? '').toString(),
      sourceUrl: (json['sourceUrl'] ?? '').toString(),
      page: (json['page'] as num?)?.toInt() ?? 1,
      limit: (json['limit'] as num?)?.toInt() ?? items.length,
      total: (json['total'] as num?)?.toInt() ?? items.length,
      pages: (json['pages'] as num?)?.toInt() ?? 1,
    );
  }
}

List<String> _stringList(dynamic value) {
  if (value is! List) return const [];
  return value.map((item) => item.toString()).toList();
}

List<HymnAudioOption> _audioList(dynamic value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map(
        (item) => HymnAudioOption.fromJson(Map<String, dynamic>.from(item)),
      )
      .where((option) => option.url.isNotEmpty)
      .toList();
}

String? _nullableString(dynamic value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}
