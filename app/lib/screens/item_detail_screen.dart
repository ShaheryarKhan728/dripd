import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models/taxonomy.dart';
import '../services/repo.dart';
import '../widgets/item_editor.dart';
import '../widgets/item_image.dart';

class ItemDetailScreen extends StatefulWidget {
  const ItemDetailScreen({super.key, required this.itemId});
  final String itemId;

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  bool _editing = false;
  late Future<Map<String, WearStats>> _stats;

  @override
  void initState() {
    super.initState();
    _stats = context.read<AppState>().repo.wearStats();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final item = app.itemsById[widget.itemId];
    if (item == null) return const Scaffold(body: Center(child: Text('This item was removed.')));
    final cat = app.taxonomy.category(item.category);
    final inOutfits = app.outfits.where((o) => o.itemIds.contains(item.id)).toList();
    return Scaffold(
      appBar: AppBar(title: Text(cat?.label ?? pretty(item.category)), actions: [
        IconButton(
          tooltip: _editing ? 'Save' : 'Edit tags',
          icon: Icon(_editing ? Icons.check : Icons.edit_outlined),
          onPressed: () async {
            if (_editing) await app.repo.updateItem(item);
            setState(() => _editing = !_editing);
          },
        ),
        PopupMenuButton<String>(
          onSelected: (v) async {
            if (v == 'archive') {
              await app.setStatus([item.id], 'archived');
              await app.refreshItems();
            } else if (v == 'delete') {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Delete this item?'),
                  content: const Text('It will also leave any outfits it is in. This cannot be undone.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                    FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
                  ],
                ),
              );
              if (ok != true) return;
              await app.repo.deleteItem(item);
              await app.refreshItems();
              await app.refreshOutfits();
            }
            if (context.mounted) Navigator.pop(context);
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'archive', child: Text('Archive (keep, hide from suggestions)')),
            PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
        ),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SizedBox(height: 280, child: ItemImage(item)),
        const SizedBox(height: 12),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'clean', label: Text('Ready to wear'), icon: Icon(Icons.check_circle_outline)),
            ButtonSegment(value: 'laundry', label: Text('In the wash'), icon: Icon(Icons.local_laundry_service)),
          ],
          selected: {item.status == 'laundry' ? 'laundry' : 'clean'},
          onSelectionChanged: (s) => app.setStatus([item.id], s.first),
        ),
        FutureBuilder(
          future: _stats,
          builder: (context, snap) {
            final s = snap.data?[item.id];
            if (s == null) return const SizedBox.shrink();
            final parts = ['Worn ${s.timesWorn} time${s.timesWorn == 1 ? '' : 's'}'];
            if (s.lastWorn != null) parts.add('last on ${s.lastWorn!.day}/${s.lastWorn!.month}');
            if (s.costPerWear != null) parts.add('${s.costPerWear!.toStringAsFixed(0)} ${item.currency ?? ''} a wear');
            return Padding(padding: const EdgeInsets.only(top: 12), child: Text(parts.join(' · ')));
          },
        ),
        if (_editing)
          ItemEditor(item: item, taxonomy: app.taxonomy, wardrobes: app.style.wardrobes, onChanged: () => setState(() {}))
        else ...[
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final c in item.colours) Chip(label: Text(pretty(c))),
            if (item.pattern != null) Chip(label: Text(pretty(item.pattern!))),
            if (item.fabric != null) Chip(label: Text(pretty(item.fabric!))),
            if (item.embroidery != 'none') Chip(label: Text('${pretty(item.embroidery)} embroidery')),
            if (item.sleeve != null) Chip(label: Text('${pretty(item.sleeve!)} sleeves')),
            Chip(label: Text('Dressy ${item.formality ?? cat?.defaultFormality ?? 3}/5')),
            for (final s in item.seasons) Chip(label: Text(pretty(s))),
            if (item.setId != null) const Chip(label: Text('Part of a set')),
          ]),
        ],
        if (inOutfits.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('In ${inOutfits.length} outfit${inOutfits.length == 1 ? '' : 's'}',
              style: Theme.of(context).textTheme.titleSmall),
          SizedBox(
            height: 120,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final o in inOutfits)
                SizedBox(
                  width: 100,
                  child: Card(
                    child: OutfitCollage([for (final id in o.itemIds) ?app.itemsById[id]]),
                  ),
                ),
            ]),
          ),
        ],
      ]),
    );
  }
}
