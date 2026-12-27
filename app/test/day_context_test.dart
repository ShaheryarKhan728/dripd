import 'package:dripd/logic/day_context.dart';
import 'package:dripd/models/style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final style = StyleProfile(weekdayDressCodes: {'mon': 'office', 'fri': 'jummah', 'sat': 'casual'});
  final monday = DateTime(2026, 12, 28);

  test('weekday setting is the default', () {
    expect(decideDay(monday, style, const []).dressCode, 'office');
    expect(decideDay(DateTime(2027, 1, 1), style, const []).dressCode, 'jummah');
    expect(decideDay(DateTime(2027, 1, 3), style, const []).dressCode, 'casual'); // unset sunday
  });

  test('event titles name occasions in English and Roman Urdu', () {
    expect(occasionFromTitle("Hamza's Barat"), 'baraat');
    expect(occasionFromTitle('Sara ki mehndi'), 'mehndi');
    expect(occasionFromTitle('Eid lunch at Nani'), 'eid');
    expect(occasionFromTitle('Janaza - Uncle'), 'funeral');
    expect(occasionFromTitle('Standup'), isNull);
    expect(occasionFromTitle('Seider tasting'), isNull, reason: 'whole words only');
  });

  test('most formal event of the day wins', () {
    final events = [
      CalendarEntry(title: 'Dholki at Aunty', start: monday.add(const Duration(hours: 10))),
      CalendarEntry(title: 'Walima', start: monday.add(const Duration(hours: 20))),
      CalendarEntry(title: 'Mehndi', start: monday.add(const Duration(days: 1))),
    ];
    final ctx = decideDay(monday, style, events);
    expect(ctx.occasion, 'walima');
    expect(ctx.event!.title, 'Walima');
    expect(ctx.dressCode, 'office');
  });

  test('dress-code words in a title change the code', () {
    final ctx = decideDay(DateTime(2027, 1, 2), style,
        [CalendarEntry(title: 'Job interview', start: DateTime(2027, 1, 2, 11))]);
    expect(ctx.dressCode, 'office');
    expect(ctx.occasion, isNull);
  });
}
