import 'package:dripd/logic/day_context.dart';
import 'package:dripd/logic/today.dart';
import 'package:dripd/models/outfit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  final day = DateTime(2026, 12, 28);
  final closet = [item('k', 'kameez', 'top'), item('s', 'shalwar', 'bottom'), item('d', 'dupatta', 'drape')];

  test('plan sends closet, weather, day and history to the engine', () async {
    final repo = FakeRepo(items: closet);
    repo.wears.add(WearLog(id: 'w', outfitId: 'o', date: day.subtract(const Duration(days: 1)), itemIds: ['k']));
    final ai = FakeAi()..outfits = [['k', 's', 'd']];
    final device = FakeDevice(events: [CalendarEntry(title: 'Mehndi night', start: day.add(const Duration(hours: 19)))]);
    final plan = await TodayPlanner(repo: repo, ai: ai.client, device: device)
        .plan(day: day, profile: repo.prof, style: repo.sty, items: closet);

    expect(plan.context.occasion, 'mehndi');
    expect(plan.weather!.tempC, 34);
    expect(plan.placeName, 'Lahore', reason: 'no location shared: country default');
    expect(plan.suggestions.single.itemIds, ['k', 's', 'd']);
    final sent = ai.lastJson('/v1/outfits/suggest');
    expect(sent['occasion'], 'mehndi');
    expect(sent['on'], '2026-12-28');
    expect((sent['items'] as List).length, 3);
    expect((sent['history'] as List).single['item_ids'], ['k']);
    expect(sent['weather']['temp_c'], 34.0);
    final w = ai.requests.firstWhere((r) => r.url.path == '/v1/weather');
    expect(w.url.queryParameters['tz'], 'Asia/Karachi');
    expect(w.headers['Authorization'], 'Bearer tok');
  });

  test('plan still works when the weather service is down', () async {
    final repo = FakeRepo(items: closet);
    final ai = FakeAi()
      ..weather = null
      ..outfits = [];
    final plan = await TodayPlanner(repo: repo, ai: ai.client, device: FakeDevice(loc: (24.86, 67.0)))
        .plan(day: day, profile: repo.prof, style: repo.sty, items: closet);
    expect(plan.weather, isNull);
    expect(plan.placeName, isNull);
    expect(plan.emptyReason, contains('bottom'));
  });

  test('wearing reuses an identical saved outfit and logs it', () async {
    final repo = FakeRepo(items: closet);
    final ai = FakeAi()..outfits = [['k', 's']];
    final planner = TodayPlanner(repo: repo, ai: ai.client, device: FakeDevice());
    final plan = await planner.plan(day: day, profile: repo.prof, style: repo.sty, items: closet);
    await planner.wear(plan.suggestions.first, plan, repo.outfitList);
    await planner.wear(plan.suggestions.first, plan, repo.outfitList);
    expect(repo.outfitList.length, 1);
    expect(repo.outfitList.single.source, 'daily');
    expect(repo.wears.length, 2);
    expect(repo.wears.first.liked, isTrue);
  });
}
