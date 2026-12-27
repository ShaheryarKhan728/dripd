import 'dart:math';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../models/item.dart';
import '../models/outfit.dart';
import '../models/profile.dart';
import '../models/style.dart';

/// A garment the user has reviewed and is about to save.
class NewItem {
  NewItem({required this.item, required this.cutoutPng, this.original, this.embedding, this.aiGuesses = const {},
      this.modelVersions = const {}});
  final Item item;
  final Uint8List cutoutPng;
  final Uint8List? original;
  final List<double>? embedding;
  // field -> (AI's top guess, its score), to record corrections.
  final Map<String, (String, double)> aiGuesses;
  final Map<String, String> modelVersions;
}

class WearStats {
  const WearStats({this.timesWorn = 0, this.lastWorn, this.costPerWear});
  final int timesWorn;
  final DateTime? lastWorn;
  final double? costPerWear;
}

/// Everything the app reads and writes. One interface so screens can be
/// tested with an in-memory fake.
abstract class Repo {
  String get userId;
  Future<Profile> profile();
  Future<void> saveProfile(Profile p);
  Future<StyleProfile> style();
  Future<void> saveStyle(StyleProfile s);
  Future<String> mainClosetId();
  Future<List<Item>> items();
  Future<void> addItems(List<NewItem> items, {bool asSet = false});
  Future<void> updateItem(Item item);
  Future<void> setStatus(List<String> itemIds, String status);
  Future<void> deleteItem(Item item);
  Future<String?> imageUrl(String path);
  Future<List<Outfit>> outfits();
  Future<Outfit> saveOutfit({String? id, String? name, required List<String> itemIds, String source = 'user',
      String? occasion, int? formality, Map<String, dynamic> layout = const {}});
  Future<void> deleteOutfit(String id);
  Future<List<WearLog>> wearLogs(DateTime from, DateTime to);
  Future<void> logWear(String outfitId, DateTime date, {bool worn = true, bool? liked});
  Future<void> deleteWear(String wearLogId);
  Future<Map<String, WearStats>> wearStats();
  Future<void> deleteAllData();
}

class SupabaseRepo implements Repo {
  SupabaseRepo(this._db);
  final SupabaseClient _db;
  final _urlCache = <String, (String, DateTime)>{};

  @override
  String get userId => _db.auth.currentUser!.id;

  @override
  Future<Profile> profile() async =>
      Profile.fromRow(await _db.from('profiles').select().eq('id', userId).single());

  @override
  Future<void> saveProfile(Profile p) => _db.from('profiles').update(p.toRow()).eq('id', userId);

  @override
  Future<StyleProfile> style() async =>
      StyleProfile.fromRow(await _db.from('style_profiles').select().eq('user_id', userId).single());

  @override
  Future<void> saveStyle(StyleProfile s) => _db.from('style_profiles').update(s.toRow()).eq('user_id', userId);

  @override
  Future<String> mainClosetId() async {
    final row = await _db.from('closets').select('id').eq('owner_id', userId).eq('kind', 'main').limit(1).single();
    return row['id'] as String;
  }

  @override
  Future<List<Item>> items() async {
    final rows = await _db
        .from('items')
        .select('*, item_images(cutout_path, embedding)')
        .neq('status', 'archived')
        .order('created_at', ascending: false);
    return [for (final r in rows) Item.fromRow(r)];
  }

