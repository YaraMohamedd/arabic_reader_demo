/// One reading passage: a short public-domain Arabic text bundled with the demo.
class Passage {
  const Passage({
    required this.id,
    required this.title,
    required this.author,
    required this.body,
    this.kind = PassageKind.prose,
    this.source,
  });

  factory Passage.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final title = json['title'];
    final author = json['author'];
    final body = json['body'];
    if (id is! String || title is! String || author is! String || body is! String) {
      throw const FormatException(
        'Every passage needs string "id", "title", "author" and "body" fields.',
      );
    }
    final kind = json['kind'];
    final source = json['source'];
    return Passage(
      id: id,
      title: title,
      author: author,
      body: body,
      kind: kind == 'poem' ? PassageKind.poem : PassageKind.prose,
      source: source is String ? source : null,
    );
  }

  final String id;
  final String title;
  final String author;
  final String body;
  final PassageKind kind;

  /// Where the text came from, kept so the demo can show its provenance.
  final String? source;

  /// A one-line teaser for the library list.
  String get preview {
    final flat = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    return flat.length <= 110 ? flat : '${flat.substring(0, 110)}…';
  }

  int get wordCount =>
      body.split(RegExp(r'\s+')).where((word) => word.isNotEmpty).length;
}

enum PassageKind { prose, poem }
