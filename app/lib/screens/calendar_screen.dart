import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models/outfit.dart';
import '../widgets/item_image.dart';
import '../widgets/month_grid.dart';

/// Month view of what was worn, and outfits planned for later days.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _focused = DateTime.now();
  DateTime _selected = DateTime.now();
  Map<String, List<WearLog>> _logs = {};
  int _outfitCount = -1;

  Future<void> _load() async {
    final app = context.read<AppState>();
    final first = DateTime(_focused.year, _focused.month - 1, 20);
    final last = DateTime(_focused.year, _focused.month + 1, 10);
    final logs = await app.repo.wearLogs(first, last);
    if (!mounted) return;
    setState(() {
      _logs = {};
      for (final l in logs) {
        _logs.putIfAbsent(isoDate(l.date), () => []).add(l);
      }
    });
  }

  Future<void> _plan(AppState app) async {
    final picked = await showModalBottomSheet<Outfit>(
      context: context,
      isScrollControlled: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        builder: (c, scroll) => GridView.count(
          controller: scroll,
          crossAxisCount: 3,
          padding: const EdgeInsets.all(8),
          children: [
            for (final o in app.outfits)
              InkWell(
                onTap: () => Navigator.pop(c, o),
                child: Card(child: OutfitCollage([for (final id in o.itemIds) ?app.itemsById[id]])),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    final future = _selected.isAfter(DateTime.now());
    await app.repo.logWear(picked.id, _selected, worn: !future);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (app.outfits.length != _outfitCount) {
      _outfitCount = app.outfits.length;
      _load();
    }
    final dayLogs = _logs[isoDate(_selected)] ?? const [];
    final outfitsById = {for (final o in app.outfits) o.id: o};
    return Scaffold(
      appBar: AppBar(title: const Text('Calendar')),
      floatingActionButton: app.outfits.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _plan(app),
              icon: const Icon(Icons.event_available),
              label: Text(_selected.isAfter(DateTime.now()) ? 'Plan outfit' : 'Log outfit'),
            ),
      body: ListView(children: [
        MonthGrid(
          month: _focused,
          selected: _selected,
          hasEntries: (d) => _logs.containsKey(isoDate(d)),
          onSelect: (d) => setState(() => _selected = d),
          onMonth: (m) {
            setState(() => _focused = m);
            _load();
          },
        ),
        const Divider(),
        if (dayLogs.isEmpty)
          const Padding(padding: EdgeInsets.all(24), child: Text('Nothing logged for this day.'))
        else
          for (final l in dayLogs)
            ListTile(
              leading: SizedBox(
                width: 56,
                child: OutfitCollage([for (final id in l.itemIds) ?app.itemsById[id]]),
              ),
              title: Text(outfitsById[l.outfitId]?.name ?? (l.worn ? 'Worn' : 'Planned')),
              subtitle: Text(l.worn ? 'Worn' : 'Planned'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (!l.worn && !_selected.isAfter(DateTime.now()))
                  TextButton(
                    onPressed: () async {
                      await app.repo.logWear(l.outfitId, l.date, worn: true);
                      await _load();
                    },
                    child: const Text('I wore it'),
                  ),
                IconButton(
                  tooltip: 'Remove',
                  icon: const Icon(Icons.close),
                  onPressed: () async {
                    await app.repo.deleteWear(l.id);
                    await _load();
                  },
                ),
              ]),
            ),
      ]),
    );
  }
}
