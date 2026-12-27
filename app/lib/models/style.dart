const weekdays = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
const weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

class StyleProfile {
  StyleProfile({
    this.wardrobes = const [],
    this.minSleeve = 'sleeveless',
    this.dupatta = 'optional',
    this.allowShorts = true,
    this.hijabAlways = false,
    Map<String, dynamic>? quiz,
    Map<String, String>? weekdayDressCodes,
    this.repeatDays = 3,
    this.reminderTime = '07:30',
  })  : quiz = quiz ?? {},
        weekdayDressCodes = weekdayDressCodes ?? {};

  List<String> wardrobes;
  String minSleeve;
  String dupatta;
  bool allowShorts;
  bool hijabAlways;
  Map<String, dynamic> quiz;
  Map<String, String> weekdayDressCodes;
  int repeatDays;
  String reminderTime;

  String dressCodeFor(DateTime day) => weekdayDressCodes[weekdays[day.weekday - 1]] ?? 'casual';

  factory StyleProfile.fromRow(Map<String, dynamic> r) => StyleProfile(
        wardrobes: List<String>.from((r['wardrobes'] as List?) ?? const []),
        minSleeve: (r['min_sleeve'] as String?) ?? 'sleeveless',
        dupatta: (r['dupatta'] as String?) ?? 'optional',
        allowShorts: (r['allow_shorts'] as bool?) ?? true,
        hijabAlways: (r['hijab_always'] as bool?) ?? false,
        quiz: Map<String, dynamic>.from((r['quiz'] as Map?) ?? const {}),
        weekdayDressCodes: Map<String, String>.from((r['weekday_dress_codes'] as Map?) ?? const {}),
        repeatDays: (r['repeat_days'] as int?) ?? 3,
        reminderTime: ((r['reminder_time'] as String?) ?? '07:30').substring(0, 5),
      );

  Map<String, dynamic> toRow() => {
        'wardrobes': wardrobes,
        'min_sleeve': minSleeve,
        'dupatta': dupatta,
        'allow_shorts': allowShorts,
        'hijab_always': hijabAlways,
        'quiz': quiz,
        'weekday_dress_codes': weekdayDressCodes,
        'repeat_days': repeatDays,
        'reminder_time': reminderTime,
      };

  Map<String, dynamic> modestyJson() => {
        'min_sleeve': minSleeve,
        'dupatta': dupatta,
        'allow_shorts': allowShorts,
        'hijab_always': hijabAlways,
      };
}
