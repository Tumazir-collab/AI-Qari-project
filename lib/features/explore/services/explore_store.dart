import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../auth/view_models/auth_view_models.dart';
import '../../../core/config/app_config.dart';

final exploreStoreProvider = Provider<ExploreStore>((ref) {
  final client = AppConfig.isConfigured ? Supabase.instance.client : null;
  final user = client == null
      ? null
      : ref.watch(
          currentAuthSessionProvider.select((session) => session?.user.id),
        );
  final store = ExploreStore(parentId: user, client: client);
  ref.onDispose(store.dispose);
  return store;
});

class ExploreStore extends ChangeNotifier {
  static const maxCounterDelta = 10000;

  ExploreStore({required this.parentId, this.client}) {
    ready = _load();
  }
  final String? parentId;
  final SupabaseClient? client;
  late final Future<void> ready;
  final Map<String, Map<String, dynamic>> records = {};
  final List<Map<String, dynamic>> pending = [];
  Map<String, dynamic>? conflict;
  bool syncing = false, _closed = false;
  String? syncError;
  Timer? _retry, _saveTimer;
  Future<void> _writes = Future.value();
  SharedPreferences? _preferences;
  String get _cacheKey => 'explore/v1/${parentId ?? "preview"}';
  String key(String kind, String id) => '$kind:$id';
  Map<String, dynamic> value(String kind, String id) =>
      Map<String, dynamic>.from(records[key(kind, id)]?['value'] as Map? ?? {});
  bool saved(String id) => value('saved', id)['saved'] == true;
  void _notify() {
    if (!_closed) notifyListeners();
  }

  Future<void> _load() async {
    _preferences = await SharedPreferences.getInstance();
    final raw = _preferences!.getString(_cacheKey);
    if (raw != null) {
      try {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        final cachedRecords = (data['records'] as Map).map(
          (k, v) => MapEntry(k as String, Map<String, dynamic>.from(v as Map)),
        );
        final cachedPending = (data['pending'] as List)
            .map(
              (v) => <String, dynamic>{
                'sent': true,
                ...Map<String, dynamic>.from(v as Map),
              },
            )
            .toList();
        records.addAll(cachedRecords);
        pending.addAll(cachedPending);
      } catch (_) {
        syncError = 'Saved data could not be read. Cloud sync will be retried.';
      }
    }
    _notify();
    if (!_closed && client != null && parentId != null) {
      _retry = Timer.periodic(const Duration(minutes: 1), (_) {
        if (pending.isNotEmpty) unawaited(sync(refresh: false));
      });
      unawaited(sync());
    }
  }

  Future<void> _persist() async {
    if (!await _preferences!.setString(
      _cacheKey,
      jsonEncode({'records': records, 'pending': pending}),
    )) {
      throw StateError('Could not save on this device.');
    }
  }

  Future<void> change(
    String kind,
    String id,
    Map<String, dynamic> data, {
    int? delta,
  }) {
    if (delta != null &&
        (kind != 'counter' || delta == 0 || delta.abs() > maxCounterDelta)) {
      throw ArgumentError.value(delta, 'delta', 'Invalid counter change');
    }
    // Snapshot caller-owned maps before queueing them.
    final value = Map<String, dynamic>.from(
      jsonDecode(jsonEncode(data)) as Map,
    );
    return _change(kind, id, () => value, delta: delta);
  }

