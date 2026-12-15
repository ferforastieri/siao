import 'package:flutter_test/flutter_test.dart';
import 'package:siao/core/church/church_models.dart';

void main() {
  test('parses hymn collection with audio options and metadata', () {
    final collection = HymnCollection.fromJson({
      'collection': 'hymns',
      'collections': [
        {'id': 'hymns', 'label': 'Hinário', 'description': 'Hinos'},
      ],
      'items': [
        {
          'number': '1',
          'slug': 'the-morning-breaks',
          'title': 'A Alva Rompe',
          'section': 'Restauração',
          'authors': ['Parley P. Pratt'],
          'composers': ['George Careless'],
          'thumbnailUrl': 'https://example.com/cover.jpg',
          'tags': ['Sião'],
          'hasSheetMusic': true,
          'audio': [
            {
              'type': 'AUDIO_ACCOMPANIMENT',
              'label': 'Acompanhamento',
              'url': 'https://assets.churchofjesuschrist.org/a.mp3',
              'durationMs': 295917,
            },
          ],
        },
      ],
    });

    expect(collection.collection, 'hymns');
    expect(collection.collections.single.label, 'Hinário');
    final hymn = collection.items.single;
    expect(hymn.number, '1');
    expect(hymn.title, 'A Alva Rompe');
    expect(hymn.subtitle, 'Restauração • Parley P. Pratt');
    expect(hymn.hasAudio, isTrue);
    expect(hymn.audio.single.duration, const Duration(milliseconds: 295917));
  });

  test('parses hymn detail with verses and pdf', () {
    final detail = HymnDetail.fromJson({
      'number': '1',
      'slug': 'the-morning-breaks',
      'title': 'A Alva Rompe',
      'credits': 'Letra: Parley P. Pratt',
      'verses': [
        {'number': 1, 'type': 'Verse', 'text': 'A alva rompe em Sião'},
      ],
      'audio': <dynamic>[],
      'pdfUrl': 'https://assets.churchofjesuschrist.org/a.pdf',
      'sourceUrl': 'https://www.churchofjesuschrist.org/media/music/songs/x',
    });

    expect(detail.verses.single.number, 1);
    expect(detail.verses.single.text, 'A alva rompe em Sião');
    expect(detail.pdfUrl, endsWith('.pdf'));
  });

  test('parses church files catalog', () {
    final catalog = ChurchFilesCatalog.fromJson({
      'categories': [
        {'id': 'escrituras', 'label': 'Escrituras'},
      ],
      'items': [
        {
          'id': 'livro-de-mormon',
          'title': 'O Livro de Mórmon',
          'description': 'Outro Testamento de Jesus Cristo, em PDF.',
          'category': 'escrituras',
          'type': 'pdf',
          'url': 'https://www.churchofjesuschrist.org/file.pdf',
          'sizeLabel': '6,8 MB',
        },
      ],
      'sourceName': 'Igreja',
      'sourceUrl': 'https://www.churchofjesuschrist.org',
    });

    expect(catalog.categories.single.label, 'Escrituras');
    expect(catalog.items.single.isPdf, isTrue);
    expect(catalog.items.single.sizeLabel, '6,8 MB');
  });
}
