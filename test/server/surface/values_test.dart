import 'package:flutter_test/flutter_test.dart';
import 'package:zehn_intelligence/src/server/surface/values.dart';

void main() {
  const v = ZiValues({
    'form': {
      'reason': 'other',
      'guests': 2,
      'tags': ['a', 'b'],
      'agree': true,
    },
  }, 'en');

  test('equals compares the value at the path with a literal', () {
    expect(v.resolve({'path': '/form/reason', 'equals': 'other'}, null), isTrue);
    expect(v.resolve({'path': '/form/reason', 'equals': 'price'}, null), isFalse);
    expect(v.resolve({'path': '/form/guests', 'equals': 2.0}, null), isTrue); // 2 equals 2.0
    expect(v.resolve({'path': '/form/guests', 'equals': '2'}, null), isFalse); // a string never equals a number
    expect(v.resolve({'path': '/form/agree', 'equals': true}, null), isTrue);
    expect(v.resolve({'path': '/form/none', 'equals': 'x'}, null), isFalse);
  });

  test('equals on a list is true when the list holds the literal', () {
    expect(v.resolve({'path': '/form/tags', 'equals': 'b'}, null), isTrue);
    expect(v.resolve({'path': '/form/tags', 'equals': 'c'}, null), isFalse);
  });

  test('shown follows visible', () {
    expect(v.shown({'visible': {'path': '/form/reason', 'equals': 'price'}}, null), isFalse);
    expect(v.shown({'visible': {'path': '/form/agree'}}, null), isTrue);
    expect(v.shown({'visible': ''}, null), isFalse);
    expect(v.shown(const {}, null), isTrue);
  });

  test('paths, language maps, placeholders and formats read as before', () {
    const c = ZiValues({
      'name': {'uz': 'Kino', 'en': 'Cinema'},
      'price': 10000,
    }, 'en');
    expect(c.text({'path': '/name'}, null), 'Cinema');
    expect(c.text('{/price|money:UZS}', null), '10,000\u00A0UZS');
    expect(c.text({'path': 'title'}, {'title': 'Michael'}), 'Michael');
  });

  test('a sum of fractions shows without the noise, and compares as it came', () {
    const c = ZiValues({'total': 0.1 + 0.2}, 'en');
    expect(c.text({'path': '/total'}, null), '0.3');
    expect(c.text(r'Total: ${/total}', null), r'Total: $0.3');
    expect(c.text('{/total|money:USD}', null), '0.3\u00A0USD');
    expect(c.resolve({'path': '/total'}, null), 0.1 + 0.2);
  });

  test("a card in the conversation's language picks a language map that still arrives in the app's, then en", () {
    const c = ZiValues({
      'name': {'uz': 'Kino', 'en': 'Cinema'},
      'price': 10000,
    }, 'ru', mapLanguage: 'uz');
    expect(c.language, 'ru');
    expect(c.text({'path': '/name'}, null), 'Kino');
    expect(c.text({'en': 'Open', 'uz': 'Ochiq'}, null), 'Ochiq');
    const english = ZiValues({'name': {'uz': 'Kino', 'en': 'Cinema'}}, 'ru', mapLanguage: 'ru');
    expect(english.text({'path': '/name'}, null), 'Cinema');
    expect(c.text('{/price|money:UZS}', null), '10\u00A0000\u00A0UZS');
  });
}