  Future<void> _change(
    String kind,
    String id,
    Map<String, dynamic> Function() data, {
    int? delta,
  }) {
    if (_closed) return Future.value();
    return _edit(() {
      var value = data();
      final recordKey = key(kind, id);
      final old = records[recordKey];
      if (delta == null && mapEquals(this.value(kind, id), value)) return;
      var replace = pending.lastIndexWhere(
        (op) => op['kind'] == kind && op['key'] == id,
      );
      var batchedDelta = delta;
      if (delta != null) {
        final previous = pending.isEmpty ? null : pending.last;
        final previousDelta = (previous?['delta'] as num?)?.toInt();
        if (replace == pending.length - 1 &&
            previous?['sent'] == false &&
            previousDelta != null &&
            previousDelta.sign == delta.sign &&
            (previousDelta + delta).abs() <= maxCounterDelta) {
          batchedDelta = previousDelta + delta;
          value = {
            ...Map<String, dynamic>.from(previous!['value'] as Map),
            ...value,
          };
        } else {
          replace = -1;
        }
      } else if (replace >= 0 &&
          (pending[replace]['delta'] != null ||
              pending[replace]['sent'] != false)) {
        replace = -1;
      }
      final base = replace < 0
          ? (old?['revision'] ?? 0)
          : pending[replace]['base'];
      final operation = <String, dynamic>{
        'id': const Uuid().v4(),
        'kind': kind,
        'key': id,
        'value': value,
        'base': base,
        'sent': false,
        if (delta != null) 'delta': batchedDelta,
      };
      final updated = delta == null
          ? value
          : {
              ...this.value(kind, id),
              ...value,
              'count':
                  ((this.value(kind, id)['count'] as num? ?? 0).toInt() + delta)
                      .clamp(0, 2147483647),
            };
      records[recordKey] = {
        'kind': kind,
        'entry_key': id,
        'value': updated,
        'revision': (base as num).toInt() + 1,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
      if (replace < 0) {
        pending.add(operation);
      } else {
        pending[replace] = operation;
      }
    }).then((_) {
      _notify();
      if (_closed || pending.isEmpty || client == null || parentId == null) {
        return;
      }
      _saveTimer?.cancel();
      _saveTimer = Timer(
        const Duration(seconds: 2),
        () => sync(refresh: false),
      );
    });
  }

  Future<void> _edit(void Function() update) {
    final next = _writes.then((_) async {
      await ready;
      final before = jsonEncode({'records': records, 'pending': pending});
      try {
        update();
        if (before == jsonEncode({'records': records, 'pending': pending})) {
          return;
        }
        await _persist();
      } catch (_) {
        final saved = jsonDecode(before) as Map;
        records
          ..clear()
          ..addAll(
            (saved['records'] as Map).map(
              (k, v) =>
                  MapEntry(k as String, Map<String, dynamic>.from(v as Map)),
            ),
          );
        pending
          ..clear()
          ..addAll(
            (saved['pending'] as List).map(
              (v) => Map<String, dynamic>.from(v as Map),
            ),
          );
        rethrow;
      }
    });
    _writes = next.catchError((Object _) {});
    return next;
  }

  Future<void> toggleSaved(String id, String title) =>
      _change('saved', id, () => {'saved': !saved(id), 'title': title});

  Future<void> sync({bool refresh = true}) async {
    if (syncing ||
        _closed ||
        parentId == null ||
        client == null ||
        conflict != null) {
      return;
    }
    if (client!.auth.currentUser?.id != parentId) return;
    _saveTimer?.cancel();
    syncing = true;
    _notify();
    try {
      await ready;
      await _writes;
      while (pending.isNotEmpty && !_closed) {
        if (client!.auth.currentUser?.id != parentId) return;
        late Map<String, dynamic> op;
        // Retries reuse the sent UUID and payload.
        await _edit(() {
          pending.first['sent'] = true;
          op = Map<String, dynamic>.from(pending.first);
        });
        if (_closed || client!.auth.currentUser?.id != parentId) return;
        final token = client!.auth.currentSession!.accessToken;
        final response = Map<String, dynamic>.from(
          await client!
                  .rpc(
                    'explore_apply_change',
                    params: {
                      'p_mutation_id': op['id'],
                      'p_kind': op['kind'],
                      'p_key': op['key'],
                      'p_value': op['value'],
                      'p_base_revision': op['base'],
                      'p_delta': op['delta'],
                    },
                  )
                  .setHeader('Authorization', 'Bearer $token')
              as Map,
        );
        if (_closed || client!.auth.currentUser?.id != parentId) return;
        await _writes;
        if (response['conflict'] == true) {
          conflict = {'operation': op, 'remote': response['row']};
          break;
        }
        await _edit(() {
          pending.removeWhere((e) => e['id'] == op['id']);
          final same = pending
              .where((e) => e['kind'] == op['kind'] && e['key'] == op['key'])
              .toList();
          final row = Map<String, dynamic>.from(response['row'] as Map);
          if (same.isEmpty) {
            records[key(op['kind'] as String, op['key'] as String)] = row;
          } else {
            var revision = (row['revision'] as num).toInt();
            var projected = Map<String, dynamic>.from(row['value'] as Map);
            for (final next in same) {
              next['base'] = revision++;
              final data = Map<String, dynamic>.from(next['value'] as Map);
              projected = next['delta'] == null
                  ? data
                  : {
                      ...projected,
                      ...data,
                      'count':
                          ((projected['count'] as num? ?? 0).toInt() +
                                  (next['delta'] as num).toInt())
                              .clamp(0, 2147483647),
                    };
            }
            records[key(op['kind'] as String, op['key'] as String)] = {
              ...records[key(op['kind'] as String, op['key'] as String)]!,
              'value': projected,
              'revision': revision,
            };
          }
        });
      }
      if (refresh && conflict == null && !_closed) {
        for (var offset = 0; ; offset += 500) {
          if (_closed || client!.auth.currentUser?.id != parentId) return;
          final token = client!.auth.currentSession!.accessToken;
          final rows = await client!
              .from('explore_state')
              .select()
              .eq('parent_id', parentId!)
              .order('kind')
              .order('entry_key')
              .range(offset, offset + 499)
              .setHeader('Authorization', 'Bearer $token');
          if (_closed || client!.auth.currentUser?.id != parentId) return;
          await _edit(() {
            for (final row in rows) {
              if (!pending.any(
                (e) => e['kind'] == row['kind'] && e['key'] == row['entry_key'],
              )) {
                records[key(
                      row['kind'] as String,
                      row['entry_key'] as String,
                    )] =
                    row;
              }
            }
          });
          if (rows.length < 500) break;
        }
      }
      syncError = null;
    } catch (_) {
      syncError = 'Saved on this device. Cloud sync is waiting; tap to retry.';
    } finally {
      syncing = false;
      _notify();
    }
  }

  Future<void> resolveConflict({required bool keepLocal}) async {
    if (_closed) return;
    await _edit(() {
      final current = conflict;
      if (current == null) return;
      final op = current['operation'] as Map;
      final remote = Map<String, dynamic>.from(current['remote'] as Map? ?? {});
      final matches = pending
          .where((e) => e['kind'] == op['kind'] && e['key'] == op['key'])
          .toList();
      if (keepLocal) {
        var revision = (remote['revision'] as num? ?? 0).toInt();
        for (final change in matches) {
          change['base'] = revision++;
        }
      } else {
        pending.removeWhere(matches.contains);
        final recordKey = key(op['kind'] as String, op['key'] as String);
        if (remote.isEmpty) {
          records.remove(recordKey);
        } else {
          records[recordKey] = remote;
        }
      }
    });
    conflict = null;
    _notify();
    unawaited(sync(refresh: false));
  }

  @override
  void dispose() {
    _closed = true;
    _retry?.cancel();
    _saveTimer?.cancel();
    super.dispose();
  }
}
