import 'package:flutter_test/flutter_test.dart';
import 'package:toast_overlay/toast_overlay.dart';

ToastHistoryRecord rec(
  String title, {
  ToastStatus status = ToastStatus.info,
  String? subtitle,
  DateTime? at,
}) => ToastHistoryRecord(
  at: at ?? DateTime(2026, 1, 1, 12),
  status: status,
  title: title,
  subtitle: subtitle,
);

void main() {
  test('record round-trips through json', () {
    final r = ToastHistoryRecord(
      at: DateTime.utc(2026, 1, 2, 3),
      status: ToastStatus.error,
      title: 't',
      subtitle: 's',
      referenceId: 'r1',
    );
    expect(ToastHistoryRecord.fromJson(r.toJson()), r);
  });

  test('records are capped at capacity', () {
    final h = ToastHistory(capacity: 2)
      ..addRecord(rec('a'))
      ..addRecord(rec('b'))
      ..addRecord(rec('c'));
    expect(h.records.map((r) => r.title), ['b', 'c']);
    expect(h.entries, hasLength(2));
  });

  test('filter by status, query and time', () {
    final h = ToastHistory()
      ..addRecord(rec('Saved', at: DateTime(2026, 1, 1)))
      ..addRecord(
        rec(
          'Oops',
          status: ToastStatus.error,
          subtitle: 'disk full',
          at: DateTime(2026, 1, 3),
        ),
      )
      ..addRecord(rec('Sync', at: DateTime(2026, 1, 5)));
    expect(h.filter(statuses: {ToastStatus.error}).single.title, 'Oops');
    expect(h.filter(query: 'DISK').single.title, 'Oops');
    expect(h.filter(since: DateTime(2026, 1, 2)).map((r) => r.title), [
      'Oops',
      'Sync',
    ]);
    expect(h.filter(until: DateTime(2026, 1, 2)).single.title, 'Saved');
    expect(h.filter(), hasLength(3));
  });

  test('persists and restores through a store', () async {
    final store = MemoryToastHistoryStore();
    final first = ToastHistory(store: store)
      ..addRecord(rec('a'))
      ..addRecord(rec('b'));
    await first.flush();

    final second = ToastHistory(store: store);
    await second.restore();
    expect(second.records.map((r) => r.title), ['a', 'b']);
    expect(second.entries, hasLength(2));
  });

  test('restore ignores corrupt data', () async {
    final store = MemoryToastHistoryStore('not json');
    final h = ToastHistory(store: store);
    await h.restore();
    expect(h.records, isEmpty);
  });

  test('clear also clears the store', () async {
    final store = MemoryToastHistoryStore();
    final h = ToastHistory(store: store)..addRecord(rec('a'));
    await h.flush();
    h.clear();
    await h.flush();
    final again = ToastHistory(store: store);
    await again.restore();
    expect(again.records, isEmpty);
  });

  test('add(String) keeps working', () {
    final h = ToastHistory()..add('x');
    expect(h.entries, ['x']);
  });
}
