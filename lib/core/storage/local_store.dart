import 'package:hive_flutter/hive_flutter.dart';

/// Thin wrapper around Hive. Everything is stored as plain
/// `Map<String, dynamic>` — no generated type adapters — since every cached
/// payload here is small, flat JSON that already round-trips through the
/// mock API as a map.
///
/// Two boxes:
/// - [cacheBoxName]: last-known-good GET responses, one entry per cache key.
///   Powers "view cached data while offline".
/// - [outboxBoxName]: attendance check-in/out events waiting to sync, keyed
///   by their client-generated event id. Survives app restart because Hive
///   persists to disk on every write.
///
/// Leave requests have no outbox: leave submission requires connectivity per
/// the assignment spec, so there is nothing to queue offline for leave.
class LocalStore {
  LocalStore._();

  static const String cacheBoxName = 'cache_box';
  static const String outboxBoxName = 'outbox_box';
  static const String _sequenceKey = '_outbox_sequence_counter';

  static late Box<dynamic> _cacheBox;
  static late Box<dynamic> _outboxBox;

  static Future<void> init() async {
    await Hive.initFlutter();
    _cacheBox = await Hive.openBox(cacheBoxName);
    _outboxBox = await Hive.openBox(outboxBoxName);
  }

  // ---- Cache (dashboard, attendance history, leave balance/requests) ----

  static Future<void> putCache(String key, Map<String, dynamic> value) {
    return _cacheBox.put(key, value);
  }

  static Map<String, dynamic>? getCache(String key) {
    final raw = _cacheBox.get(key);
    if (raw == null) return null;
    return Map<String, dynamic>.from(raw as Map);
  }

  // ---- Outbox (pending/synced/rejected attendance events) ----

  /// Returns the next sequence number, assigned once per event at creation
  /// time. This is the ordering authority for the sync engine — independent
  /// of Hive's own insertion order or wall-clock timestamps.
  static int nextSequence() {
    final current = (_cacheBox.get(_sequenceKey) as int?) ?? 0;
    final next = current + 1;
    _cacheBox.put(_sequenceKey, next);
    return next;
  }

  static Future<void> putOutboxEvent(Map<String, dynamic> event) {
    return _outboxBox.put(event['clientEventId'] as String, event);
  }

  /// All outbox events, sorted by [sequence] ascending so the sync engine
  /// always processes check-in before check-out for the same day.
  static List<Map<String, dynamic>> getOutboxEvents() {
    final events = _outboxBox.values
        .map((raw) => Map<String, dynamic>.from(raw as Map))
        .toList();
    events.sort((a, b) => (a['sequence'] as int).compareTo(b['sequence'] as int));
    return events;
  }

  static Map<String, dynamic>? getOutboxEvent(String clientEventId) {
    final raw = _outboxBox.get(clientEventId);
    if (raw == null) return null;
    return Map<String, dynamic>.from(raw as Map);
  }
}
