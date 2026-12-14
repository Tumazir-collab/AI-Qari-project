import 'package:supabase_flutter/supabase_flutter.dart';

extension ParentSession on SupabaseClient {
  String get requireParentId =>
      auth.currentUser?.id ??
      (throw const AuthException('Parent session is required.'));
}
