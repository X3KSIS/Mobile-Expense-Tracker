import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'remote_store.dart';

/// [RemoteStore] on Supabase's REST API. Row-level security limits every
/// call to the signed-in user's rows.
///
/// Errors the server sends back become [RemoteRejectedException]; network
/// errors pass through as they are.
class SupabaseRemoteStore implements RemoteStore {
  SupabaseRemoteStore(this._client);

  final SupabaseClient _client;

  @override
  String? get userId => _client.auth.currentUser?.id;

  Future<T> _call<T>(String what, Future<T> Function() body) async {
    try {
      return await body();
    } on PostgrestException catch (e) {
      throw RemoteRejectedException('$what: ${e.code} ${e.message}');
    } on StorageException catch (e) {
      throw RemoteRejectedException('$what: ${e.statusCode} ${e.message}');
    }
  }

  @override
  Future<List<Map<String, dynamic>>> pull(
    String table, {
    required DateTime since,
    int limit = 500,
  }) => _call(
    'pull $table',
    () => _client
        .from(table)
        .select()
        .gt('updated_at', since.toUtc().toIso8601String())
        .order('updated_at', ascending: true)
        .limit(limit),
  );

  @override
  Future<void> push(String table, List<Map<String, dynamic>> rows) => _call(
    'push $table',
    () => _client.from(table).upsert(rows, onConflict: 'user_id,id'),
  );

  @override
  Future<Map<String, dynamic>?> pullProfile() async {
    final id = userId;
    if (id == null) return null;
    return _call(
      'pull profiles',
      () => _client.from('profiles').select().eq('user_id', id).maybeSingle(),
    );
  }

  static const String _photoBucket = 'avatars';

  @override
  Future<void> uploadPhoto(String path, Uint8List bytes) => _call(
    'upload photo',
    () => _client.storage
        .from(_photoBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        ),
  );

  @override
  Future<Uint8List> downloadPhoto(String path) => _call(
    'download photo',
    () => _client.storage.from(_photoBucket).download(path),
  );

  @override
  Future<void> deletePhoto(String path) => _call(
    'delete photo',
    () => _client.storage.from(_photoBucket).remove([path]),
  );

  @override
  Future<void> pushProfile(Map<String, dynamic> values) async {
    final id = userId;
    if (id == null) return;
    await _call(
      'push profiles',
      () => _client.from('profiles').update(values).eq('user_id', id),
    );
  }
}
