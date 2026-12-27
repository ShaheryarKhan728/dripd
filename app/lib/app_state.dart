import 'package:material_ui/material_ui.dart';

import 'models/item.dart';
import 'models/outfit.dart';
import 'models/profile.dart';
import 'models/style.dart';
import 'models/taxonomy.dart';
import 'services/ai_client.dart';
import 'services/device.dart';
import 'services/repo.dart';

/// The signed-in user's data, loaded once and refreshed after each change.
class AppState extends ChangeNotifier {
  AppState({required this.repo, required this.ai, required this.device, required this.taxonomy});

  final Repo repo;
  final AiClient ai;
  final Device device;
  final Taxonomy taxonomy;

  Profile? profile;
  StyleProfile style = StyleProfile();
  String? closetId;
  List<Item> items = [];
  List<Outfit> outfits = [];
  bool loading = true;
  Object? error;

  Map<String, Item> get itemsById => {for (final i in items) i.id: i};

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait([repo.profile(), repo.style(), repo.mainClosetId(), repo.items(),
          repo.outfits()]);
      profile = results[0] as Profile;
      style = results[1] as StyleProfile;
      closetId = results[2] as String;
      items = results[3] as List<Item>;
      outfits = results[4] as List<Outfit>;
    } catch (e) {
      error = e;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> refreshItems() async {
    items = await repo.items();
    notifyListeners();
  }

  Future<void> refreshOutfits() async {
    outfits = await repo.outfits();
    notifyListeners();
  }

  Future<void> saveProfile(Profile p, StyleProfile s) async {
    await repo.saveProfile(p);
    await repo.saveStyle(s);
    profile = p;
    style = s;
    notifyListeners();
  }

  Future<void> setStatus(List<String> ids, String status) async {
    await repo.setStatus(ids, status);
    for (final i in items) {
      if (ids.contains(i.id)) i.status = status;
    }
    notifyListeners();
  }
}
