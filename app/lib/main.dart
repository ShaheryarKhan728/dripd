import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_state.dart';
import 'config.dart';
import 'models/taxonomy.dart';
import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/sign_in_screen.dart';
import 'services/ai_client.dart';
import 'services/device.dart';
import 'services/repo.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!Config.isConfigured) {
    runApp(const _NotConfigured());
    return;
  }
  await Supabase.initialize(url: Config.supabaseUrl, publishableKey: Config.supabaseAnonKey);
  final taxonomy = await Taxonomy.load();
  runApp(DripdApp(taxonomy: taxonomy));
}

class DripdApp extends StatelessWidget {
  const DripdApp({super.key, required this.taxonomy});
  final Taxonomy taxonomy;

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, _) {
        final session = auth.currentSession;
        if (session == null) return const _Shell(child: SignInScreen());
        return ChangeNotifierProvider(
          key: ValueKey(session.user.id),
          create: (_) => AppState(
            repo: SupabaseRepo(Supabase.instance.client),
            ai: AiClient(baseUrl: Config.aiUrl, token: () => auth.currentSession?.accessToken),
            device: PhoneDevice(),
            taxonomy: taxonomy,
          )..load(),
          child: Consumer<AppState>(
            builder: (context, app, _) => _Shell(
              largeText: app.profile?.largeText ?? false,
              child: switch (app) {
                AppState(loading: true) => const Scaffold(body: Center(child: CircularProgressIndicator())),
                AppState(error: final e?) => _LoadError(e, app.load),
                AppState(profile: final p?) when !p.onboarded => const OnboardingScreen(),
                _ => const HomeShell(),
              },
            ),
          ),
        );
      },
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.child, this.largeText = false});
  final Widget child;
  final bool largeText;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Dripd',
        debugShowCheckedModeBanner: false,
        theme: dripdTheme(Brightness.light),
        darkTheme: dripdTheme(Brightness.dark),
        builder: (context, child) => largeText
            ? MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)), child: child!)
            : child!,
        home: child,
      );
}

class _LoadError extends StatelessWidget {
  const _LoadError(this.error, this.retry);
  final Object error;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text("Couldn't load your closet."),
              const SizedBox(height: 8),
              Text('$error', style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: retry, child: const Text('Try again')),
              TextButton(onPressed: () => Supabase.instance.client.auth.signOut(), child: const Text('Sign out')),
            ]),
          ),
        ),
      );
}

class _NotConfigured extends StatelessWidget {
  const _NotConfigured();

  @override
  Widget build(BuildContext context) => const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Build with --dart-define=SUPABASE_URL=..., SUPABASE_ANON_KEY=... and AI_URL=... '
                  '(see app/README.md).'),
            ),
          ),
        ),
      );
}
