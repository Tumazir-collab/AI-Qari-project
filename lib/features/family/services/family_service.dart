import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/child_profile.dart';
import '../models/family_settings.dart';

class FamilyService {
  FamilyService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String get currentParentId {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw const AuthException('Parent session is required.');
    }
    return id;
  }

  Future<FamilySettings> fetchOrCreateSettings() async {
    final parentId = currentParentId;
    final row = await _client
        .from('family_settings')
        .select()
        .eq('parent_id', parentId)
        .maybeSingle();

    if (row != null) {
      return FamilySettings.fromJson(Map<String, dynamic>.from(row));
    }

    final inserted = await _client
        .from('family_settings')
        .insert(FamilySettings.defaults(parentId).toJson())
        .select()
        .single();
    return FamilySettings.fromJson(Map<String, dynamic>.from(inserted));
  }

  Future<FamilySettings> saveSettings(FamilySettings settings) async {
    final saved = await _client
        .from('family_settings')
        .upsert(settings.toJson(), onConflict: 'parent_id')
        .select()
        .single();
    return FamilySettings.fromJson(Map<String, dynamic>.from(saved));
  }

  Future<List<ChildProfile>> fetchChildren() async {
    final rows = await _client
        .from('children')
        .select()
        .eq('parent_id', currentParentId)
        .eq('is_active', true)
        .order('created_at', ascending: true);
    return rows
        .map((row) => ChildProfile.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<ChildProfile> addChild(ChildProfileInput input) async {
    final inserted = await _client
        .from('children')
        .insert(input.toInsertJson(currentParentId))
        .select()
        .single();
    return ChildProfile.fromJson(Map<String, dynamic>.from(inserted));
  }

  Future<ChildProfile> updateChild({
    required String childId,
    required ChildProfileInput input,
  }) async {
    final updated = await _client
        .from('children')
        .update(input.toUpdateJson())
        .eq('id', childId)
        .eq('parent_id', currentParentId)
        .select()
        .single();
    return ChildProfile.fromJson(Map<String, dynamic>.from(updated));
  }

  Future<void> deactivateChild({required String childId}) async {
    await _client
        .from('children')
        .update({'is_active': false})
        .eq('id', childId)
        .eq('parent_id', currentParentId);
  }
}
