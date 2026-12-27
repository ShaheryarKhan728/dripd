class Outfit {
  Outfit({
    required this.id,
    this.name,
    this.source = 'user',
    this.occasion,
    this.formality,
    this.layout = const {},
    this.itemIds = const [],
    this.createdAt,
  });

  final String id;
  String? name;
  String source;
  String? occasion;
  int? formality;
  Map<String, dynamic> layout;
  List<String> itemIds;
  DateTime? createdAt;

  factory Outfit.fromRow(Map<String, dynamic> r) {
    final rows = List<Map<String, dynamic>>.from((r['outfit_items'] as List?) ?? const []);
    rows.sort((a, b) => ((a['layer_order'] as int?) ?? 0).compareTo((b['layer_order'] as int?) ?? 0));
    return Outfit(
      id: r['id'] as String,
      name: r['name'] as String?,
      source: (r['source'] as String?) ?? 'user',
      occasion: r['occasion'] as String?,
      formality: r['formality'] as int?,
      layout: Map<String, dynamic>.from((r['layout'] as Map?) ?? const {}),
      itemIds: [for (final row in rows) row['item_id'] as String],
      createdAt: r['created_at'] == null ? null : DateTime.parse(r['created_at'] as String),
    );
  }
}

class WearLog {
  WearLog({
    required this.id,
    required this.outfitId,
    required this.date,
    this.worn = true,
    this.liked,
    this.eventGroup,
    this.itemIds = const [],
    this.formality,
  });

  final String id;
  final String outfitId;
  final DateTime date;
  bool worn;
  bool? liked;
  final String? eventGroup;
  final List<String> itemIds;
  final int? formality;

  factory WearLog.fromRow(Map<String, dynamic> r) {
    final outfit = r['outfits'] as Map<String, dynamic>?;
    final event = r['events'] as Map<String, dynamic>?;
    return WearLog(
      id: r['id'] as String,
      outfitId: r['outfit_id'] as String,
      date: DateTime.parse(r['date'] as String),
      worn: (r['worn'] as bool?) ?? true,
      liked: r['liked'] as bool?,
      eventGroup: (event?['series_id'] ?? r['event_id']) as String?,
      formality: outfit?['formality'] as int?,
      itemIds: [
        for (final oi in (outfit?['outfit_items'] as List?) ?? const []) (oi as Map)['item_id'] as String
      ],
    );
  }

  Map<String, dynamic> toAi() => {
        'item_ids': itemIds,
        'worn_on': isoDate(date),
        'liked': liked,
        'event_group': eventGroup,
        'formality': formality,
      };
}

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
