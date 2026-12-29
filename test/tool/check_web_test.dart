import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_web.dart';

void main() {
  late Directory site;
  setUp(() => site = Directory.systemTemp.createTempSync('check_web'));
  tearDown(() => site.deleteSync(recursive: true));

  void add(String path, String text) => File('${site.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(text);

  test('an ordinary build may go online', () {
    add('index.html', '<html><script>const task_key = "sk-short"</script>');
    add('assets/catalog/products.json', '{"id": "hoodie"}');
    expect(problemsIn(site, hosts: ['shop.example.com']), isEmpty);
  });

  // Put together here, so that no scanner takes them for real keys.
  for (final (path, text) in [
    ('assets/.env', 'A=1'),
    ('assets/upload.jks', ''),
    ('main.dart.js', 'x="${'sk'}-${'a1B2' * 12}"'),
    ('main.dart.js', 'x="${'AI'}za${'a1B2c' * 7}"'),
    ('main.dart.js', '-----BEGIN ${'PRIVATE'} KEY-----'),
    ('assets/a.json', '"${'postgres'}://user:word@db/x"'),
    ('main.dart.js', 'x="http://shop.example.com/api"'),
  ]) {
    test('$path with "$text" stays offline', () {
      add(path, text);
      expect(problemsIn(site, hosts: ['shop.example.com']), hasLength(1));
    });
  }

  test('the server for accounts is known', () {
    expect(privateHost(), isNotEmpty);
  });
}
