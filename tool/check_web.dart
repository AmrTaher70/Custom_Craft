// Looks for things that must not go online in a finished web build: files with
// settings or keys, texts that look like a key, and the address of the server
// for accounts, which is not ready for the public. Run it before a build is
// shared:
//
//   dart run tool/check_web.dart [build/web]
//
// It finds common mistakes, not every secret.
import 'dart:convert';
import 'dart:io';

final _privateNames = RegExp(
  r'(^|/)(\.env.*|\.git|id_rsa.*|id_ed25519.*|key\.properties|local\.properties'
  r'|appsettings.*\.json|service-?account.*\.json|.*\.(pem|key|p12|pfx|jks|keystore|sqlite|db|bak))(/|$)',
  caseSensitive: false,
);

final _keys = {
  'a private key': RegExp('-----BEGIN [A-Z ]*PRIVATE KEY-----'),
  'a key of Stability AI, OpenAI, Anthropic or Stripe':
      RegExp(r'\b[sr]k[-_](live_|test_|proj-|ant-)?[A-Za-z0-9_-]{24,}'),
  'a Google key': RegExp(r'\bAIza[A-Za-z0-9_-]{35}'),
  'a GitHub token':
      RegExp(r'\b(gh[pousr]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{40,})'),
  'an Amazon key': RegExp(r'\b(AKIA|ASIA)[A-Z0-9]{16}\b'),
  'a Hugging Face token': RegExp(r'\bhf_[A-Za-z0-9]{30,}'),
  'a sign-in token':
      RegExp(r'\beyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]+'),
  'a database with its password': RegExp(
      r'\b(postgres(ql)?|mysql|mongodb(\+srv)?|redis)://[^\s:/@]+:[^\s@]+@'),
};

final _texts = {'html', 'js', 'mjs', 'json', 'css', 'txt', 'map', 'svg', 'md'};

/// What is wrong in [site], one line each. A found key is not repeated.
List<String> problemsIn(Directory site, {Iterable<String> hosts = const []}) {
  final problems = <String>[];
  for (final file in site.listSync(recursive: true).whereType<File>()) {
    final path =
        file.path.substring(site.path.length + 1).replaceAll(r'\', '/');
    if (_privateNames.hasMatch(path)) {
      problems.add('$path should not be in the build.');
    }
    if (!_texts.contains(path.split('.').last.toLowerCase())) continue;
    final text = utf8.decode(file.readAsBytesSync(), allowMalformed: true);
    for (final MapEntry(key: name, value: key) in _keys.entries) {
      if (key.hasMatch(text)) problems.add('$path seems to hold $name.');
    }
    for (final host in hosts) {
      if (text.contains(host)) problems.add('$path names the server $host.');
    }
  }
  return problems;
}

/// The server that the app uses when a build does not say `API_BASE_URL=`.
String privateHost([String config = 'lib/core/config.dart']) {
  final address = RegExp(r"'API_BASE_URL',\s*defaultValue: '([^']+)'")
      .firstMatch(File(config).readAsStringSync());
  if (address == null) throw StateError('$config has no API_BASE_URL.');
  return Uri.parse(address[1]!).host;
}

void main(List<String> arguments) {
  final site = Directory(arguments.firstOrNull ?? 'build/web');
  if (!File('${site.path}/index.html').existsSync()) {
    stderr.writeln('${site.path} holds no web build.');
    exit(1);
  }
  final problems = problemsIn(site, hosts: [privateHost()]);
  if (problems.isEmpty) {
    stdout.writeln('No keys or private addresses in ${site.path}.');
    return;
  }
  stderr.writeln('Do not share this build:\n${problems.join('\n')}');
  exit(1);
}
