import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'toast_enums.dart';

/// One toast as recorded in [ToastHistory].
@immutable
class ToastHistoryRecord {
  const ToastHistoryRecord({
    required this.at,
    required this.status,
    required this.title,
    this.subtitle,
    this.referenceId,
  });

  factory ToastHistoryRecord.fromJson(Map<String, Object?> json) =>
      ToastHistoryRecord(
        at: DateTime.parse(json['at']! as String),
        status: ToastStatus.values.byName(json['status']! as String),
        title: json['title']! as String,
        subtitle: json['subtitle'] as String?,
        referenceId: json['referenceId'] as String?,
      );

  final DateTime at;
  final ToastStatus status;
  final String title;
  final String? subtitle;
  final String? referenceId;

  Map<String, Object?> toJson() => {
    'at': at.toIso8601String(),
    'status': status.name,
    'title': title,
    if (subtitle != null) 'subtitle': subtitle,
    if (referenceId != null) 'referenceId': referenceId,
  };

  /// The `HH:mm:ss.mmm [status] title — subtitle` line used by
  /// [ToastHistory.entries].
  String format() =>
      '${ToastHistory.timestamp(at)} [${status.shortName}] $title'
      '${subtitle == null || subtitle!.isEmpty ? '' : ' — $subtitle'}';

  @override
  bool operator ==(Object other) =>
      other is ToastHistoryRecord &&
      other.at == at &&
      other.status == status &&
      other.title == title &&
      other.subtitle == subtitle &&
      other.referenceId == referenceId;

  @override
  int get hashCode => Object.hash(at, status, title, subtitle, referenceId);
}

/// Where a [ToastHistory] keeps its records between launches. Implement it on
/// top of shared_preferences, a file, or anything that stores a string.
abstract interface class ToastHistoryStore {
  Future<String?> read();
  Future<void> write(String data);
}

/// A [ToastHistoryStore] held in memory; handy for tests.
class MemoryToastHistoryStore implements ToastHistoryStore {
  MemoryToastHistoryStore([this.data]);

  String? data;

  @override
  Future<String?> read() async => data;

  @override
  Future<void> write(String data) async => this.data = data;
}

/// A fixed-size ring of the most recent toasts, for a debug screen.
///
/// Replaces reaching into an app-specific logger: the package keeps the last
/// [capacity] entries and the host reads them whenever it wants. Give it a
/// [store] to keep structured [records] across launches, and use [filter] to
/// search them.
class ToastHistory {
  ToastHistory({this.capacity = 20, this.store}) : assert(capacity > 0);

  final int capacity;
  final ToastHistoryStore? store;
  final List<String> _entries = [];
  final List<ToastHistoryRecord> _records = [];
  Future<void> _pendingWrite = Future.value();
  Future<void>? _restoring;
  int _clears = 0;
  bool _saveQueued = false;

  /// Most recent last.
  List<String> get entries => List.unmodifiable(_entries);

  /// Structured entries, most recent last.
  List<ToastHistoryRecord> get records => List.unmodifiable(_records);

  void add(String entry) {
    _entries.add(entry);
    _trim(_entries);
  }

  /// Records [record], adds its formatted line to [entries], and persists.
  void addRecord(ToastHistoryRecord record) {
    _records.add(record);
    _trim(_records);
    add(record.format());
    _persist();
  }

  /// Records matching every given criterion. [query] is a case-insensitive
  /// substring of the title, subtitle or reference id; [since] and [until]
  /// are inclusive bounds.
  List<ToastHistoryRecord> filter({
    Set<ToastStatus>? statuses,
    String? query,
    DateTime? since,
    DateTime? until,
  }) {
    final needle = query?.toLowerCase();
    return List.unmodifiable(
      _records.where((r) {
        if (statuses != null && !statuses.contains(r.status)) return false;
        if (since != null && r.at.isBefore(since)) return false;
        if (until != null && r.at.isAfter(until)) return false;
        if (needle == null || needle.isEmpty) return true;
        return [
          r.title,
          r.subtitle,
          r.referenceId,
        ].any((field) => field != null && field.toLowerCase().contains(needle));
      }),
    );
  }

  void clear() {
    _clears++;
    _entries.clear();
    _records.clear();
    _persist();
  }

  /// Loads records from [store], placing them before anything added since.
  /// Missing or corrupt data is ignored. Saves made while this runs wait for
  /// it, so they cannot overwrite what has not been read yet.
  Future<void> restore() => _restoring = _restore();

  Future<void> _restore() async {
    final source = store;
    if (source == null) return;
    final clears = _clears;
    final List<ToastHistoryRecord> loaded;
    try {
      final raw = await source.read();
      if (raw == null) return;
      loaded = [
        for (final item in jsonDecode(raw) as List<Object?>)
          ToastHistoryRecord.fromJson(item! as Map<String, Object?>),
      ];
    } on Object catch (e) {
      debugPrint('[toast] could not restore history: $e');
      return;
    }
    if (clears != _clears) return;
    // A second restore reads back what the first one already loaded.
    final known = _records.toSet();
    loaded.removeWhere(known.contains);
    _records.insertAll(0, loaded);
    _trim(_records);
    _entries.insertAll(0, loaded.map((r) => r.format()));
    _trim(_entries);
  }

  /// Completes once every pending save has finished.
  Future<void> flush() => _pendingWrite;

  void _persist() {
    final target = store;
    if (target == null) return;
    // A save that has not started yet will pick this change up too.
    if (_saveQueued) return;
    _saveQueued = true;
    _pendingWrite = _pendingWrite
        .then((_) async {
          await _restoring;
          _saveQueued = false;
          final data = jsonEncode(_records.map((r) => r.toJson()).toList());
          await target.write(data);
        })
        .catchError((Object e) {
          debugPrint('[toast] could not save history: $e');
        });
  }

  void _trim(List<Object?> list) {
    if (list.length > capacity) list.removeRange(0, list.length - capacity);
  }

  /// A timestamp in the `HH:mm:ss.mmm` form used by the default entry format.
  static String timestamp([DateTime? at]) {
    final now = at ?? DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(now.hour)}:${two(now.minute)}:${two(now.second)}'
        '.${now.millisecond.toString().padLeft(3, '0')}';
  }
}

/// Called for every toast shown, for logging or analytics.
typedef ToastLogger = void Function(String entry);

/// Writes toast entries to the debug console.
void debugPrintToast(String entry) => debugPrint('[toast] $entry');
