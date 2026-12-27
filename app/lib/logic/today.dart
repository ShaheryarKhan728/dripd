import '../models/item.dart';
import '../models/outfit.dart';
import '../models/profile.dart';
import '../models/style.dart';
import '../models/weather.dart';
import '../services/ai_client.dart';
import '../services/device.dart';
import '../services/repo.dart';
import 'day_context.dart';

class TodayPlan {
  TodayPlan({required this.day, required this.context, this.weather, this.placeName, this.suggestions = const [],
      this.emptyReason, this.wornToday});
  final DateTime day;
  final DayContext context;
  final DayWeather? weather;
  final String? placeName;
  final List<Suggestion> suggestions;
  final String? emptyReason;
  // An outfit already logged for today, if any.
  final WearLog? wornToday;
}

/// Gathers weather, calendar and history, then asks the engine for outfits.
class TodayPlanner {
  TodayPlanner({required this.repo, required this.ai, required this.device});
  final Repo repo;
  final AiClient ai;
  final Device device;

  Future<(double, double, String?)> _where(Profile p) async {
    final here = await device.location();
    if (here != null) return (here.$1, here.$2, null);
    if (p.homeLat != null && p.homeLon != null) return (p.homeLat!, p.homeLon!, p.city);
    final c = countryFor(p.country);
    return (c.defaultLat, c.defaultLon, c.city);
  }

  Map<String, dynamic> request({
    required DateTime day,
    required List<Item> items,
    required StyleProfile style,
    required DayContext ctx,
    required List<WearLog> history,
    DayWeather? weather,
    int count = 3,
  }) =>
      {
        'items': [for (final i in items) i.toAi()],
        'on': isoDate(day),
        'dress_code': ctx.dressCode,
        'occasion': ctx.occasion,
        'event_group': ctx.event?.seriesId,
        'weather': weather?.toJson(),
        'modesty': style.modestyJson(),
        'history': [for (final h in history.where((h) => h.worn)) h.toAi()],
        'repeat_days': style.repeatDays,
        'count': count,
      };

  Future<TodayPlan> plan({
    required DateTime day,
    required Profile profile,
    required StyleProfile style,
    required List<Item> items,
    DayContext? override,
  }) async {
    final eventsF = device.eventsOn(day);
    final whereF = _where(profile);
    final historyF = repo.wearLogs(day.subtract(const Duration(days: 60)), day);
    final events = await eventsF;
    final ctx = override ?? decideDay(day, style, events);
    final (lat, lon, place) = await whereF;
    final tz = await device.timezone();
    final weather = await ai.weather(lat, lon, isoDate(day), tz);
    final history = await historyF;
    final todays = history.where((h) => isoDate(h.date) == isoDate(day) && h.worn).toList();
    final past = history.where((h) => isoDate(h.date) != isoDate(day)).toList();
    final result = await ai.suggest(request(
        day: day, items: items, style: style, ctx: ctx, history: past, weather: weather));
    return TodayPlan(
      day: day,
      context: ctx,
      weather: weather,
      placeName: place,
      suggestions: result.outfits,
      emptyReason: result.emptyReason,
      wornToday: todays.isEmpty ? null : todays.last,
    );
  }

  /// Save the suggestion as an outfit (reusing an identical one) and log it.
  Future<Outfit> wear(Suggestion s, TodayPlan plan, List<Outfit> existing, {int? formality}) async {
    final key = (s.itemIds.toList()..sort()).join(',');
    final match = existing.where((o) => (o.itemIds.toList()..sort()).join(',') == key);
    final outfit = match.isNotEmpty
        ? match.first
        : await repo.saveOutfit(
            itemIds: s.itemIds, source: 'daily', occasion: plan.context.occasion, formality: formality);
    await repo.logWear(outfit.id, plan.day, liked: true);
    return outfit;
  }
}
