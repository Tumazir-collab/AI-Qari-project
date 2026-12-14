import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/qaida_curriculum.dart';

class PublishedCatalog {
  PublishedCatalog({required this.id, required this.items, required this.targetVersions, this.cached = false});
  final String id;
  final Map<String, Map<String, dynamic>> items;
  final Map<String, dynamic> targetVersions;
  final bool cached;

  static PublishedCatalog verify(Map<String, dynamic> envelope, {bool cached = false}) {
    final text = envelope['manifest_text'] as String;
    if (sha256.convert(utf8.encode(text)).toString() != envelope['sha256']) {
      throw const FormatException('Catalog integrity check failed.');
    }
    final manifest = jsonDecode(text) as Map<String, dynamic>;
    if (manifest['schema_version'] != 1) {
      throw const FormatException('Update the app to use this curriculum version.');
    }
    final items = <String, Map<String, dynamic>>{};
    for (final value in manifest['items'] as List) {
      final item = Map<String, dynamic>.from(value as Map);
      if (item['id'] is! String || item['reference_text'] is! String ||
          (item['reference_text'] as String).trim().isEmpty ||
          item['takhti_number'] is! int || (item['takhti_number'] as int) < 1 ||
          (item['takhti_number'] as int) > maxCatalogTakhti || items.containsKey(item['id'])) {
        throw const FormatException('Invalid catalog item.');
      }
      items[item['id'] as String] = item;
    }
    return PublishedCatalog(id: envelope['id'] as String, items: items,
      targetVersions: Map<String, dynamic>.from(envelope['target_versions'] as Map), cached: cached);
  }
}

class _SessionCatalogs {
  final plans = <String, String>{};
  final releases = <String, PublishedCatalog>{};
  final loading = <String, Future<PublishedCatalog>>{};
}

class PublishedCatalogService {
  PublishedCatalogService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;
  static var _session = _SessionCatalogs();

  static PublishedCatalog? forPlan(String planId) =>
      _session.releases[_session.plans[planId]];

  static void clearSession() => _session = _SessionCatalogs();

  Future<PublishedCatalog> loadForPlan(String planId, {String? releaseId}) async {
    final session = _session;
    releaseId ??= session.plans[planId];
    if (releaseId == null) {
      final row = await _client.from('lesson_sessions').select('catalog_release_id')
          .eq('study_plan_item_id', planId).eq('parent_id', _client.auth.currentUser!.id).single();
      releaseId = row['catalog_release_id'] as String;
    }
    final id = releaseId;
    final previous = session.releases[id];
    final catalog = previous != null && !previous.cached
        ? previous
        : await session.loading.putIfAbsent(id, () async {
            try {
              final loaded = await _loadRelease(id, previous);
              session.releases[id] = loaded;
              return loaded;
            } finally {
              session.loading.remove(id);
            }
          });
    if (!identical(session, _session)) {
      throw const AuthException('The parent session changed.');
    }
    session.plans[planId] = id;
    return catalog;
  }

  Future<PublishedCatalog> _loadRelease(String id, PublishedCatalog? previous) async {
    final preferences = await SharedPreferences.getInstance();
    final key = 'qari_catalog_v1/$id';
    Object? response;
    try {
      response = await _client.rpc('published_catalog', params: {'p_release_id': id});
    } on FormatException { rethrow; } catch (_) {
      if (previous != null) return previous;
      final saved = preferences.getString(key);
      if (saved == null) rethrow;
      final catalog = PublishedCatalog.verify(Map<String, dynamic>.from(jsonDecode(saved) as Map), cached: true);
      if (catalog.id != id) throw const FormatException('Catalog version mismatch.');
      return catalog;
    }
    final envelope = Map<String, dynamic>.from(response as Map);
    final catalog = PublishedCatalog.verify(envelope);
    if (catalog.id != id) throw const FormatException('Catalog version mismatch.');
    await preferences.setString(key, jsonEncode(envelope));
    return catalog;
  }

  Future<Uint8List> teacherAudio(Map<String, dynamic> asset) async {
    final expected = asset['sha256'] as String;
    final preferences = await SharedPreferences.getInstance();
    final key = 'qari_teacher_audio/$expected';
    final saved = preferences.getString(key);
    if (saved != null) {
      final bytes = base64Decode(saved);
      if (sha256.convert(bytes).toString() == expected) return bytes;
      await preferences.remove(key);
    }
    final bytes = await _client.storage.from('teacher-recordings').download(asset['path'] as String);
    if (sha256.convert(bytes).toString() != expected) throw const FormatException('Teacher audio integrity check failed.');
    final keys = preferences.getStringList('qari_teacher_audio_keys') ?? [];
    var total = bytes.length;
    final retained = <String>[];
    for (final old in keys.reversed) {
      final data = preferences.getString(old);
      final length = data == null ? 0 : base64Decode(data).length;
      if (retained.length < 3 && total + length <= 1048576 && old != key) {
        retained.insert(0, old); total += length;
      } else { await preferences.remove(old); }
    }
    if (bytes.length <= 1048576) {
      await preferences.setString(key, base64Encode(bytes));
      await preferences.setStringList('qari_teacher_audio_keys', [...retained, key]);
    }
    return bytes;
  }
}
