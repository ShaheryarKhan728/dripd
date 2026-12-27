/// Build-time settings, passed with --dart-define (see app/README.md).
class Config {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  /// The project's anon (publishable) key. Safe to ship: row-level security protects the data.
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Base URL of the Dripd AI service, e.g. https://ai.dripd.fit
  static const aiUrl = String.fromEnvironment('AI_URL');

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty && aiUrl.isNotEmpty;

  static const bucket = 'closet';
}
