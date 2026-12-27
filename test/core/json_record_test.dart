import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/core/domain/json_record.dart';

void main() {
  test('typed accessors never invent values', () {
    final map = asJsonMap({
      'id': 'abc',
      'total_minor': 59000,
      'rating': '4.5',
      'active': true,
      'created_at': '2026-12-27T10:00:00Z',
      'tags': ['a', 1, 'b'],
    });
    expect(map.str('id'), 'abc');
    expect(map.str('missing'), isNull);
    expect(map.integer('total_minor'), 59000);
    expect(map.decimal('rating'), 4.5);
    expect(map.boolean('active'), isTrue);
    expect(map.date('created_at'), isNotNull);
    expect(map.stringList('tags'), ['a', 'b']);
    expect(asJsonMap('nope'), isEmpty);
    expect(asJsonMapList(null), isEmpty);
  });
}
