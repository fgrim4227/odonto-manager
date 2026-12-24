import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Configuración pública del proyecto Supabase (solo URL y Anon Key).
///
/// IMPORTANTE DE SEGURIDAD:
/// - `url` y `anonKey` son claves públicas diseñadas para vivir en el cliente
///   Flutter y protegidas por las políticas RLS (Row Level Security) de PostgreSQL.
/// - NUNCA coloques `SERVICE_ROLE_KEY` ni tokens de WhatsApp aquí; esos van
///   exclusivamente como secretos en las Supabase Edge Functions.
class SupabaseConfig {
  const SupabaseConfig({
    this.url = '',
    this.anonKey = '',
  });

  static const String _urlKey = 'cloud_supabase_url';
  static const String _anonKeyKey = 'cloud_supabase_anon_key';

  /// Valores públicos del proyecto Supabase `agenda-odontologica` (seguros con RLS).
  /// También se pueden sobreescribir con `--dart-define=SUPABASE_URL=...`.
  static const String _envUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://sfrrlebimoljoxqamjat.supabase.co',
  );
  static const String _envAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_sQN5cUpr4P_OGQhV_s_OPA_I48iS_OS',
  );

  final String url;
  final String anonKey;

  bool get isConfigured {
    final cleanUrl = url.trim();
    final cleanKey = anonKey.trim();
    return cleanUrl.isNotEmpty &&
        cleanKey.isNotEmpty &&
        (cleanUrl.startsWith('https://') || cleanUrl.startsWith('http://'));
  }

  static Future<SupabaseConfig> load() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString(_urlKey)?.trim() ?? '';
    final savedKey = prefs.getString(_anonKeyKey)?.trim() ?? '';
    if (savedUrl.isNotEmpty && savedKey.isNotEmpty) {
      return SupabaseConfig(url: savedUrl, anonKey: savedKey);
    }
    return const SupabaseConfig(url: _envUrl, anonKey: _envAnonKey);
  }

  static Future<void> save(SupabaseConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_urlKey, config.url.trim());
    await prefs.setString(_anonKeyKey, config.anonKey.trim());
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_urlKey);
    await prefs.remove(_anonKeyKey);
  }
}

/// Inicializador seguro de Supabase que evita errores si se llama más de una vez
/// o si la app corre sin configurar la nube (modo local).
class SupabaseBootstrap {
  static String? _initializedUrl;
  static String? _initializedKey;

  /// Permite desactivar la inicialización real de Supabase en pruebas de widgets
  /// para evitar timers periódicos de `GoTrueClient` en entorno offline.
  static bool disableForTests = false;

  static bool get isInitialized => _initializedUrl != null;

  static SupabaseClient? get maybeClient {
    if (!isInitialized) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> ensureInitialized(SupabaseConfig config) async {
    if (disableForTests || !config.isConfigured) return false;

    final cleanUrl = config.url.trim();
    final cleanKey = config.anonKey.trim();

    if (_initializedUrl == cleanUrl && _initializedKey == cleanKey) {
      return true;
    }

    if (isInitialized) {
      // Si el usuario cambió de proyecto Supabase, reinicializamos la instancia.
      await Supabase.instance.dispose();
      _initializedUrl = null;
      _initializedKey = null;
    }

    await Supabase.initialize(
      url: cleanUrl,
      publishableKey: cleanKey,
    );
    _initializedUrl = cleanUrl;
    _initializedKey = cleanKey;
    return true;
  }
}
