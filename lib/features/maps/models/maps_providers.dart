import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../auth/auth_notifier.dart';
import '../models/game_map.dart';
import '../personal_map_storage.dart';

final personalMapStorageProvider =
    Provider<PersonalMapStorage>((_) => PersonalMapStorage());

final mapsListProvider = FutureProvider<List<GameMap>>((ref) async {
  final token = ref.watch(authProvider.select((s) => s.token));
  if (token == null) return [];
  final api = ref.read(apiClientProvider);
  final list = await api.getList('/maps');
  return list
      .whereType<Map<String, dynamic>>()
      .map(GameMap.fromJson)
      .toList();
});

final mapByIdProvider =
    FutureProvider.family<GameMap?, String>((ref, id) async {
  final token = ref.watch(authProvider.select((s) => s.token));
  if (token == null) return null;
  final api = ref.read(apiClientProvider);
  try {
    final json = await api.getJson('/maps/$id');
    return GameMap.fromJson(json);
  } catch (_) {
    return null;
  }
});