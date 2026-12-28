/// Build-time settings, passed with --dart-define or --dart-define-from-file.
/// None of these are secrets: row security in the database protects the data.
abstract final class Config {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// The web app's address. It creates the PDF statements for both apps.
  static const webUrl = String.fromEnvironment('WEB_URL');
  static const isComplete = supabaseUrl != '' && supabaseKey != '';
}
