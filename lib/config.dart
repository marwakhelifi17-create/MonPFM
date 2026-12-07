// A REMPLIR avec les valeurs de ton projet Supabase
// (Supabase > Project Settings > API). La clé "anon public" est faite pour être publique ;
// ne mets JAMAIS la clé "service_role" ici.
const supabaseUrl = 'https://woqhymkoqfaekkdgpgai.supabase.co';
const supabaseAnonKey = 'sb_publishable_37nx6LOQSheSi7cmYbFKcQ__dV7oppi';

/// Tant que ces valeurs ne sont pas remplies, l'app fonctionne en mode solo (sans compte).
bool get cloudConfigured =>
    !supabaseUrl.contains('VOTRE-PROJET') && !supabaseAnonKey.contains('VOTRE-CLE');
