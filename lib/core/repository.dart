import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart';

/// Database authorization lives in RLS/RPC, never in role-dependent UI alone.
class Repository {
  Repository(this.client);
  final SupabaseClient client;
  static const restaurantSelect =
      '*,restaurant_categories(categories(*)),restaurant_images(*),dishes(*)';
  String? get userId => client.auth.currentUser?.id;

  Future<List<Json>> list(
    String table, {
    String select = '*',
    String? field,
    dynamic equal,
    String order = 'created_at',
    bool ascending = false,
    int? limit,
  }) async {
    final result = <Json>[];
    while (true) {
      final size = limit == null ? 200 : (limit - result.length).clamp(0, 200);
      if (size == 0) break;
      var query = client.from(table).select(select);
      if (field != null) query = query.eq(field, equal);
      var sorted = query.order(order, ascending: ascending);
      if (order != 'id') sorted = sorted.order('id');
      final page = rows(
        await sorted.range(result.length, result.length + size - 1),
      );
      result.addAll(page);
      if (page.length < size) break;
    }
    return result;
  }

  Future<Json?> profile() async => userId == null
      ? null
      : await client.from('profiles').select().eq('id', userId!).maybeSingle();
  Future<List<Restaurant>> restaurants({
    bool includeInactive = false,
    String? ownerId,
  }) async {
    final result = <Restaurant>[];
    while (true) {
      var query = client.from('restaurants').select(restaurantSelect);
      if (!includeInactive) query = query.eq('is_active', true);
      if (ownerId != null) query = query.eq('owner_id', ownerId);
      final page = rows(
        await query
            .order('avg_rating', ascending: false)
            .order('id')
            .range(result.length, result.length + 199),
      );
      result.addAll(page.map(Restaurant.new));
      if (page.length < 200) return result;
    }
  }

  Future<Restaurant> restaurant(String id) async => Restaurant(
    await client
        .from('restaurants')
        .select(restaurantSelect)
        .eq('id', id)
        .single(),
  );
  Future<List<Json>> categories() =>
      list('categories', order: 'sort_order', ascending: true);
  Future<List<Json>> reviews({String? restaurantId, bool mine = false}) async {
    final result = await list(
      'reviews',
      select: '*,restaurants(name),review_images(*),review_videos(*)',
      field: mine
          ? 'user_id'
          : restaurantId == null
          ? null
          : 'restaurant_id',
      equal: mine ? userId : restaurantId,
    );
    final ids = result.map((r) => '${r['user_id']}').toSet().toList();
    if (ids.isEmpty) return result;
    final authors = <Json>[];
    for (var start = 0; start < ids.length; start += 100) {
      final end = (start + 100).clamp(0, ids.length);
      authors.addAll(
        rows(
          await client
              .from('public_profiles')
              .select()
              .inFilter('id', ids.sublist(start, end)),
        ),
      );
    }
    final byId = {for (final author in authors) author['id']: author};
    return [
      for (final review in result)
        {
          ...review,
          'rating': review['overall_rating'],
          'profiles': byId[review['user_id']],
        },
    ];
  }

  Future<void> insert(String table, Json data) async {
    await client.from(table).insert(data);
  }

  Future<void> update(String table, String id, Json data) async {
    await client.from(table).update(data).eq('id', id);
  }

  Future<void> delete(String table, String id) async {
    await client.from(table).delete().eq('id', id);
  }

  Future<dynamic> rpc(String function, Json params) =>
      client.rpc(function, params: params);
  Future<String> saveRestaurant(Json data, List<int> categoryIds) async =>
      (await rpc('upsert_restaurant', {
        'p_data': data,
        'p_category_ids': categoryIds,
      })) as String;
  Future<String> submitReview(
    Json data,
    List<String> images,
    String? video,
  ) async => await rpc('submit_review', {
    'p_data': data,
    'p_images': images,
    'p_video': video,
  }) as String;
  Future<String> submitRequest(Json data) async =>
      (await rpc('submit_restaurant_request', {'p_request_data': data}))
          as String;
  Future<void> moderateReview(String id, String status, String? reason) async {
    await rpc('moderate_review', {
      'p_review_id': id,
      'p_status': status,
      'p_reason': reason,
    });
  }

  Future<void> reply(String id, String text) async {
    await rpc('reply_to_review', {'p_review_id': id, 'p_reply': text});
  }

  Future<void> helpful(String id) async {
    await rpc('toggle_review_helpful', {'p_review_id': id});
  }

  Future<void> trackVisit(String id) async {
    await rpc('track_restaurant_visit', {'p_restaurant_id': id});
  }

  Future<String> upload({
    required String bucket,
    required Uint8List bytes,
    required String extension,
    required String contentType,
  }) async {
    if (userId == null) throw StateError('Cần đăng nhập để tải tệp.');
    final path = '$userId/${DateTime.now().microsecondsSinceEpoch}.$extension';
    await client.storage
        .from(bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType),
        );
    return bucket == 'review-media'
        ? path
        : client.storage.from(bucket).getPublicUrl(path);
  }

  Future<String> mediaUrl(String path) async {
    if (path.startsWith('https://')) return path;
    return client.storage.from('review-media').createSignedUrl(path, 3600);
  }

  Future<Json> chat(String message, String? sessionId) async {
    final response = await client.functions.invoke(
      'food-chat',
      body: {'message': message, 'session_id': ?sessionId},
    );
    if (response.status != 200) {
      throw StateError('Không thể nhận phản hồi AI. Hãy thử lại sau.');
    }
    return Json.from(response.data as Map);
  }
}
