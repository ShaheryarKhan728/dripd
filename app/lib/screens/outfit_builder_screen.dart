import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models/item.dart';
import '../models/outfit.dart';
import '../models/taxonomy.dart';
import '../widgets/item_image.dart';

/// Where a piece sits on the canvas, as fractions of the canvas size.
class Placement {
  Placement(this.x, this.y, this.scale);
  double x, y, scale;

  Map<String, dynamic> toJson() => {'x': x, 'y': y, 'scale': scale};
  factory Placement.fromJson(Map j) =>
      Placement((j['x'] as num).toDouble(), (j['y'] as num).toDouble(), (j['scale'] as num).toDouble());

  /// A sensible first spot by role: tops up, bottoms below, shoes at the foot.
  factory Placement.forRole(String role) => switch (role) {
        'top' || 'one_piece' => Placement(0.3, 0.08, 1),
        'bottom' => Placement(0.3, 0.42, 1),
        'layer' => Placement(0.02, 0.1, 0.9),
        'drape' => Placement(0.62, 0.1, 0.8),
        'shoes' => Placement(0.35, 0.76, 0.6),
        _ => Placement(0.66, 0.6, 0.5),
      };
}

class OutfitBuilderScreen extends StatefulWidget {
  const OutfitBuilderScreen({super.key, this.outfit});
  final Outfit? outfit;

  @override
  State<OutfitBuilderScreen> createState() => _OutfitBuilderScreenState();
}

class _OutfitBuilderScreenState extends State<OutfitBuilderScreen> {
  final _placed = <String, Placement>{}; // insertion order = layer order
  String _tray = 'top';
  List<String> _problems = [];
  Timer? _debounce;
  late final TextEditingController _name = TextEditingController(text: widget.outfit?.name);
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    final o = widget.outfit;
    if (o != null) {
      for (final id in o.itemIds) {
        final item = app.itemsById[id];
        if (item == null) continue;
        final saved = o.layout[id];
        _placed[id] = saved is Map ? Placement.fromJson(saved) : Placement.forRole(item.role);
      }
      _check();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _name.dispose();
    super.dispose();
  }

  List<Item> get _items {
    final byId = context.read<AppState>().itemsById;
    return [for (final id in _placed.keys) ?byId[id]];
  }

  void _toggle(Item item) {
    setState(() {
      if (_placed.remove(item.id) == null) _placed[item.id] = Placement.forRole(item.role);
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _check);
  }

  /// Ask the rules engine for warnings. They don't block saving: it's your outfit.
  Future<void> _check() async {
    final app = context.read<AppState>();
    if (_items.length < 2) {
      setState(() => _problems = []);
      return;
    }
    try {
      final p = await app.ai.validate([for (final i in _items) i.toAi()], app.style.modestyJson());
      if (mounted) setState(() => _problems = p);
    } catch (_) {
      // Offline: no warnings, still savable.
    }
  }

  Future<void> _save() async {
    final app = context.read<AppState>();
    setState(() => _saving = true);
    final items = _items;
    final levels = [for (final i in items) i.formality ?? app.taxonomy.category(i.category)?.defaultFormality ?? 3];
    try {
      await app.repo.saveOutfit(
        id: widget.outfit?.id,
        name: _name.text.trim().isEmpty ? null : _name.text.trim(),
        itemIds: [for (final i in items) i.id],
        source: widget.outfit?.source ?? 'user',
        occasion: widget.outfit?.occasion,
        formality: (levels.reduce((a, b) => a + b) / levels.length).round(),
        layout: {for (final e in _placed.entries) e.key: e.value.toJson()},
      );
      await app.refreshOutfits();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Couldn't save: $e")));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final tray = app.items.where((i) => i.role == _tray).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.outfit == null ? 'New outfit' : 'Edit outfit'),
        actions: [
          if (widget.outfit != null)
            IconButton(
              tooltip: 'Delete outfit',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await app.repo.deleteOutfit(widget.outfit!.id);
                await app.refreshOutfits();
                if (context.mounted) Navigator.pop(context);
              },
            ),
          TextButton(onPressed: _placed.isEmpty || _saving ? null : _save, child: const Text('Save')),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TextField(
            controller: _name,
            decoration: const InputDecoration(hintText: 'Name (optional), e.g. Office Monday', isDense: true),
          ),
        ),
        if (_problems.isNotEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.tertiaryContainer, borderRadius: BorderRadius.circular(8)),
            child: Text(_problems.join('\n')),
          ),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            final byId = app.itemsById;
            final side = box.maxWidth * 0.4;
            return Stack(children: [
              if (_placed.isEmpty)
                const Center(child: Text('Tap pieces below to add them, then drag to arrange.')),
              for (final e in _placed.entries)
                if (byId[e.key] != null)
                  Positioned(
                    left: e.value.x * box.maxWidth,
                    top: e.value.y * box.maxHeight,
                    width: side * e.value.scale,
                    height: side * e.value.scale,
                    child: GestureDetector(
                      onScaleUpdate: (d) => setState(() {
                        e.value
                          ..x = (e.value.x + d.focalPointDelta.dx / box.maxWidth).clamp(-0.2, 0.9)
                          ..y = (e.value.y + d.focalPointDelta.dy / box.maxHeight).clamp(-0.1, 0.9);
                        if (d.pointerCount > 1) e.value.scale = (e.value.scale * d.scale).clamp(0.3, 2.0);
                      }),
                      onDoubleTap: () => _toggle(byId[e.key]!),
                      child: ItemImage(byId[e.key]!),
                    ),
                  ),
            ]);
          }),
        ),
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
            for (final role in Taxonomy.roles)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(roleLabel(role)),
                  selected: _tray == role,
                  onSelected: (_) => setState(() => _tray = role),
                ),
              ),
          ]),
        ),
        SizedBox(
          height: 110,
          child: tray.isEmpty
              ? Center(child: Text('No ${roleLabel(_tray).toLowerCase()} yet'))
              : ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.all(8), children: [
                  for (final i in tray)
                    GestureDetector(
                      onTap: () => _toggle(i),
                      child: Container(
                        width: 80,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: _placed.containsKey(i.id)
                                ? Theme.of(context).colorScheme.primary
                                : Colors.transparent,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Opacity(opacity: i.isClean ? 1 : 0.4, child: ItemImage(i)),
                      ),
                    ),
                ]),
        ),
      ]),
    );
  }
}
