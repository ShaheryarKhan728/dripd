import 'package:material_ui/material_ui.dart';

import '../models/profile.dart';
import '../models/style.dart';
import '../models/taxonomy.dart';
import '../widgets/pickers.dart';

/// Pieces of the style profile, shared by onboarding and settings. Each edits
/// the objects in place and calls [onChanged].

class AboutYouForm extends StatelessWidget {
  const AboutYouForm({super.key, required this.profile, required this.onChanged});
  final Profile profile;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final thisYear = DateTime.now().year;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextFormField(
        initialValue: profile.displayName,
        decoration: const InputDecoration(labelText: 'Your name', border: OutlineInputBorder()),
        onChanged: (v) {
          profile.displayName = v.trim();
          onChanged();
        },
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<int>(
        initialValue: profile.birthYear,
        decoration: const InputDecoration(labelText: 'Year you were born', border: OutlineInputBorder()),
        items: [
          for (var y = thisYear - 13; y >= thisYear - 100; y--) DropdownMenuItem(value: y, child: Text('$y'))
        ],
        onChanged: (v) {
          profile.birthYear = v;
          onChanged();
        },
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: profile.country,
        decoration: const InputDecoration(labelText: 'Country', border: OutlineInputBorder()),
        items: [for (final c in countries) DropdownMenuItem(value: c.code, child: Text(c.name))],
        onChanged: (v) {
          if (v == null) return;
          final c = countryFor(v);
          profile
            ..country = c.code
            ..units = c.units
            ..timezone = c.timezone;
          onChanged();
        },
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Larger text'),
        value: profile.largeText,
        onChanged: (v) {
          profile.largeText = v;
          onChanged();
        },
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Temperatures in °F'),
        value: profile.units == 'imperial',
        onChanged: (v) {
          profile.units = v ? 'imperial' : 'metric';
          onChanged();
        },
      ),
    ]);
  }
}

class WardrobeForm extends StatelessWidget {
  const WardrobeForm({super.key, required this.style, required this.onChanged});
  final StyleProfile style;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final options = {
      'menswear': ('Menswear', 'Kurta shalwar, waistcoats, shirts, chinos, sherwanis'),
      'womenswear': ('Womenswear', 'Kameez, dupattas, kurtis, dresses, sarees, abayas'),
    };
    return Column(children: [
      for (final e in options.entries)
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(e.value.$1),
          subtitle: Text(e.value.$2),
          value: style.wardrobes.contains(e.key),
          onChanged: (on) {
            style.wardrobes = on == true
                ? {...style.wardrobes, e.key}.toList()
                : style.wardrobes.where((w) => w != e.key).toList();
            onChanged();
          },
        ),
      const Text('Pick both if you manage clothes for more than one person, or wear both.'),
    ]);
  }
}

// The style quiz. Plain words, no trend push; answers only shape suggestions.
const quizQuestions = <String, (String, List<String>)>{
  'mix': ('How often do you wear desi clothes?', ['mostly_desi', 'half_and_half', 'mostly_western']),
  'feel': ('Which sounds most like you?', ['classic', 'simple', 'traditional', 'trendy', 'sporty', 'fusion']),
  'colours': ('Colours you reach for', ['neutrals', 'pastels', 'brights', 'darks', 'earth_tones']),
  'fit': ('How do you like clothes to fit?', ['fitted', 'regular', 'loose']),
};

class QuizForm extends StatelessWidget {
  const QuizForm({super.key, required this.style, required this.onChanged});
  final StyleProfile style;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final q in quizQuestions.entries)
          Section(
            q.value.$1,
            ChoiceChips(
              options: q.value.$2,
              value: style.quiz[q.key] as String?,
              onChanged: (v) {
                style.quiz = {...style.quiz, q.key: v};
                onChanged();
              },
            ),
          ),
      ]);
}

class ModestyForm extends StatelessWidget {
  const ModestyForm({super.key, required this.style, required this.onChanged});
  final StyleProfile style;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Section(
          'Shortest sleeves you want suggested',
          ChoiceChips(
            options: const ['sleeveless', 'short', 'elbow', 'three_quarter', 'full'],
            labels: const {'sleeveless': 'Any', 'three_quarter': 'Three-quarter'},
            value: style.minSleeve,
            onChanged: (v) {
              style.minSleeve = v;
              onChanged();
            },
          ),
        ),
        Section(
          'Dupatta with desi outfits',
          ChoiceChips(
            options: const ['always', 'optional', 'never'],
            labels: const {'optional': 'When it suits'},
            value: style.dupatta,
            onChanged: (v) {
              style.dupatta = v;
              onChanged();
            },
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Suggest shorts'),
          value: style.allowShorts,
          onChanged: (v) {
            style.allowShorts = v;
            onChanged();
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Always include a hijab'),
          value: style.hijabAlways,
          onChanged: (v) {
            style.hijabAlways = v;
            onChanged();
          },
        ),
      ]);
}

/// Dress codes offered per country (Jummah and home only where they fit).
List<String> dressCodesFor(String country) => switch (country) {
      'PK' => ['office', 'university', 'school', 'jummah', 'casual', 'home'],
      'GB' => ['office', 'smart_casual', 'university', 'casual', 'jummah'],
      'AU' => ['office', 'smart_casual', 'university', 'beach_casual', 'casual', 'jummah'],
      _ => ['office', 'business_casual', 'school', 'casual', 'jummah'],
    };

class WeekForm extends StatelessWidget {
  const WeekForm({super.key, required this.style, required this.country, required this.onChanged});
  final StyleProfile style;
  final String country;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final codes = dressCodesFor(country);
    return Column(children: [
      for (var i = 0; i < 7; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            SizedBox(width: 110, child: Text(weekdayNames[i])),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: codes.contains(style.weekdayDressCodes[weekdays[i]])
                    ? style.weekdayDressCodes[weekdays[i]]
                    : 'casual',
                isDense: true,
                items: [for (final c in codes) DropdownMenuItem(value: c, child: Text(pretty(c)))],
                onChanged: (v) {
                  style.weekdayDressCodes = {...style.weekdayDressCodes, weekdays[i]: v ?? 'casual'};
                  onChanged();
                },
              ),
            ),
          ]),
        ),
    ]);
  }
}

class ReminderForm extends StatelessWidget {
  const ReminderForm({super.key, required this.style, required this.onChanged});
  final StyleProfile style;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final parts = style.reminderTime.split(':').map(int.parse).toList();
    final time = TimeOfDay(hour: parts[0], minute: parts[1]);
    return Column(children: [
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Morning outfit reminder'),
        subtitle: Text(time.format(context)),
        trailing: const Icon(Icons.schedule),
        onTap: () async {
          final picked = await showTimePicker(context: context, initialTime: time);
          if (picked == null) return;
          style.reminderTime =
              '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
          onChanged();
        },
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text("Don't repeat clothes for"),
        trailing: DropdownButton<int>(
          value: style.repeatDays,
          items: [for (final d in [0, 1, 2, 3, 5, 7, 10, 14]) DropdownMenuItem(value: d, child: Text('$d days'))],
          onChanged: (v) {
            style.repeatDays = v ?? 3;
            onChanged();
          },
        ),
      ),
    ]);
  }
}
