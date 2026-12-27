import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../logic/day_context.dart';
import '../logic/today.dart';
import '../models/item.dart';
import '../models/taxonomy.dart';
import '../services/ai_client.dart';
import '../widgets/item_image.dart';
import 'add_items_screen.dart';
import 'style_forms.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  Future<TodayPlan>? _plan;
  DayContext? _override;
  int _chosen = 0;
  bool _wearing = false;
  int _lastItemCount = -1;

  TodayPlanner _planner(AppState app) => TodayPlanner(repo: app.repo, ai: app.ai, device: app.device);

  void _load(AppState app) {
    final now = DateTime.now();
    _lastItemCount = app.items.length;
    _chosen = 0;
    _plan = _planner(app).plan(
      day: DateTime(now.year, now.month, now.day),
      profile: app.profile!,
      style: app.style,
      items: app.items,
      override: _override,
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (_plan == null || app.items.length != _lastItemCount) _load(app);
    return Scaffold(
      appBar: AppBar(title: const Text('Today')),
      body: RefreshIndicator(
        onRefresh: () async => setState(() => _load(app)),
        child: FutureBuilder<TodayPlan>(
          future: _plan,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return ListView(padding: const EdgeInsets.all(24), children: [
                const Text("Couldn't plan today's outfit."),
                Text('${snap.error}', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 12),
                FilledButton(onPressed: () => setState(() => _load(app)), child: const Text('Try again')),
              ]);
            }
            return _body(app, snap.data!);
          },
        ),
      ),
    );
  }

  Widget _body(AppState app, TodayPlan plan) {
    final t = Theme.of(context).textTheme;
    final byId = app.itemsById;
    final fahrenheit = app.profile?.fahrenheit ?? false;
    final header = <Widget>[
      Text(_greeting(app.profile?.displayName), style: t.headlineSmall),
      const SizedBox(height: 4),
      if (plan.weather != null)
        Text('${plan.placeName != null ? '${plan.placeName}: ' : ''}${plan.weather!.describe(fahrenheit: fahrenheit)}'),
      if (plan.context.event != null) Text('On today: ${plan.context.event!.title}'),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: ActionChip(
          avatar: const Icon(Icons.tune, size: 18),
          label: Text('Dressing for: ${pretty(plan.context.label)}'),
          onPressed: () => _pickDressCode(app, plan),
        ),
      ),
    ];

    if (app.items.length < 5) {
      return ListView(padding: const EdgeInsets.all(20), children: [
        ...header,
        const SizedBox(height: 24),
        const Text('Add a few tops, bottoms and shoes and your first outfit appears here.'),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddItemsScreen())),
          icon: const Icon(Icons.add_a_photo_outlined),
          label: const Text('Add clothes'),
        ),
      ]);
    }
    if (plan.suggestions.isEmpty) {
      return ListView(padding: const EdgeInsets.all(20), children: [
        ...header,
        const SizedBox(height: 24),
        Text(plan.emptyReason ?? 'Nothing fits today.'),
      ]);
    }
    final s = plan.suggestions[_chosen.clamp(0, plan.suggestions.length - 1)];
    final pieces = [for (final id in s.itemIds) ?byId[id]];
    final wornIds = plan.wornToday?.itemIds.toSet();
    final alreadyWorn = wornIds != null && wornIds.length == s.itemIds.length && wornIds.containsAll(s.itemIds);
    return ListView(padding: const EdgeInsets.all(20), children: [
      ...header,
      const SizedBox(height: 16),
      _OutfitCard(pieces: pieces),
      const SizedBox(height: 8),
      for (final r in s.reasons) Row(children: [const Icon(Icons.check, size: 16), const SizedBox(width: 6), Text(r)]),
      for (final n in s.notes) Row(children: [const Icon(Icons.info_outline, size: 16), const SizedBox(width: 6),
          Expanded(child: Text(n))]),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: alreadyWorn || _wearing ? null : () => _wear(app, plan, s, pieces),
        icon: Icon(alreadyWorn ? Icons.check_circle : Icons.checkroom),
        label: Text(alreadyWorn ? 'Logged for today' : 'Wear this'),
      ),
      if (plan.suggestions.length > 1) ...[
        const SizedBox(height: 20),
        Text('Or try', style: t.titleSmall),
        const SizedBox(height: 8),
        SizedBox(
          height: 140,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (var i = 0; i < plan.suggestions.length; i++)
              if (i != _chosen)
                GestureDetector(
                  onTap: () => setState(() => _chosen = i),
                  child: SizedBox(
                    width: 110,
                    child: Card(child: OutfitCollage([for (final id in plan.suggestions[i].itemIds) ?byId[id]])),
                  ),
                ),
          ]),
        ),
      ],
      const SizedBox(height: 24),
      Text('Weather data from MET Norway', style: t.bodySmall),
    ]);
  }

  String _greeting(String? name) {
    final h = DateTime.now().hour;
    final part = h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
    return name == null || name.isEmpty ? part : '$part, $name';
  }

  Future<void> _wear(AppState app, TodayPlan plan, Suggestion s, List<Item> pieces) async {
    setState(() => _wearing = true);
    final levels = [for (final i in pieces) i.formality ?? app.taxonomy.category(i.category)?.defaultFormality ?? 3];
    try {
      await _planner(app).wear(s, plan, app.outfits, formality: (levels.reduce((a, b) => a + b) / levels.length).round());
      await app.refreshOutfits();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Logged to your calendar')));
        setState(() => _load(app));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Couldn't log it: $e")));
    } finally {
      if (mounted) setState(() => _wearing = false);
    }
  }

  Future<void> _pickDressCode(AppState app, TodayPlan plan) async {
    final codes = dressCodesFor(app.profile!.country);
    final occasions = app.taxonomy.occasions;
    final picked = await showModalBottomSheet<DayContext>(
      context: context,
      builder: (c) => ListView(children: [
        const ListTile(title: Text('Dress code')),
        for (final code in codes)
          ListTile(title: Text(pretty(code)), onTap: () => Navigator.pop(c, DayContext(dressCode: code))),
        const ListTile(title: Text('Occasion')),
        for (final o in occasions)
          ListTile(
              title: Text(pretty(o)),
              onTap: () => Navigator.pop(c, DayContext(dressCode: plan.context.dressCode, occasion: o))),
      ]),
    );
    if (picked == null) return;
    setState(() {
      _override = picked;
      _load(app);
    });
  }
}

class _OutfitCard extends StatelessWidget {
  const _OutfitCard({required this.pieces});
  final List<Item> pieces;

  @override
  Widget build(BuildContext context) {
    final main = pieces.where((p) => const {'top', 'bottom', 'one_piece', 'layer'}.contains(p.role)).toList();
    final rest = pieces.where((p) => !main.contains(p)).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          SizedBox(
            height: 260,
            child: Row(children: [
              for (final p in main) Expanded(child: Padding(padding: const EdgeInsets.all(4), child: ItemImage(p))),
            ]),
          ),
          if (rest.isNotEmpty)
            SizedBox(
              height: 90,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final p in rest) SizedBox(width: 90, child: Padding(padding: const EdgeInsets.all(4),
                    child: ItemImage(p))),
              ]),
            ),
        ]),
      ),
    );
  }
}
