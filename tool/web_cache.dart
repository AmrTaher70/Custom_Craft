// Lets browsers keep the web app, so that only the first visit downloads it.
// Run this after every `flutter build web` that goes online:
//
//   dart run tool/web_cache.dart [build/web]
//
// It writes the list of files into sw.js, and the version and the size of the
// engines into index.html. A
// page without a version, such as one from `flutter run`, keeps nothing.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// These always come from the server, or no page asks for them.
const _skipped = {
  'index.html',
  'sw.js',
  'flutter_service_worker.js',
  'version.json',
  'assets/NOTICES',
};

void main(List<String> arguments) {
  final site = Directory(arguments.firstOrNull ?? 'build/web');
  final files = {
    for (final file in site.listSync(recursive: true).whereType<File>())
      file.path.substring(site.path.length + 1).replaceAll(r'\', '/'): file,
  };
  final hashes = {
    for (final path in files.keys.toList()..sort())
      if (!_skipped.contains(path) && !path.split('/').last.startsWith('.'))
        path: '${sha256.convert(files[path]!.readAsBytesSync())}'
            .substring(0, 16),
  };

  _fill(files['sw.js']!, 'const FILES = {};',
      'const FILES = ${jsonEncode(hashes)};');
  // Also changes with sw.js itself.
  final version =
      '${sha256.convert(files['sw.js']!.readAsBytesSync())}'.substring(0, 12);
  _fill(files['index.html']!, "const VERSION = '';",
      "const VERSION = '$version';");
  // For the progress of the first download.
  final sizes = {
    for (final engine in ['canvaskit/', 'canvaskit/chromium/'])
      '${engine}canvaskit.wasm': files['${engine}canvaskit.wasm']!.lengthSync(),
  };
  _fill(files['index.html']!, 'const SIZES = {};',
      'const SIZES = ${jsonEncode(sizes)};');
  stdout.writeln('Version $version, ${hashes.length} files');
}

void _fill(File file, String empty, String filled) {
  final text = file.readAsStringSync();
  if (!text.contains(empty)) {
    stderr.writeln('${file.path} has no "$empty". Build the web app again.');
    exit(1);
  }
  file.writeAsStringSync(text.replaceFirst(empty, filled));
}
