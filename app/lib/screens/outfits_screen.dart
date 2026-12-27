import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models/taxonomy.dart';
import '../widgets/item_image.dart';
import 'outfit_builder_screen.dart';

class OutfitsScreen extends StatelessWidget {
  const OutfitsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final byId = app.itemsById;
    final saved = app.outfits.where((o) => o.itemIds.any(byId.containsKey)).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Outfits')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: app.items.isEmpty
            ? null
            : () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OutfitBuilderScreen())),
        icon: const Icon(Icons.add),
        label: const Text('New outfit'),
      ),
      body: saved.isEmpty
          ? const Center(
              child: Padding(
              padding: EdgeInsets.all(32),
              child: Text('Outfits you build or wear from Today show up here.', textAlign: TextAlign.center),
            ))
          : GridView.builder(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 180, childAspectRatio: 0.8, mainAxisSpacing: 8, crossAxisSpacing: 8),
              itemCount: saved.length,
              itemBuilder: (context, i) {
                final o = saved[i];
                return Card(
                  child: InkWell(
                    onTap: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => OutfitBuilderScreen(outfit: o))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(child: OutfitCollage([for (final id in o.itemIds) ?byId[id]])),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(o.name ?? (o.occasion != null ? pretty(o.occasion!) : pretty(o.source)),
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ]),
                  ),
                );
              },
            ),
    );
  }
}
