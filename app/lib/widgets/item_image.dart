import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models/item.dart';
import '../models/taxonomy.dart';

/// A garment cut-out from private storage, through a short-lived signed URL.
class ItemImage extends StatelessWidget {
  const ItemImage(this.item, {super.key, this.fit = BoxFit.contain});
  final Item item;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final path = item.cutoutPath;
    final fallback = _Placeholder(item);
    if (path == null) return fallback;
    final repo = context.read<AppState>().repo;
    return FutureBuilder<String?>(
      future: repo.imageUrl(path),
      builder: (context, snap) {
        final url = snap.data;
        if (url == null) return fallback;
        return Image.network(url, fit: fit, errorBuilder: (_, _, _) => fallback,
            semanticLabel: context.read<AppState>().taxonomy.category(item.category)?.label);
      },
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.item);
  final Item item;

  @override
  Widget build(BuildContext context) {
    final label = context.read<AppState>().taxonomy.category(item.category)?.label ?? pretty(item.category);
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(8),
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}

/// Up to four pieces of an outfit in a grid.
class OutfitCollage extends StatelessWidget {
  const OutfitCollage(this.items, {super.key});
  final List<Item> items;

  @override
  Widget build(BuildContext context) {
    final shown = items.take(4).toList();
    return GridView.count(
      crossAxisCount: shown.length == 1 ? 1 : 2,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: [for (final i in shown) Padding(padding: const EdgeInsets.all(2), child: ItemImage(i))],
    );
  }
}
