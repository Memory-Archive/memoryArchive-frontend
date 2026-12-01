import 'json_helpers.dart';

/// One page of a list, as the backend's pagination helper returns it:
/// `{ "items": [...], "meta": { "page", "limit", "total", "totalPages" } }`.
class Paged<T> {
  const Paged({required this.items, required this.page, required this.totalPages, required this.total});

  const Paged.empty()
      : items = const [],
        page = 1,
        totalPages = 0,
        total = 0;

  final List<T> items;
  final int page;
  final int totalPages;
  final int total;

  bool get hasMore => page < totalPages;

  Paged<R> map<R>(R Function(T item) convert) =>
      Paged(items: items.map(convert).toList(), page: page, totalPages: totalPages, total: total);
}

/// Reads `{items, meta}`. A plain list is accepted too (one page with
/// everything).
Paged<T> parsePaged<T>(Object? data, T Function(Map<String, dynamic> json) parseItem, String what) {
  if (data is List) {
    final items = [for (final item in data) parseItem(asJsonMap(item, what))];
    return Paged(items: items, page: 1, totalPages: 1, total: items.length);
  }
  final json = asJsonMap(data, what);
  final items = [for (final item in asJsonList(json['items'], '$what.items')) parseItem(asJsonMap(item, what))];
  final meta = json['meta'] is Map ? asJsonMap(json['meta'], '$what.meta') : const <String, dynamic>{};
  return Paged(
    items: items,
    page: readInt(meta, const ['page']) ?? 1,
    totalPages: readInt(meta, const ['totalPages']) ?? 1,
    total: readInt(meta, const ['total']) ?? items.length,
  );
}

/// Reads one object from `data`, either wrapped (`{ "memory": {...} }`) or
/// not.
Map<String, dynamic> unwrapObject(Object? data, String key, String what) {
  final json = asJsonMap(data, what);
  final inner = json[key];
  return inner is Map ? asJsonMap(inner, what) : json;
}

double? readDouble(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = json[key];
    if (value is num) return value.toDouble();
    if (value is String) {
      final parsed = double.tryParse(value);
      if (parsed != null) return parsed;
    }
  }
  return null;
}

bool readBool(Map<String, dynamic> json, List<String> keys, {bool fallback = false}) {
  for (final key in keys) {
    final value = json[key];
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) return value == 'true' || value == '1';
  }
  return fallback;
}
