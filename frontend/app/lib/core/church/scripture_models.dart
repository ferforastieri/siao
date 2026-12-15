class ScriptureCatalog {
  const ScriptureCatalog({required this.volumes});

  final List<ScriptureVolume> volumes;

  factory ScriptureCatalog.fromJson(Map<String, dynamic> json) {
    final raw = json['volumes'];
    final volumes = raw is List
        ? raw
            .whereType<Map>()
            .map(
              (row) => ScriptureVolume.fromJson(Map<String, dynamic>.from(row)),
            )
            .toList()
        : <ScriptureVolume>[];
    return ScriptureCatalog(volumes: volumes);
  }
}

class ScriptureVolume {
  const ScriptureVolume({
    required this.id,
    required this.label,
    required this.books,
  });

  final String id;
  final String label;
  final List<ScriptureBook> books;

  factory ScriptureVolume.fromJson(Map<String, dynamic> json) {
    final raw = json['books'];
    final books = raw is List
        ? raw
            .whereType<Map>()
            .map(
              (row) => ScriptureBook.fromJson(Map<String, dynamic>.from(row)),
            )
            .toList()
        : <ScriptureBook>[];
    return ScriptureVolume(
      id: (json['id'] ?? '').toString(),
      label: (json['label'] ?? 'Escrituras').toString(),
      books: books,
    );
  }
}

class ScriptureBook {
  const ScriptureBook({
    required this.slug,
    required this.name,
    required this.chapters,
  });

  final String slug;
  final String name;
  final int chapters;

  factory ScriptureBook.fromJson(Map<String, dynamic> json) {
    return ScriptureBook(
      slug: (json['slug'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      chapters: (json['chapters'] as num?)?.toInt() ?? 0,
    );
  }
}

class ScriptureVerse {
  const ScriptureVerse({required this.number, required this.text});

  final int number;
  final String text;

  factory ScriptureVerse.fromJson(Map<String, dynamic> json) {
    return ScriptureVerse(
      number: (json['number'] as num?)?.toInt() ?? 0,
      text: (json['text'] ?? '').toString(),
    );
  }
}

class ScriptureChapter {
  const ScriptureChapter({
    required this.volume,
    required this.volumeLabel,
    required this.book,
    required this.bookTitle,
    required this.bookSubtitle,
    required this.chapter,
    required this.chapterLabel,
    required this.studySummary,
    required this.verses,
    required this.sourceUrl,
  });

  final String volume;
  final String volumeLabel;
  final String book;
  final String bookTitle;
  final String? bookSubtitle;
  final int chapter;
  final String chapterLabel;
  final String? studySummary;
  final List<ScriptureVerse> verses;
  final String sourceUrl;

  factory ScriptureChapter.fromJson(Map<String, dynamic> json) {
    final rawVerses = json['verses'];
    final verses = rawVerses is List
        ? rawVerses
            .whereType<Map>()
            .map(
              (row) => ScriptureVerse.fromJson(Map<String, dynamic>.from(row)),
            )
            .toList()
        : <ScriptureVerse>[];
    String? textOrNull(dynamic value) {
      if (value == null) return null;
      final text = value.toString().trim();
      return text.isEmpty ? null : text;
    }

    return ScriptureChapter(
      volume: (json['volume'] ?? '').toString(),
      volumeLabel: (json['volumeLabel'] ?? 'Escrituras').toString(),
      book: (json['book'] ?? '').toString(),
      bookTitle: (json['bookTitle'] ?? '').toString(),
      bookSubtitle: textOrNull(json['bookSubtitle']),
      chapter: (json['chapter'] as num?)?.toInt() ?? 1,
      chapterLabel: (json['chapterLabel'] ?? 'Capítulo 1').toString(),
      studySummary: textOrNull(json['studySummary']),
      verses: verses,
      sourceUrl: (json['sourceUrl'] ?? '').toString(),
    );
  }
}

class StudyBlock {
  const StudyBlock({
    required this.type,
    required this.text,
    this.level,
    this.ordered,
    this.value,
  });

  final String type;
  final String text;
  final int? level;
  final bool? ordered;
  final int? value;

  factory StudyBlock.fromJson(Map<String, dynamic> json) {
    return StudyBlock(
      type: (json['type'] ?? 'paragraph').toString(),
      text: (json['text'] ?? '').toString(),
      level: (json['level'] as num?)?.toInt(),
      ordered: json['ordered'] is bool ? json['ordered'] as bool : null,
      value: (json['value'] as num?)?.toInt(),
    );
  }
}

class StudyLink {
  const StudyLink({
    required this.title,
    required this.description,
    required this.url,
  });

  final String title;
  final String? description;
  final String url;

  factory StudyLink.fromJson(Map<String, dynamic> json) {
    final rawDescription = (json['description'] ?? '').toString().trim();
    return StudyLink(
      title: (json['title'] ?? 'Conteúdo').toString(),
      description: rawDescription.isEmpty ? null : rawDescription,
      url: (json['url'] ?? '').toString(),
    );
  }
}

class StudyPage {
  const StudyPage({
    required this.url,
    required this.title,
    required this.subtitle,
    required this.summary,
    required this.blocks,
    required this.links,
    required this.sourceUrl,
  });

  final String url;
  final String title;
  final String? subtitle;
  final String? summary;
  final List<StudyBlock> blocks;
  final List<StudyLink> links;
  final String sourceUrl;

  factory StudyPage.fromJson(Map<String, dynamic> json) {
    String? textOrNull(dynamic value) {
      if (value == null) return null;
      final text = value.toString().trim();
      return text.isEmpty ? null : text;
    }

    final rawBlocks = json['blocks'];
    final rawLinks = json['links'];
    return StudyPage(
      url: (json['url'] ?? '').toString(),
      title: (json['title'] ?? 'Conteúdo').toString(),
      subtitle: textOrNull(json['subtitle']),
      summary: textOrNull(json['summary']),
      blocks: rawBlocks is List
          ? rawBlocks
              .whereType<Map>()
              .map(
                (row) => StudyBlock.fromJson(Map<String, dynamic>.from(row)),
              )
              .toList()
          : const [],
      links: rawLinks is List
          ? rawLinks
              .whereType<Map>()
              .map((row) => StudyLink.fromJson(Map<String, dynamic>.from(row)))
              .toList()
          : const [],
      sourceUrl: (json['sourceUrl'] ?? '').toString(),
    );
  }
}
