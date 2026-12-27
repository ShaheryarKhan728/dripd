import 'package:material_ui/material_ui.dart';

import '../models/taxonomy.dart';

/// Single choice from a list of ids, shown as chips.
class ChoiceChips extends StatelessWidget {
  const ChoiceChips({super.key, required this.options, required this.value, required this.onChanged,
      this.labels, this.highlight = const []});
  final List<String> options;
  final String? value;
  final ValueChanged<String> onChanged;
  final Map<String, String>? labels;
  // AI's other guesses, shown first with an outline.
  final List<String> highlight;

  @override
  Widget build(BuildContext context) {
    final ordered = [...highlight.where(options.contains), ...options.where((o) => !highlight.contains(o))];
    return Wrap(spacing: 6, runSpacing: 4, children: [
      for (final o in ordered)
        ChoiceChip(
          label: Text(labels?[o] ?? pretty(o)),
          selected: o == value,
          side: highlight.contains(o) && o != value
              ? BorderSide(color: Theme.of(context).colorScheme.primary)
              : null,
          onSelected: (_) => onChanged(o),
        )
    ]);
  }
}

class MultiChips extends StatelessWidget {
  const MultiChips({super.key, required this.options, required this.values, required this.onChanged});
  final List<String> options;
  final List<String> values;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 6, runSpacing: 4, children: [
        for (final o in options)
          FilterChip(
            label: Text(pretty(o)),
            selected: values.contains(o),
            onSelected: (on) => onChanged(on ? [...values, o] : values.where((v) => v != o).toList()),
          )
      ]);
}

class Section extends StatelessWidget {
  const Section(this.title, this.child, {super.key});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          child,
        ]),
      );
}
