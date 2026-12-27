import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models/item.dart';
import '../services/ai_client.dart';
import '../services/repo.dart';
import '../widgets/item_editor.dart';

/// One garment found in a photo, waiting for the user's check.
class Draft {
  Draft({required this.item, required this.garment, required this.original, required this.photoIndex});
  final Item item;
  final AnalyzedGarment garment;
  final Uint8List original;
  final int photoIndex;
  bool keep = true;
}

/// Pick many photos at once (or take them one after another), let the AI cut
/// out and tag each, then review everything on one screen and save.
class AddItemsScreen extends StatefulWidget {
  const AddItemsScreen({super.key});

  @override
  State<AddItemsScreen> createState() => _AddItemsScreenState();
}

class _AddItemsScreenState extends State<AddItemsScreen> {
  final _picker = ImagePicker();
  final _drafts = <Draft>[];
  final _failed = <String>[];
  bool _multi = false;
  bool _asSet = false;
  int _pending = 0;
  int _photoCount = 0;
  bool _saving = false;

  Future<void> _pick(ImageSource source) async {
    final files = source == ImageSource.gallery
        ? await _picker.pickMultiImage(maxWidth: 1600, imageQuality: 88)
        : [?await _picker.pickImage(source: ImageSource.camera, maxWidth: 1600, imageQuality: 88)];
    if (files.isEmpty || !mounted) return;
    setState(() => _pending += files.length);
    final app = context.read<AppState>();
    // A few at a time: keeps the GPU queue short and the screen responsive.
    for (var i = 0; i < files.length; i += 3) {
      await Future.wait(files.skip(i).take(3).map((f) => _analyze(app, f)));
    }
  }

  Future<void> _analyze(AppState app, XFile file) async {
    final photoIndex = _photoCount++;
    try {
      final bytes = await file.readAsBytes();
      final garments = await app.ai.analyze(bytes, file.name, multi: _multi);
      if (!mounted) return;
      setState(() {
        for (final g in garments) {
          _drafts.add(Draft(item: _itemFrom(app, g), garment: g, original: bytes, photoIndex: photoIndex));
        }
      });
    } catch (e) {
      if (mounted) setState(() => _failed.add('${file.name}: $e'));
    } finally {
      if (mounted) setState(() => _pending--);
    }
  }

  Item _itemFrom(AppState app, AnalyzedGarment g) {
    final category = g.top('category') ?? 't_shirt';
    final cat = app.taxonomy.category(category);
    return Item(
      id: '',
      closetId: app.closetId!,
      category: category,
      role: cat?.role ?? 'top',
      colours: [for (final c in g.guesses['colours'] ?? const <TagGuess>[]) c.value],
      pattern: g.top('pattern'),
      fabric: g.top('fabric'),
      embroidery: g.top('embroidery') ?? 'none',
      formality: int.tryParse(g.top('formality') ?? ''),
      seasons: [for (final s in g.guesses['seasons'] ?? const <TagGuess>[]) s.value],
      sleeve: const {'top', 'one_piece', 'layer'}.contains(cat?.role) ? g.top('sleeve') : null,
      currency: app.profile?.country == 'PK' ? 'PKR' : null,
    );
  }

  Map<String, (String, double)> _aiTop(AnalyzedGarment g) => {
        for (final f in const ['category', 'pattern', 'fabric', 'embroidery', 'sleeve', 'formality', 'colours'])
          if ((g.guesses[f] ?? const []).isNotEmpty) f: (g.guesses[f]!.first.value, g.guesses[f]!.first.score),
      };

  Future<void> _save() async {
    final app = context.read<AppState>();
    final keep = _drafts.where((d) => d.keep).toList();
    if (keep.isEmpty) return;
    setState(() => _saving = true);
    try {
      // Garments from the same photo can be saved as one set (a 2- or 3-piece suit).
      final groups = <int, List<Draft>>{};
      for (final d in keep) {
        groups.putIfAbsent(d.photoIndex, () => []).add(d);
      }
      for (final group in groups.values) {
        await app.repo.addItems([
          for (final d in group)
            NewItem(
              item: d.item,
              cutoutPng: d.garment.cutoutPng,
              original: d.original,
              embedding: d.garment.embedding,
              aiGuesses: _aiTop(d.garment),
              modelVersions: d.garment.modelVersions,
            )
        ], asSet: _asSet && group.length >= 2);
      }
      await app.refreshItems();
      if (mounted) Navigator.pop(context, keep.length);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Couldn't save: $e")));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final kept = _drafts.where((d) => d.keep).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Add clothes'), actions: [
        TextButton(
          onPressed: kept == 0 || _pending > 0 || _saving ? null : _save,
          child: Text(kept == 0 ? 'Save' : 'Save $kept'),
        ),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Several pieces in each photo'),
          subtitle: const Text('For a mirror selfie in a full outfit'),
          value: _multi,
          onChanged: (v) => setState(() => _multi = v),
        ),
        if (_multi)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Each photo is one suit set'),
            subtitle: const Text('Kameez, shalwar and dupatta bought together'),
            value: _asSet,
            onChanged: (v) => setState(() => _asSet = v),
          ),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
                onPressed: () => _pick(ImageSource.camera),
                icon: const Icon(Icons.photo_camera),
                label: const Text('Camera')),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
                onPressed: () => _pick(ImageSource.gallery),
                icon: const Icon(Icons.photo_library),
                label: const Text('Gallery')),
          ),
        ]),
        const SizedBox(height: 8),
        const Text('Tip: lay clothes flat or hang them against a plain wall. Choose many photos at once.'),
        if (_pending > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(children: [
              const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 12),
              Text('Cutting out and tagging $_pending photo${_pending == 1 ? '' : 's'}…'),
            ]),
          ),
        for (final f in _failed)
          ListTile(leading: const Icon(Icons.error_outline), title: const Text("Couldn't read a photo"),
              subtitle: Text(f)),
        for (final d in _drafts)
          Card(
            margin: const EdgeInsets.only(top: 16),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 96, height: 120, child: Image.memory(d.garment.cutoutPng, fit: BoxFit.contain)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      app.taxonomy.category(d.item.category)?.label ?? d.item.category,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Checkbox(value: d.keep, onChanged: (v) => setState(() => d.keep = v ?? true)),
                ]),
                if (d.keep)
                  ItemEditor(
                    item: d.item,
                    taxonomy: app.taxonomy,
                    wardrobes: app.style.wardrobes,
                    guesses: d.garment.guesses,
                    onChanged: () => setState(() {}),
                  ),
              ]),
            ),
          ),
      ]),
    );
  }
}
