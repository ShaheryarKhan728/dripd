import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// The tag set, generated from ai-service/dripd_ai/taxonomy.py into
/// assets/taxonomy.json so the app and the AI use the same words.
class CategoryDef {
  const CategoryDef({
    required this.id,
    required this.label,
    required this.role,
    required this.culture,
    required this.wardrobes,
    required this.defaultFormality,
    required this.trailingHem,
  });

  final String id;
  final String label;
  final String role;
  final String culture;
  final List<String> wardrobes;
  final int defaultFormality;
  final bool trailingHem;

  factory CategoryDef.fromJson(Map<String, dynamic> j) => CategoryDef(
        id: j['id'] as String,
        label: j['label'] as String,
        role: j['role'] as String,
        culture: j['culture'] as String,
        wardrobes: List<String>.from(j['wardrobes'] as List),
        defaultFormality: j['default_formality'] as int,
        trailingHem: j['trailing_hem'] as bool? ?? false,
      );
}

class Taxonomy {
  Taxonomy({
    required this.categories,
    required this.colours,
    required this.patterns,
    required this.fabrics,
    required this.embroidery,
    required this.seasons,
    required this.fits,
    required this.sleeves,
    required this.dressCodes,
    required this.occasions,
  }) : _byId = {for (final c in categories) c.id: c};

  final List<CategoryDef> categories;
  final List<String> colours;
  final List<String> patterns;
  final List<String> fabrics;
  final List<String> embroidery;
  final List<String> seasons;
  final List<String> fits;
  final List<String> sleeves;
  final List<String> dressCodes;
  final List<String> occasions;
  final Map<String, CategoryDef> _byId;

  static const roles = ['top', 'bottom', 'one_piece', 'layer', 'drape', 'shoes', 'extra'];

  CategoryDef? category(String id) => _byId[id];

  String roleOf(String categoryId) => _byId[categoryId]?.role ?? 'extra';

  /// Categories for a role, the user's wardrobes first.
  List<CategoryDef> forRole(String role, List<String> wardrobes) {
    final list = categories.where((c) => c.role == role).toList();
    int rank(CategoryDef c) => c.wardrobes.any(wardrobes.contains) ? 0 : 1;
    list.sort((a, b) => rank(a).compareTo(rank(b)));
    return list;
  }

  factory Taxonomy.fromJson(Map<String, dynamic> j) {
    List<String> s(String k) => List<String>.from(j[k] as List);
    return Taxonomy(
      categories: [
        for (final c in j['categories'] as List) CategoryDef.fromJson(c as Map<String, dynamic>)
      ],
      colours: s('colours'),
      patterns: s('patterns'),
      fabrics: s('fabrics'),
      embroidery: s('embroidery'),
      seasons: s('seasons'),
      fits: s('fits'),
      sleeves: s('sleeves'),
      dressCodes: s('dress_codes'),
      occasions: s('occasions'),
    );
  }

  static Future<Taxonomy> load() async =>
      Taxonomy.fromJson(jsonDecode(await rootBundle.loadString('assets/taxonomy.json')) as Map<String, dynamic>);
}

/// "three_quarter" -> "Three quarter"
String pretty(String id) {
  if (id.isEmpty) return id;
  final s = id.replaceAll('_', ' ');
  return s[0].toUpperCase() + s.substring(1);
}

String roleLabel(String role) => const {
      'top': 'Tops',
      'bottom': 'Bottoms',
      'one_piece': 'One-piece',
      'layer': 'Layers',
      'drape': 'Drapes',
      'shoes': 'Shoes',
      'extra': 'Extras',
    }[role] ??
    pretty(role);
