import 'package:dripd/app_state.dart';
import 'package:dripd/models/taxonomy.dart';
import 'package:dripd/screens/home_shell.dart';
import 'package:dripd/screens/onboarding_screen.dart';
import 'package:dripd/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'fakes.dart';

Future<AppState> pump(WidgetTester tester, Widget home, FakeRepo repo, FakeAi ai, FakeDevice device) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  final taxonomy = await tester.runAsync(Taxonomy.load);
  final app = AppState(repo: repo, ai: ai.client, device: device, taxonomy: taxonomy!);
  await tester.runAsync(app.load);
  await tester.pumpWidget(ChangeNotifierProvider.value(
    value: app,
    child: MaterialApp(theme: dripdTheme(Brightness.light), home: home),
  ));
  return app;
}

void main() {
  testWidgets('Today shows the suggestion and logs Wear this', (tester) async {
    final repo = FakeRepo(items: [
      item('k', 'kurta', 'top'), item('s', 'shalwar', 'bottom'), item('p', 'peshawari_chappal', 'shoes'),
      item('j', 'jeans', 'bottom'), item('t', 't_shirt', 'top'),
    ]);
    final ai = FakeAi()..outfits = [['k', 's', 'p'], ['t', 'j']];
    await pump(tester, const HomeShell(), repo, ai, FakeDevice());
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.textContaining('Good'), findsOneWidget);
    expect(find.textContaining('34°C'), findsOneWidget);
    expect(find.text('Colours work together'), findsOneWidget);
    await tester.tap(find.text('Wear this'));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(repo.wears.single.itemIds, ['k', 's', 'p']);
    expect(find.text('Logged for today'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Weather data from MET Norway'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Weather data from MET Norway'), findsOneWidget);
  });

  testWidgets('Onboarding needs a name, age and wardrobe, then saves and schedules the reminder',
      (tester) async {
    final repo = FakeRepo()
      ..prof.onboardedAt = null
      ..prof.displayName = null
      ..sty.wardrobes = [];
    final device = FakeDevice();
    await pump(tester, const OnboardingScreen(), repo, FakeAi(), device);
    await tester.pumpAndSettle();

    FilledButton next() => tester.widget<FilledButton>(find.byType(FilledButton));
    expect(next().onPressed, isNull);
    await tester.enterText(find.byType(TextFormField).first, 'Bilal');
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('${DateTime.now().year - 14}').last);
    await tester.pumpAndSettle();
    expect(next().onPressed, isNotNull);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(next().onPressed, isNull, reason: 'pick a wardrobe first');
    await tester.tap(find.text('Menswear'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Start adding clothes'));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(repo.prof.onboarded, isTrue);
    expect(repo.prof.displayName, 'Bilal');
    expect(repo.sty.wardrobes, ['menswear']);
    expect(repo.sty.weekdayDressCodes['mon'], 'office');
    expect(device.reminder, '07:30');
  });
}
