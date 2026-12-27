import 'package:material_ui/material_ui.dart';

import '../models/item.dart';
import '../models/taxonomy.dart';
import '../services/ai_client.dart';
import 'pickers.dart';

/// Edit an item's tags. With [guesses], the AI's other top guesses are shown
/// first for each field so a correction is one tap.
class ItemEditor extends StatelessWidget {
  const ItemEditor({super.key, required this.item, required this.taxonomy, required this.wardrobes,
      required this.onChanged, this.guesses = const {}});
  final Item item;
  final Taxonomy taxonomy;
  final List<String> wardrobes;
  final Map<String, List<TagGuess>> guesses;
  final VoidCallback onChanged;

  List<String> _g(String field) => [for (final g in guesses[field] ?? const <TagGuess>[]) g.value];

  @override
  Widget build(BuildContext context) {
    final cat = taxonomy.category(item.category);
    final showSleeve = const {'top', 'one_piece', 'layer'}.contains(item.role);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Section(
        'What is it?',
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (_g('category').isNotEmpty)
            ChoiceChips(
              options: _g('category'),
              labels: {for (final id in _g('category')) id: taxonomy.category(id)?.label ?? pretty(id)},
              value: item.category,
              onChanged: (v) => _setCategory(v),
            ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: item.category,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder(), isDense: true),
            items: [
              for (final role in Taxonomy.roles)
                for (final c in taxonomy.forRole(role, wardrobes))
                  DropdownMenuItem(value: c.id, child: Text('${c.label}  ·  ${roleLabel(role)}')),
            ],
            onChanged: (v) => v == null ? null : _setCategory(v),
          ),
        ]),
      ),
      Section(
        'Colours (main colour first)',
        MultiChips(
          options: [..._g('colours'), ...taxonomy.colours.where((c) => !_g('colours').contains(c))],
          values: item.colours,
          onChanged: (v) {
            item.colours = v;
            onChanged();
          },
        ),
      ),
      Section(
        'Pattern',
        ChoiceChips(
          options: taxonomy.patterns,
          highlight: _g('pattern'),
          value: item.pattern,
          onChanged: (v) {
            item.pattern = v;
            onChanged();
          },
        ),
      ),
      Section(
        'Fabric',
        ChoiceChips(
          options: taxonomy.fabrics,
          highlight: _g('fabric'),
          value: item.fabric,
          onChanged: (v) {
            item.fabric = v;
            onChanged();
          },
        ),
      ),
      if (item.role != 'shoes' && item.role != 'extra')
        Section(
          'Embroidery',
          ChoiceChips(
            options: taxonomy.embroidery,
            highlight: _g('embroidery'),
            value: item.embroidery,
            onChanged: (v) {
              item.embroidery = v;
              onChanged();
            },
          ),
        ),
      if (showSleeve)
        Section(
          'Sleeves',
          ChoiceChips(
            options: taxonomy.sleeves,
            highlight: _g('sleeve'),
            value: item.sleeve,
            onChanged: (v) {
              item.sleeve = v;
              onChanged();
            },
          ),
        ),
      Section(
        'How dressy? ${item.formality ?? cat?.defaultFormality ?? 3} of 5',
        Slider(
          value: (item.formality ?? cat?.defaultFormality ?? 3).toDouble(),
          min: 1,
          max: 5,
          divisions: 4,
          label: const ['Home', 'Casual', 'Smart', 'Dressy', 'Formal'][(item.formality ?? 3) - 1],
          onChanged: (v) {
            item.formality = v.round();
            onChanged();
          },
        ),
      ),
      Section(
        'Seasons',
        MultiChips(
          options: taxonomy.seasons,
          values: item.seasons,
          onChanged: (v) {
            item.seasons = v;
            onChanged();
          },
        ),
      ),
      Section(
        'Price (optional, for cost per wear)',
        TextFormField(
          initialValue: item.price?.toStringAsFixed(0),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
          onChanged: (v) {
            item.price = double.tryParse(v.replaceAll(',', ''));
            onChanged();
          },
        ),
      ),
    ]);
  }

  void _setCategory(String id) {
    final c = taxonomy.category(id);
    item
      ..category = id
      ..role = c?.role ?? item.role;
    if (!const {'top', 'one_piece', 'layer'}.contains(item.role)) item.sleeve = null;
    onChanged();
  }
}