  String _name() {
    final r = Random.secure();
    return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  @override
  Future<void> addItems(List<NewItem> items, {bool asSet = false}) async {
    String? setId;
    if (asSet && items.length >= 2 && items.length <= 3) {
      final s = await _db.from('sets').insert({'owner_id': userId, 'piece_count': items.length}).select('id').single();
      setId = s['id'] as String;
    }
    for (final n in items) {
      final storage = _db.storage.from(Config.bucket);
      final base = _name();
      final cutoutPath = '$userId/cutouts/$base.png';
      await storage.uploadBinary(cutoutPath, n.cutoutPng, fileOptions: const FileOptions(contentType: 'image/png'));
      String? originalPath;
      if (n.original != null) {
        originalPath = '$userId/originals/$base.jpg';
        await storage.uploadBinary(originalPath, n.original!,
            fileOptions: const FileOptions(contentType: 'image/jpeg'));
      }
      final row = {...n.item.toRow(), 'owner_id': userId, 'set_id': ?setId};
      final inserted = await _db.from('items').insert(row).select('id').single();
      final itemId = inserted['id'] as String;
      await _db.from('item_images').insert({
        'owner_id': userId,
        'item_id': itemId,
        'cutout_path': cutoutPath,
        'original_path': originalPath,
        if (n.embedding != null) 'embedding': vectorLiteral(n.embedding!),
        'model_versions': n.modelVersions,
      });
      final chosen = _fieldValues(n.item);
      final corrections = [
        for (final e in n.aiGuesses.entries)
          if (chosen[e.key] != e.value.$1)
            {
              'owner_id': userId,
              'item_id': itemId,
              'field': e.key,
              'ai_guess': e.value.$1,
              'ai_score': e.value.$2,
              'user_value': chosen[e.key],
              'model_versions': n.modelVersions,
            }
      ];
      if (corrections.isNotEmpty) await _db.from('tag_corrections').insert(corrections);
    }
  }

  static Map<String, String?> _fieldValues(Item i) => {
        'category': i.category,
        'pattern': i.pattern,
        'fabric': i.fabric,
        'embroidery': i.embroidery,
        'sleeve': i.sleeve,
        'formality': i.formality?.toString(),
        'colours': i.colours.isEmpty ? null : i.colours.first,
      };

  @override
  Future<void> updateItem(Item item) => _db.from('items').update(item.toRow()).eq('id', item.id);

  @override
  Future<void> setStatus(List<String> itemIds, String status) =>
      _db.from('items').update({'status': status}).inFilter('id', itemIds);

  @override
  Future<void> deleteItem(Item item) async {
    final imgs = await _db.from('item_images').select('cutout_path, original_path').eq('item_id', item.id);
    final paths = [
      for (final r in imgs) ...[r['cutout_path'], r['original_path']].whereType<String>()
    ];
    if (paths.isNotEmpty) await _db.storage.from(Config.bucket).remove(paths);
    await _db.from('items').delete().eq('id', item.id);
  }

  @override
  Future<String?> imageUrl(String path) async {
    final cached = _urlCache[path];
    if (cached != null && cached.$2.isAfter(DateTime.now())) return cached.$1;
    final url = await _db.storage.from(Config.bucket).createSignedUrl(path, 3600);
    _urlCache[path] = (url, DateTime.now().add(const Duration(minutes: 50)));
    return url;
  }

  @override
  Future<List<Outfit>> outfits() async {
    final rows = await _db
        .from('outfits')
        .select('*, outfit_items(item_id, layer_order)')
        .order('created_at', ascending: false);
    return [for (final r in rows) Outfit.fromRow(r)];
  }

  @override
  Future<Outfit> saveOutfit({String? id, String? name, required List<String> itemIds, String source = 'user',
      String? occasion, int? formality, Map<String, dynamic> layout = const {}}) async {
    final row = {
      'owner_id': userId,
      'name': name,
      'source': source,
      'occasion': occasion,
      'formality': formality,
      'layout': layout,
    };
    final String outfitId;
    if (id == null) {
      outfitId = (await _db.from('outfits').insert(row).select('id').single())['id'] as String;
    } else {
      await _db.from('outfits').update(row).eq('id', id);
      await _db.from('outfit_items').delete().eq('outfit_id', id);
      outfitId = id;
    }
    await _db.from('outfit_items').insert([
      for (var i = 0; i < itemIds.length; i++)
        {'outfit_id': outfitId, 'item_id': itemIds[i], 'owner_id': userId, 'layer_order': i}
    ]);
    return Outfit(id: outfitId, name: name, source: source, occasion: occasion, formality: formality,
        layout: layout, itemIds: itemIds);
  }

  @override
  Future<void> deleteOutfit(String id) => _db.from('outfits').delete().eq('id', id);

  @override
  Future<List<WearLog>> wearLogs(DateTime from, DateTime to) async {
    final rows = await _db
        .from('wear_logs')
        .select('*, outfits(formality, outfit_items(item_id)), events(series_id)')
        .gte('date', isoDate(from))
        .lte('date', isoDate(to))
        .order('date');
    return [for (final r in rows) WearLog.fromRow(r)];
  }

  @override
  Future<void> logWear(String outfitId, DateTime date, {bool worn = true, bool? liked}) =>
      _db.from('wear_logs').upsert({
        'owner_id': userId,
        'outfit_id': outfitId,
        'date': isoDate(date),
        'worn': worn,
        'liked': liked,
      }, onConflict: 'owner_id,outfit_id,date');

  @override
  Future<void> deleteWear(String wearLogId) => _db.from('wear_logs').delete().eq('id', wearLogId);

  @override
  Future<Map<String, WearStats>> wearStats() async {
    final rows = await _db.from('item_wear_stats').select();
    return {
      for (final r in rows)
        r['item_id'] as String: WearStats(
          timesWorn: (r['times_worn'] as int?) ?? 0,
          lastWorn: r['last_worn'] == null ? null : DateTime.parse(r['last_worn'] as String),
          costPerWear: (r['cost_per_wear'] as num?)?.toDouble(),
        )
    };
  }

  @override
  Future<void> deleteAllData() async {
    final storage = _db.storage.from(Config.bucket);
    for (final folder in ['cutouts', 'originals']) {
      while (true) {
        final files = await storage.list(path: '$userId/$folder', searchOptions: const SearchOptions(limit: 100));
        if (files.isEmpty) break;
        await storage.remove([for (final f in files) '$userId/$folder/${f.name}']);
      }
    }
    // Rows cascade from items, outfits and events.
    await _db.from('wear_logs').delete().eq('owner_id', userId);
    await _db.from('outfits').delete().eq('owner_id', userId);
    await _db.from('items').delete().eq('owner_id', userId);
    await _db.from('sets').delete().eq('owner_id', userId);
    await _db.from('events').delete().eq('owner_id', userId);
  }
}
