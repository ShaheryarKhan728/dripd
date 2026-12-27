import 'dart:convert';
import 'dart:typed_data';

import 'package:dripd/logic/day_context.dart';
import 'package:dripd/models/item.dart';
import 'package:dripd/models/outfit.dart';
import 'package:dripd/models/profile.dart';
import 'package:dripd/models/style.dart';
import 'package:dripd/services/ai_client.dart';
import 'package:dripd/services/device.dart';
import 'package:dripd/services/repo.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Item item(String id, String category, String role, {String status = 'clean'}) =>
    Item(id: id, closetId: 'c1', category: category, role: role, colours: const ['white'], status: status);

class FakeRepo implements Repo {
  FakeRepo({List<Item>? items}) : itemList = items ?? [];
  final List<Item> itemList;
  final outfitList = <Outfit>[];
  final wears = <WearLog>[];
  Profile prof = Profile(id: 'u1', displayName: 'Sana', onboardedAt: DateTime(2026));
  StyleProfile sty = StyleProfile(wardrobes: ['womenswear']);

  @override
  String get userId => 'u1';
  @override
  Future<Profile> profile() async => prof;
  @override
  Future<void> saveProfile(Profile p) async => prof = p;
  @override
  Future<StyleProfile> style() async => sty;
  @override
  Future<void> saveStyle(StyleProfile s) async => sty = s;
  @override
  Future<String> mainClosetId() async => 'c1';
  @override
  Future<List<Item>> items() async => itemList;
  @override
  Future<void> addItems(List<NewItem> items, {bool asSet = false}) async =>
      itemList.addAll(items.map((n) => n.item));
  @override
  Future<void> updateItem(Item item) async {}
  @override
  Future<void> setStatus(List<String> itemIds, String status) async {}
  @override
  Future<void> deleteItem(Item item) async => itemList.remove(item);
  @override
  Future<String?> imageUrl(String path) async => null;
  @override
  Future<List<Outfit>> outfits() async => outfitList;
  @override
  Future<Outfit> saveOutfit({String? id, String? name, required List<String> itemIds, String source = 'user',
      String? occasion, int? formality, Map<String, dynamic> layout = const {}}) async {
    final o = Outfit(id: 'o${outfitList.length + 1}', name: name, source: source, itemIds: itemIds);
    outfitList.add(o);
    return o;
  }

  @override
  Future<void> deleteOutfit(String id) async => outfitList.removeWhere((o) => o.id == id);
  @override
  Future<List<WearLog>> wearLogs(DateTime from, DateTime to) async =>
      wears.where((w) => !w.date.isBefore(from) && !w.date.isAfter(to)).toList();
  @override
  Future<void> logWear(String outfitId, DateTime date, {bool worn = true, bool? liked}) async {
    final o = outfitList.firstWhere((o) => o.id == outfitId);
    wears.add(WearLog(id: 'w${wears.length}', outfitId: outfitId, date: date, worn: worn, liked: liked,
        itemIds: o.itemIds));
  }

  @override
  Future<void> deleteWear(String wearLogId) async => wears.removeWhere((w) => w.id == wearLogId);
  @override
  Future<Map<String, WearStats>> wearStats() async => {};
  @override
  Future<void> deleteAllData() async => itemList.clear();
}

class FakeDevice implements Device {
  FakeDevice({this.events = const [], this.loc});
  final List<CalendarEntry> events;
  final (double, double)? loc;
  String? reminder;

  @override
  Future<List<CalendarEntry>> eventsOn(DateTime day) async => events;
  @override
  Future<(double, double)?> location() async => loc;
  @override
  Future<String> timezone() async => 'Asia/Karachi';
  @override
  Future<void> scheduleMorningReminder(String hhmm) async => reminder = hhmm;
  @override
  Future<void> cancelReminders() async => reminder = null;
}

/// An AI client backed by a mock HTTP server. Records every request.
class FakeAi {
  final requests = <http.Request>[];
  List<List<String>> outfits = [];
  Map<String, dynamic>? weather = {'temp_c': 34.0, 'feels_like_c': 38.0, 'precipitation_mm': 0, 'wind_ms': 2};

  late final AiClient client = AiClient(
    baseUrl: 'https://ai.test',
    token: () => 'tok',
    httpClient: MockClient((req) async {
      requests.add(req);
      final p = req.url.path;
      if (p == '/v1/weather') {
        return weather == null ? http.Response('{"detail":"down"}', 503) : http.Response(jsonEncode(weather), 200);
      }
      if (p == '/v1/outfits/suggest') {
        return http.Response(
            jsonEncode({
              'outfits': [
                for (final o in outfits) {'item_ids': o, 'score': 5.0, 'reasons': ['Colours work together'],
                  'notes': []}
              ],
              'empty_reason': outfits.isEmpty ? 'No clean bottom available.' : null,
            }),
            200);
      }
      if (p == '/v1/outfits/validate') return http.Response('{"ok":true,"problems":[]}', 200);
      if (p == '/v1/items/analyze') {
        return http.Response(
            jsonEncode({
              'garments': [
                {
                  'cutout_png_b64': base64Encode(Uint8List.fromList([1, 2, 3])),
                  'guesses': {
                    'category': [{'value': 'kameez', 'score': 0.7}, {'value': 'kurti', 'score': 0.2}],
                    'colours': [{'value': 'pink', 'score': 0.8}],
                  },
                  'embedding': [0.1, 0.2],
                }
              ],
              'model_versions': {'tagger': 'fake'},
            }),
            200);
      }
      return http.Response('not found', 404);
    }),
  );

  Map<String, dynamic> lastJson(String path) =>
      jsonDecode(requests.lastWhere((r) => r.url.path == path).body) as Map<String, dynamic>;
}
