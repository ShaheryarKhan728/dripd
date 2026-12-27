import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../logic/closet_filter.dart';
import '../models/taxonomy.dart';
import '../widgets/item_image.dart';
import 'add_items_screen.dart';
import 'item_detail_screen.dart';
import 'settings_screen.dart';

class ClosetScreen extends StatefulWidget {
  const ClosetScreen({super.key});

  @override
  State<ClosetScreen> createState() => _ClosetScreenState();
}

class _ClosetScreenState extends State<ClosetScreen> {
  ClosetFilter _filter = const ClosetFilter();

  Future<void> _add() async {
    final added = await Navigator.push<int>(context, MaterialPageRoute(builder: (_) => const AddItemsScreen()));
    if (added != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Added $added to your closet')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final shown = _filter.apply(app.items);
    final inLaundry = app.items.where((i) => i.status == 'laundry').map((i) => i.id).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text('Closet (${app.items.length})'),
        actions: [
          if (inLaundry.isNotEmpty)
            TextButton.icon(
              onPressed: () => app.setStatus(inLaundry, 'clean'),
              icon: const Icon(Icons.local_laundry_service_outlined),
              label: Text('Laundry done (${inLaundry.length})'),
            ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add_a_photo_outlined),
        label: const Text('Add'),
      ),
      body: RefreshIndicator(
        onRefresh: app.refreshItems,
        child: CustomScrollView(slivers: [
          SliverToBoxAdapter(child: _filters(app)),
          if (app.items.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('Your closet is empty. Tap Add and choose a batch of photos: '
                      'the first 30 pieces make the daily outfit work.', textAlign: TextAlign.center),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 96),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 140, childAspectRatio: 0.8, mainAxisSpacing: 8, crossAxisSpacing: 8),
                itemCount: shown.length,
                itemBuilder: (context, i) {
                  final item = shown[i];
                  return InkWell(
                    onTap: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => ItemDetailScreen(itemId: item.id))),
                    onLongPress: () => app.setStatus([item.id], item.isClean ? 'laundry' : 'clean'),
                    child: Card(
                      child: Stack(fit: StackFit.expand, children: [
                        Padding(padding: const EdgeInsets.all(6), child: ItemImage(item)),
                        if (!item.isClean)
                          const Positioned(
                            right: 4,
                            top: 4,
                            child: Icon(Icons.local_laundry_service, size: 18, semanticLabel: 'In the wash'),
                          ),
                      ]),
                    ),
                  );
                },
              ),
            ),
        ]),
      ),
    );
  }

  Widget _filters(AppState app) {
    final t = app.taxonomy;
    Widget menu(String label, String? value, List<String> options, void Function(String?) set) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: PopupMenuButton<String?>(
            onSelected: set,
            itemBuilder: (_) => [
              const PopupMenuItem(value: null, child: Text('All')),
              for (final o in options) PopupMenuItem(value: o, child: Text(label == 'Type' ? roleLabel(o) : pretty(o))),
            ],
            child: Chip(
              label: Text(value == null ? label : (label == 'Type' ? roleLabel(value) : pretty(value))),
              avatar: value == null ? null : const Icon(Icons.filter_alt, size: 16),
            ),
          ),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(8),
      child: Row(children: [
        menu('Type', _filter.role, Taxonomy.roles,
            (v) => setState(() => _filter = _filter.copyWith(role: v, clearRole: v == null))),
        menu('Colour', _filter.colour, t.colours,
            (v) => setState(() => _filter = _filter.copyWith(colour: v, clearColour: v == null))),
        menu('Season', _filter.season, t.seasons,
            (v) => setState(() => _filter = _filter.copyWith(season: v, clearSeason: v == null))),
        menu('Status', _filter.status, const ['clean', 'laundry'],
            (v) => setState(() => _filter = _filter.copyWith(status: v, clearStatus: v == null))),
      ]),
    );
  }
}
