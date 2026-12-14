import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/account_access.dart';

class AccountAccessService {
  AccountAccessService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<AccountAccess> fetch() async {
    if (_client.auth.currentUser == null) return const AccountAccess();
    final value = await _client.rpc('account_capabilities');
    return AccountAccess.fromJson(Map<String, dynamic>.from(value as Map));
  }
}
