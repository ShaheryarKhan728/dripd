import 'package:dripd/logic/closet_filter.dart';
import 'package:dripd/models/item.dart';
import 'package:dripd/models/outfit.dart';
import 'package:dripd/models/taxonomy.dart';
import 'package:dripd/models/weather.dart';
import 'package:dripd/screens/outfit_builder_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('taxonomy asset loads with desi and Western categories', () async {
    final t = await Taxonomy.load();
    expect(t.category('kameez')!.role, 'top');
    expect(t.category('sherwani')!.role, 'layer');
    expect(t.forRole('top', ['menswear']).first.wardrobes, contains('menswear'));
    expect(t.forRole('top', ['womenswear']).first.wardrobes, contains('womenswear'));
  });

  test('item row round trip and vector parsing', () {
    final i = Item.fromRow({
      'id': 'a', 'closet_id': 'c', 'category': 'kurta', 'role': 'top', 'colours': ['white'], 'price': 2500,
      'item_images': [{'cutout_path': 'u/c.png', 'embedding': '[0.5,-0.25]'}],
    });
    expect(i.embedding, [0.5, -0.25]);
    expect(i.cutoutPath, 'u/c.png');
    expect(i.toRow()['price'], 2500.0);
    expect(i.toAi()['embedding'], [0.5, -0.25]);
    expect(vectorLiteral([1, 2.5]), '[1.0,2.5]');
  });

  test('wear log reads its outfit items and event series', () {
    final w = WearLog.fromRow({
      'id': 'w', 'outfit_id': 'o', 'date': '2026-12-01', 'worn': true, 'event_id': 'e1',
      'outfits': {'formality': 5, 'outfit_items': [{'item_id': 'a'}, {'item_id': 'b'}]},
      'events': {'series_id': 'wedding-1'},
    });
    expect(w.itemIds, ['a', 'b']);
    expect(w.toAi(), {'item_ids': ['a', 'b'], 'worn_on': '2026-12-01', 'liked': null,
      'event_group': 'wedding-1', 'formality': 5});
  });

  test('closet filter', () {
    final items = [item('1', 'kurta', 'top'), item('2', 'jeans', 'bottom', status: 'laundry')];
    expect(const ClosetFilter(role: 'top').apply(items).map((i) => i.id), ['1']);
    expect(const ClosetFilter(status: 'laundry').apply(items).map((i) => i.id), ['2']);
    expect(const ClosetFilter(role: 'top').copyWith(clearRole: true).apply(items).length, 2);
  });

  test('weather text in °C and °F', () {
    const w = DayWeather(tempC: 34, feelsLikeC: 39, precipitationMm: 2);
    expect(w.describe(fahrenheit: false), '34°C, feels 39°C, rain likely');
    expect(w.describe(fahrenheit: true), '93°F, feels 102°F, rain likely');
  });

  test('builder places pieces by role', () {
    expect(Placement.forRole('shoes').y, greaterThan(Placement.forRole('bottom').y));
    expect(Placement.fromJson(Placement.forRole('top').toJson()).x, Placement.forRole('top').x);
  });
}
