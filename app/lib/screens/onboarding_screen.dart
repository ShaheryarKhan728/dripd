import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models/profile.dart';
import '../models/style.dart';
import 'style_forms.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final Profile _profile;
  late final StyleProfile _style;
  int _step = 0;
  bool _busy = false;
  String? _locationNote;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _profile = app.profile!;
    _style = app.style;
    if (_style.weekdayDressCodes.isEmpty) {
      _style.weekdayDressCodes = {
        for (final d in weekdays) d: d == 'sat' || d == 'sun' ? 'casual' : 'office',
      };
    }
  }

  void _changed() => setState(() {});

  bool get _canContinue => switch (_step) {
        0 => _profile.birthYear != null && (_profile.displayName ?? '').isNotEmpty,
        1 => _style.wardrobes.isNotEmpty,
        _ => true,
      };

  Future<void> _useLocation() async {
    final loc = await context.read<AppState>().device.location();
    setState(() {
      if (loc == null) {
        final c = countryFor(_profile.country);
        _locationNote = "Couldn't get your location. Weather will use ${c.city} until you allow it in settings.";
      } else {
        _profile
          ..homeLat = double.parse(loc.$1.toStringAsFixed(2))
          ..homeLon = double.parse(loc.$2.toStringAsFixed(2));
        _locationNote = 'Got it. Weather will be for where you are.';
      }
    });
  }

  Future<void> _finish() async {
    setState(() => _busy = true);
    final app = context.read<AppState>();
    _profile.onboardedAt = DateTime.now();
    if (_profile.homeLat == null) {
      final c = countryFor(_profile.country);
      _profile.city ??= c.city;
    }
    try {
      await app.saveProfile(_profile, _style);
      await app.device.scheduleMorningReminder(_style.reminderTime);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Couldn't save: $e")));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final steps = <(String, String, Widget)>[
      ('Welcome', 'A few questions so suggestions fit you.', AboutYouForm(profile: _profile, onChanged: _changed)),
      ('Your wardrobe', 'Which clothes should Dripd start with?', WardrobeForm(style: _style, onChanged: _changed)),
      ('Your style', 'Skip any you like.', QuizForm(style: _style, onChanged: _changed)),
      ('Your comfort settings', 'Dripd will never suggest anything outside these.',
          ModestyForm(style: _style, onChanged: _changed)),
      ('Your week', 'What does each day usually need?',
          WeekForm(style: _style, country: _profile.country, onChanged: _changed)),
      (
        'Weather and reminders',
        'Outfits follow your local forecast.',
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          OutlinedButton.icon(
              onPressed: _useLocation, icon: const Icon(Icons.my_location), label: const Text('Use my location')),
          if (_locationNote != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_locationNote!)),
          const SizedBox(height: 16),
          ReminderForm(style: _style, onChanged: _changed),
        ]),
      ),
    ];
    final (title, subtitle, body) = steps[_step];
    final last = _step == steps.length - 1;
    return Scaffold(
      appBar: AppBar(
        leading: _step == 0 ? null : BackButton(onPressed: () => setState(() => _step--)),
        title: Text('Step ${_step + 1} of ${steps.length}'),
      ),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          LinearProgressIndicator(value: (_step + 1) / steps.length),
          const SizedBox(height: 20),
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(subtitle),
          const SizedBox(height: 16),
          body,
        ]),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: !_canContinue || _busy ? null : (last ? _finish : () => setState(() => _step++)),
            child: Text(last ? 'Start adding clothes' : 'Continue'),
          ),
        ),
      ),
    );
  }
}
