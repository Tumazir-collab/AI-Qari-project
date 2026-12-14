import 'package:supabase_flutter/supabase_flutter.dart';

class AudioConsent {
  const AudioConsent({required this.revision, required this.matching, required this.training});
  factory AudioConsent.fromJson(Map<String, dynamic> value) => AudioConsent(
    revision: (value['revision'] as num).toInt(),
    matching: value['reference_matching'] == true,
    training: value['model_training'] == true,
  );
  final int revision;
  final bool matching;
  final bool training;
}

class AudioConsentService {
  AudioConsentService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;
  Future<AudioConsent> fetch(String childId) async => AudioConsent.fromJson(
    Map<String, dynamic>.from(await _client.rpc('learner_audio_consent', params: {'p_child_id': childId}) as Map),
  );
  Future<AudioConsent> save(String childId, int revision, bool matching, bool training) async => AudioConsent.fromJson(
    Map<String, dynamic>.from(await _client.rpc('save_learner_audio_consent', params: {
      'p_child_id': childId, 'p_revision': revision,
      'p_reference_matching': matching, 'p_model_training': training,
    }) as Map),
  );
}
