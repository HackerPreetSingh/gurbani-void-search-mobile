import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/core_providers.dart';
import '../data/hukamnama_file.dart';
import '../data/hukamnama_repository.dart';
import '../domain/hukamnama_entry.dart';

final hukamnamaRepositoryProvider = Provider<HukamnamaRepository>(
  (ref) => HukamnamaRepository(ref.watch(dioProvider), HukamnamaFile()),
);

/// The newest Hukamnama (null: no internet and nothing saved yet).
final hukamnamaLatestProvider = FutureProvider<HukamnamaResult?>(
  (ref) => ref.watch(hukamnamaRepositoryProvider).latest(),
);

/// The Hukamnama of one day ('2026-12-20').
final hukamnamaDayProvider = FutureProvider.family<HukamnamaResult?, String>((ref, key) async {
  final latest = await ref.watch(hukamnamaLatestProvider.future);
  if (latest != null && latest.entry.key == key) return latest;
  final now = DateTime.now();
  return ref.read(hukamnamaRepositoryProvider).forDay(
        HukamnamaEntry.parseKey(key)!,
        newest: latest?.entry.date ?? DateTime(now.year, now.month, now.day),
      );
});
