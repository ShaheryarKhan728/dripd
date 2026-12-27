class Item {
  Item({
    required this.id,
    required this.closetId,
    required this.category,
    required this.role,
    this.colours = const [],
    this.pattern,
    this.fabric,
    this.embroidery = 'none',
    this.formality,
    this.seasons = const [],
    this.fit,
    this.sleeve,
    this.brand,
    this.price,
    this.currency,
    this.boughtOn,
    this.status = 'clean',
    this.setId,
    this.cutoutPath,
    this.embedding,
  });

  final String id;
  final String closetId;
  String category;
  String role;
  List<String> colours;
  String? pattern;
  String? fabric;
  String embroidery;
  int? formality;
  List<String> seasons;
  String? fit;
  String? sleeve;
  String? brand;
  double? price;
  String? currency;
  DateTime? boughtOn;
  String status;
  String? setId;
  String? cutoutPath;
  List<double>? embedding;

  bool get isClean => status == 'clean';

  factory Item.fromRow(Map<String, dynamic> r) {
    final images = (r['item_images'] as List?) ?? const [];
    final img = images.isEmpty ? null : images.first as Map<String, dynamic>;
    return Item(
      id: r['id'] as String,
      closetId: r['closet_id'] as String,
      category: r['category'] as String,
      role: r['role'] as String,
      colours: List<String>.from((r['colours'] as List?) ?? const []),
      pattern: r['pattern'] as String?,
      fabric: r['fabric'] as String?,
      embroidery: (r['embroidery'] as String?) ?? 'none',
      formality: r['formality'] as int?,
      seasons: List<String>.from((r['seasons'] as List?) ?? const []),
      fit: r['fit'] as String?,
      sleeve: r['sleeve'] as String?,
      brand: r['brand'] as String?,
      price: (r['price'] as num?)?.toDouble(),
      currency: r['currency'] as String?,
      boughtOn: r['bought_on'] == null ? null : DateTime.parse(r['bought_on'] as String),
      status: (r['status'] as String?) ?? 'clean',
      setId: r['set_id'] as String?,
      cutoutPath: img?['cutout_path'] as String?,
      embedding: parseVector(img?['embedding']),
    );
  }

  /// Columns the user can edit, for insert and update.
  Map<String, dynamic> toRow() => {
        'closet_id': closetId,
        'category': category,
        'role': role,
        'colours': colours,
        'pattern': pattern,
        'fabric': fabric,
        'embroidery': embroidery,
        'formality': formality,
        'seasons': seasons,
        'fit': fit,
        'sleeve': sleeve,
        'brand': brand,
        'price': price,
        'currency': currency,
        'bought_on': boughtOn?.toIso8601String().substring(0, 10),
        'status': status,
        'set_id': setId,
      };

  /// The shape the AI service's outfit engine expects.
  Map<String, dynamic> toAi() => {
        'id': id,
        'category': category,
        'colours': colours,
        'pattern': pattern,
        'fabric': fabric,
        'embroidery': embroidery,
        'formality': formality,
        'seasons': seasons,
        'fit': fit,
        'sleeve': sleeve,
        'status': status,
        'set_id': setId,
        if (embedding != null) 'embedding': embedding,
      };
}

/// pgvector comes back from PostgREST as the string "[0.1,0.2,...]".
List<double>? parseVector(Object? v) {
  if (v == null) return null;
  if (v is List) return v.map((e) => (e as num).toDouble()).toList();
  final s = v.toString().trim();
  if (s.length < 2) return null;
  return s.substring(1, s.length - 1).split(',').where((e) => e.isNotEmpty).map(double.parse).toList();
}

String vectorLiteral(List<double> v) => '[${v.join(',')}]';
