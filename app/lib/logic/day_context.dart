import '../models/style.dart';

/// An event from the phone calendar or added by hand.
class CalendarEntry {
  const CalendarEntry({required this.title, required this.start, this.id, this.occasion, this.seriesId});
  final String? id;
  final String title;
  final DateTime start;
  final String? occasion;
  final String? seriesId;
}

/// What the day asks for: the dress code, plus an occasion if an event sets one.
class DayContext {
  const DayContext({required this.dressCode, this.occasion, this.event});
  final String dressCode;
  final String? occasion;
  final CalendarEntry? event;

  String get label => occasion ?? dressCode;
}

// Words in event titles that name an occasion, most formal first. English and
// common Roman Urdu spellings.
const _occasionWords = <String, List<String>>{
  'baraat': ['baraat', 'barat', 'baarat'],
  'walima': ['walima', 'valima'],
  'nikah': ['nikah', 'nikkah', 'nikaah'],
  'wedding': ['wedding', 'shaadi', 'shadi'],
  'mehndi': ['mehndi', 'mehendi', 'mayun', 'mayoun'],
  'prom': ['prom'],
  'eid': ['eid'],
  'diwali': ['diwali'],
  'christmas': ['christmas', 'xmas'],
  'new_year': ['new year'],
  'party': ['party', 'birthday', 'dinner'],
  'dholki': ['dholki', 'dholak'],
  'chaand_raat': ['chaand raat', 'chand raat'],
  'funeral': ['funeral', 'janaza', 'janazah', 'qul', 'soyem'],
};

// Words that change the dress code without being an occasion.
const _dressCodeWords = <String, List<String>>{
  'formal': ['gala', 'black tie', 'award'],
  'office': ['interview', 'client', 'presentation', 'board meeting', 'pitch'],
  'jummah': ['jummah', 'jumma', 'juma'],
};

const _formalityRank = {
  'baraat': 10, 'walima': 9, 'nikah': 9, 'wedding': 9, 'prom': 8, 'mehndi': 7, 'eid': 7,
  'diwali': 6, 'new_year': 6, 'christmas': 5, 'party': 4, 'dholki': 4, 'chaand_raat': 3, 'funeral': 3,
};

String? occasionFromTitle(String title) {
  final t = title.toLowerCase();
  for (final entry in _occasionWords.entries) {
    for (final w in entry.value) {
      if (RegExp('\\b${RegExp.escape(w)}\\b').hasMatch(t)) return entry.key;
    }
  }
  return null;
}

String? dressCodeFromTitle(String title) {
  final t = title.toLowerCase();
  for (final entry in _dressCodeWords.entries) {
    if (entry.value.any((w) => RegExp('\\b${RegExp.escape(w)}\\b').hasMatch(t))) return entry.key;
  }
  return null;
}

/// Decide the day: the most formal occasion among today's events wins; else a
/// dress-code word in an event title; else the user's setting for the weekday.
DayContext decideDay(DateTime day, StyleProfile style, List<CalendarEntry> events) {
  final today = events.where((e) => _sameDay(e.start, day)).toList();
  CalendarEntry? best;
  String? bestOccasion;
  for (final e in today) {
    final occ = e.occasion ?? occasionFromTitle(e.title);
    if (occ == null) continue;
    if (bestOccasion == null || (_formalityRank[occ] ?? 0) > (_formalityRank[bestOccasion] ?? 0)) {
      best = e;
      bestOccasion = occ;
    }
  }
  final base = style.dressCodeFor(day);
  if (bestOccasion != null) return DayContext(dressCode: base, occasion: bestOccasion, event: best);
  for (final e in today) {
    final code = dressCodeFromTitle(e.title);
    if (code != null) return DayContext(dressCode: code, event: e);
  }
  return DayContext(dressCode: base);
}

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
