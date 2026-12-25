import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'models/dracin_model.dart';

/// Riwayat nonton Drama, mengikuti pola progres anime:
/// disimpan lokal per judul, posisi diperbarui berkala saat menonton
/// dan saat keluar player, supaya membuka judul melanjutkan dari
/// episode dan detik terakhir.
class DracinHistoryService {
  DracinHistoryService._();
  static final DracinHistoryService instance = DracinHistoryService._();

  static const String _kKey = 'drama_watch_history_v1';
  static const int _kMaxItems = 60;

  SharedPreferences? _prefs;
  List<DracinHistoryModel>? _cache;

  Future<SharedPreferences> _getPrefs() async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<List<DracinHistoryModel>> getAll() async {
    if (_cache != null) return _cache!;
    try {
      final prefs = await _getPrefs();
      final raw = prefs.getString(_kKey);
      if (raw == null || raw.isEmpty) {
        _cache = const [];
        return _cache!;
      }
      final decoded = jsonDecode(raw);
      final list = decoded is List
          ? decoded
              .whereType<Map>()
              .map((e) =>
                  DracinHistoryModel.fromJson(Map<String, dynamic>.from(e)))
              .where((e) => e.slug.isNotEmpty)
              .toList()
          : <DracinHistoryModel>[];
      list.sort((a, b) => b.updatedAtMillis.compareTo(a.updatedAtMillis));
      _cache = list;
      return list;
    } catch (_) {
      _cache = const [];
      return _cache!;
    }
  }

  Future<DracinHistoryModel?> find({
    required String slug,
    String provider = '',
    String bookId = '',
  }) async {
    final all = await getAll();
    for (final item in all) {
      // bookId yang sama bisa ada di provider berbeda, jangan tertukar.
      if (bookId.isNotEmpty &&
          item.bookId == bookId &&
          (provider.isEmpty ||
              item.provider.isEmpty ||
              item.provider == provider)) {
        return item;
      }
      if (item.slug == slug &&
          (provider.isEmpty || item.provider == provider)) {
        return item;
      }
    }
    return null;
  }

  Future<void> save(DracinHistoryModel entry) async {
    if (entry.slug.isEmpty) return;
    final all = List<DracinHistoryModel>.from(await getAll());
    all.removeWhere((e) =>
        e.key == entry.key ||
        (entry.bookId.isNotEmpty &&
            e.bookId == entry.bookId &&
            (entry.provider.isEmpty ||
                e.provider.isEmpty ||
                e.provider == entry.provider)) ||
        (e.slug == entry.slug &&
            (entry.provider.isEmpty ||
                e.provider.isEmpty ||
                e.provider == entry.provider)));
    all.insert(0, entry);
    final trimmed = all.length > _kMaxItems ? all.sublist(0, _kMaxItems) : all;
    _cache = trimmed;
    try {
      final prefs = await _getPrefs();
      await prefs.setString(
        _kKey,
        jsonEncode(trimmed.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> remove(DracinHistoryModel entry) async {
    final all = List<DracinHistoryModel>.from(await getAll());
    all.removeWhere((e) => e.key == entry.key || e.slug == entry.slug);
    _cache = all;
    try {
      final prefs = await _getPrefs();
      await prefs.setString(
        _kKey,
        jsonEncode(all.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> clear() async {
    _cache = const [];
    try {
      final prefs = await _getPrefs();
      await prefs.remove(_kKey);
    } catch (_) {}
  }
}
