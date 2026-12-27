import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app_state.dart';
import 'style_forms.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _dirty = false;

  void _changed() => setState(() => _dirty = true);

  Future<void> _save(AppState app) async {
    await app.saveProfile(app.profile!, app.style);
    await app.device.scheduleMorningReminder(app.style.reminderTime);
    if (mounted) {
      setState(() => _dirty = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved')));
    }
  }

  Future<void> _deleteData(AppState app) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete all my closet data?'),
        content: const Text('Every item, photo, outfit and calendar entry is deleted for good. '
            'Your account stays so you can start again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete everything')),
        ],
      ),
    );
    if (ok != true) return;
    await app.repo.deleteAllData();
    await app.load();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final t = Theme.of(context).textTheme;
    Widget heading(String s) => Padding(padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Text(s, style: t.titleMedium));
    return Scaffold(
      appBar: AppBar(title: const Text('Settings'), actions: [
        TextButton(onPressed: _dirty ? () => _save(app) : null, child: const Text('Save')),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('Plan: ${app.profile!.plan[0].toUpperCase()}${app.profile!.plan.substring(1)}'),
        heading('About you'),
        AboutYouForm(profile: app.profile!, onChanged: _changed),
        heading('Wardrobe'),
        WardrobeForm(style: app.style, onChanged: _changed),
        heading('Comfort settings'),
        ModestyForm(style: app.style, onChanged: _changed),
        heading('Your week'),
        WeekForm(style: app.style, country: app.profile!.country, onChanged: _changed),
        heading('Reminders'),
        ReminderForm(style: app.style, onChanged: _changed),
        heading('Location'),
        OutlinedButton.icon(
          icon: const Icon(Icons.my_location),
          label: const Text('Update my home location'),
          onPressed: () async {
            final loc = await app.device.location();
            if (loc == null) return;
            app.profile!
              ..homeLat = double.parse(loc.$1.toStringAsFixed(2))
              ..homeLon = double.parse(loc.$2.toStringAsFixed(2));
            _changed();
          },
        ),
        heading('Account'),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.logout),
          title: const Text('Sign out'),
          onTap: () async {
            await app.device.cancelReminders();
            await Supabase.instance.client.auth.signOut();
            if (context.mounted) Navigator.pop(context);
          },
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.delete_forever_outlined),
          title: const Text('Delete all my closet data'),
          onTap: () => _deleteData(app),
        ),
        const SizedBox(height: 24),
        Text('Weather data from MET Norway (CC BY 4.0).', style: t.bodySmall),
      ]),
    );
  }
}
