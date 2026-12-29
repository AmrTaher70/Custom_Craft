// Builds the web app, serves it on this computer and opens a public HTTPS link
// to it with Cloudflare Tunnel. On Windows, double-click preview.bat.
//
//   dart run tool/preview.dart [options]
//
//   --local              Only on this computer, without a public link
//   --port 8137          Another local port
//   --allowed-mail a@b   Only this person can open the link. Can be repeated
//   --tunnel name        Use a named tunnel of your Cloudflare account
//   --address https://…  The address of that named tunnel
//   --skip-build         Share the last build again
//
// Only the finished web build is served, never the project folder.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'check_web.dart';

/// The server in `ai_server/`, for the AI tools and the feedback. It answers
/// quick links and http://127.0.0.1:8137. Another address has to be added to
/// `WEB_APPS` in ai_server/wrangler.jsonc.
const _aiUrl = 'https://custom-craft-ai.custom-craft.workers.dev';

const _types = {
  'html': 'text/html; charset=utf-8',
  'js': 'text/javascript; charset=utf-8',
  'mjs': 'text/javascript; charset=utf-8',
  'json': 'application/json; charset=utf-8',
  'css': 'text/css; charset=utf-8',
  'wasm': 'application/wasm',
  'png': 'image/png',
  'jpg': 'image/jpeg',
  'webp': 'image/webp',
  'svg': 'image/svg+xml',
  'ico': 'image/x-icon',
  'ttf': 'font/ttf',
  'otf': 'font/otf',
};

Future<void> main(List<String> arguments) async {
  final Options options;
  try {
    options = Options.parse(arguments);
  } on FormatException catch (error) {
    stderr.writeln('${error.message}\nThe options are listed at the top of '
        'tool/preview.dart.');
    exitCode = 64;
    return;
  }
  if (!File('pubspec.yaml').existsSync()) {
    stderr.writeln('Start this from the project folder.');
    exitCode = 64;
    return;
  }
  exitCode = await Preview(options).run();
}

class Options {
  Options.parse(List<String> arguments) {
    final rest = [...arguments];
    String value(String name) {
      if (rest.isEmpty) throw FormatException('$name needs a value.');
      return rest.removeAt(0);
    }

    while (rest.isNotEmpty) {
      final name = rest.removeAt(0);
      switch (name) {
        case '--local':
          isLocal = true;
        case '--skip-build':
          skipBuild = true;
        case '--port':
          final number = int.tryParse(value(name));
          if (number == null || number < 1 || number > 65535) {
            throw const FormatException('--port needs a number up to 65535.');
          }
          port = number;
        case '--allowed-mail':
          allowedMails.add(value(name));
        case '--tunnel':
          tunnel = value(name);
        case '--address':
          address = value(name);
        default:
          throw FormatException('Unknown option $name.');
      }
    }
    if (tunnel != null && address == null) {
      throw const FormatException('--tunnel also needs --address.');
    }
    if (tunnel != null && allowedMails.isNotEmpty) {
      throw const FormatException(
        '--allowed-mail is for quick links. Set who may open a named tunnel in '
        'Cloudflare Access.',
      );
    }
  }

  bool isLocal = false;
  bool skipBuild = false;
  int port = 8137;
  final List<String> allowedMails = [];
  String? tunnel;
  String? address;
}

class Preview {
  Preview(this.options);

  final Options options;

  /// Builds take turns in two folders, so the link keeps working meanwhile.
  static const _folders = ['build/preview/a', 'build/preview/b'];
  Directory? _site;

  Process? _tunnel;
  String _local = '';
  String? _public;
  String _status = 'off (--local)';
  bool _isStopping = false;
  final _stopped = Completer<int>();

  Future<int> run() async {
    if (options.skipBuild) _site = _lastBuild();
    if (_site == null && !await _build()) return 1;

    final HttpServer server;
    try {
      server = await _bind();
    } on SocketException catch (error) {
      stderr.writeln('Could not start the local server: ${error.message}');
      return 1;
    }
    unawaited(_serve(server));
    _local = 'http://127.0.0.1:${server.port}';
    stdout.writeln('\nLocal:   $_local');

    final signals = [
      ProcessSignal.sigint.watch().listen((_) => _stop()),
      if (!Platform.isWindows)
        ProcessSignal.sigterm.watch().listen((_) => _stop()),
    ];
    final keys = _listenToKeys();
    if (options.isLocal) {
      stdout.writeln('Public:  off (--local)');
    } else {
      unawaited(_openTunnel());
    }
    stdout.writeln('Keys:    R rebuild   S status   L new link   Q stop\n');

    final code = await _stopped.future;
    for (final signal in signals) {
      await signal.cancel();
    }
    await keys?.cancel();
    await server.close(force: true);
    stdout.writeln(
      options.isLocal ? 'Stopped.' : 'Stopped. The public link is closed.',
    );
    return code;
  }

  static Directory? _lastBuild() {
    final builds = [
      for (final folder in _folders)
        if (File('$folder/index.html').existsSync()) Directory(folder),
    ]..sort(
        (a, b) => File('${b.path}/index.html')
            .lastModifiedSync()
            .compareTo(File('${a.path}/index.html').lastModifiedSync()),
      );
    return builds.firstOrNull;
  }

  bool _isBuilding = false;

  Future<bool> _build() async {
    if (_isBuilding) return false;
    _isBuilding = true;
    final folder = _folders.firstWhere((folder) => folder != _site?.path);
    stdout.writeln('Building the preview. This takes a minute or two.');
    try {
      // No keys and no server address: anything in a web build can be read by
      // everyone who has the link.
      final process = await Process.start(
        'flutter',
        [
          'build',
          'web',
          '--release',
          '--no-wasm-dry-run',
          '--no-web-resources-cdn',
          '--dart-define=PREVIEW=true',
          '--dart-define=API_BASE_URL=',
          '--dart-define=AI_URL=$_aiUrl',
          '--dart-define=BUILD=${await _commit()}',
          '--output=$folder',
        ],
        runInShell: Platform.isWindows,
      );
      final output = StringBuffer();
      await Future.wait([
        process.stdout.transform(utf8.decoder).forEach(output.write),
        process.stderr.transform(utf8.decoder).forEach(output.write),
      ]);
      if (await process.exitCode != 0) {
        stderr.writeln('$output\nThe build failed. See the messages above.');
        return false;
      }
      final problems = problemsIn(Directory(folder), hosts: [privateHost()]);
      if (problems.isNotEmpty) {
        // Not left there for --skip-build.
        Directory(folder).deleteSync(recursive: true);
        stderr.writeln('Not shared:\n${problems.join('\n')}');
        return false;
      }
      final page = File('$folder/index.html');
      page.writeAsStringSync(
        page
            .readAsStringSync()
            .replaceFirst('<html>', '<html class="preview">'),
      );
      _site = Directory(folder);
      stdout.writeln('Built.');
      return true;
    } on ProcessException {
      stderr.writeln('Flutter was not found. Install it and add it to PATH: '
          'https://docs.flutter.dev/get-started');
      return false;
    } finally {
      _isBuilding = false;
    }
  }

  /// Feedback names it, so that it is clear which version somebody means.
  static Future<String> _commit() async {
    try {
      final commit = await Process.run('git', ['rev-parse', '--short', 'HEAD']);
      if (commit.exitCode != 0) return 'local';
      final changes = await Process.run('git', ['status', '--porcelain']);
      final isChanged = '${changes.stdout}'.trim().isNotEmpty;
      return '${commit.stdout}'.trim() + (isChanged ? '-changed' : '');
    } on ProcessException {
      return 'local';
    }
  }

  Future<HttpServer> _bind() async {
    try {
      return await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        options.port,
      );
    } on SocketException {
      // A named tunnel or a bookmark may depend on the port, so say it.
      stdout
          .writeln('Port ${options.port} is in use. Taking a free one. The AI '
              'tools and feedback then work through the public link only.');
      return HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    }
  }

  Future<void> _serve(HttpServer server) async {
    server.autoCompress = true;
    await for (final request in server) {
      unawaited(_answer(request));
    }
  }

  Future<void> _answer(HttpRequest request) async {
    final response = request.response;
    try {
      final file = _find(request.uri);
      response.headers
        ..set('X-Robots-Tag', 'noindex, nofollow')
        ..set('X-Content-Type-Options', 'nosniff')
        ..set('Referrer-Policy', 'no-referrer');
      if (request.method != 'GET' && request.method != 'HEAD') {
        response.statusCode = HttpStatus.methodNotAllowed;
      } else if (file == null) {
        response.statusCode = HttpStatus.notFound;
      } else {
        // Browsers ask every time, so a rebuild shows on the next load.
        final changed = file.lastModifiedSync().toUtc();
        final known = request.headers.ifModifiedSince;
        response.headers
          ..set(HttpHeaders.cacheControlHeader, 'no-cache')
          ..set(HttpHeaders.lastModifiedHeader, HttpDate.format(changed));
        if (known != null && changed.difference(known).inSeconds <= 0) {
          response.statusCode = HttpStatus.notModified;
        } else {
          response.headers.set(
            HttpHeaders.contentTypeHeader,
            _types[file.path.split('.').last] ?? 'application/octet-stream',
          );
          if (request.method == 'GET') {
            await response.addStream(file.openRead());
          }
        }
      }
      await response.close();
    } catch (_) {
      // The visitor left, or the address could not be read.
      try {
        response.statusCode = HttpStatus.badRequest;
        await response.close();
      } catch (_) {}
    }
  }

  /// The file at [uri], only when it is part of the build.
  File? _find(Uri uri) {
    final parts = uri.pathSegments.where((part) => part.isNotEmpty).toList();
    final isUnsafe = parts.any(
      (part) =>
          part.startsWith('.') ||
          part.contains('/') ||
          part.contains(r'\') ||
          part.contains(':') ||
          part.contains('\x00'),
    );
    if (isUnsafe) return null;
    final site = _site!.path;
    final file = File([
      site,
      ...parts.isEmpty ? ['index.html'] : parts
    ].join('/'));
    return file.existsSync() ? file : null;
  }

  Future<void> _openTunnel() async {
    _public = null;
    _status = 'connecting';
    final named = options.tunnel;
    final command = named == null
        ? [
            'tunnel',
            '--no-autoupdate',
            '--url',
            _local,
            for (final mail in options.allowedMails) ...[
              '--allowed-mail',
              mail
            ],
          ]
        : ['tunnel', '--no-autoupdate', 'run', '--url', _local, named];
    stdout.writeln('Public:  starting …');
    final Process process;
    try {
      process = _tunnel = await Process.start('cloudflared', command);
    } on ProcessException {
      _status = 'cloudflared was not found';
      stderr.writeln(
        'Public:  cloudflared was not found. Install it once, then start this '
        'again:\n'
        '         winget install --id Cloudflare.cloudflared',
      );
      return;
    }
    final log = <String>[];
    var isShown = false;
    void read(String line) {
      log.add(line);
      if (log.length > 15) log.removeAt(0);
      if (isShown) return;
      final address = named == null
          ? RegExp(r'https://[a-z0-9-]+\.trycloudflare\.com').stringMatch(line)
          : line.contains('Registered tunnel connection')
              ? options.address
              : null;
      if (address == null) return;
      isShown = true;
      unawaited(_announce(address, process));
    }

    for (final stream in [process.stdout, process.stderr]) {
      stream
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter())
          .listen(read);
    }
    final code = await process.exitCode;
    _tunnel = null;
    _public = null;
    _status = 'the tunnel closed';
    if (_isStopping) return;
    stderr.writeln('${log.join('\n')}\n'
        'Public:  the tunnel closed (code $code). The local address still '
        'works. Press L to open the link again.');
  }

  /// Shows [address] once it answers, which can take some seconds.
  Future<void> _announce(String address, Process tunnel) async {
    var works = false;
    for (var i = 0; i < 12 && !works && _tunnel == tunnel; i++) {
      await Future<void>.delayed(const Duration(seconds: 2));
      works = await _answers(address);
    }
    if (_isStopping || _tunnel != tunnel) return;
    _public = address;
    _status = works ? 'online' : 'not answering';
    stdout.writeln('Public:  $address');
    stdout.writeln(
      works
          ? 'Status:  online'
          : 'Status:  not answering from this computer yet. Try the link on a '
              'phone.',
    );
    if (options.tunnel == null) {
      stdout.writeln(
        '         This link is temporary. It ends when this window closes, and '
        'the next one is different.',
      );
    }
    stdout.writeln(
      options.allowedMails.isEmpty && options.tunnel == null
          ? '         Everyone who has the link can open it.'
          : '',
    );
    await _watch(address, tunnel, works);
  }

  static Future<bool> _answers(String address) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final request = await client.getUrl(Uri.parse(address));
      final response =
          await request.close().timeout(const Duration(seconds: 10));
      // With --allowed-mail, visitors first get a sign-in page.
      return response.statusCode < 400;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  /// Says when the link stops working, and when it is back.
  Future<void> _watch(String address, Process tunnel, bool wasOnline) async {
    var isOnline = wasOnline;
    while (true) {
      await Future<void>.delayed(const Duration(seconds: 20));
      if (_tunnel != tunnel) return;
      var works = await _answers(address);
      if (!works && isOnline) {
        // One lost answer is not worth a warning.
        await Future<void>.delayed(const Duration(seconds: 5));
        works = await _answers(address);
      }
      if (_isStopping || _tunnel != tunnel) return;
      if (works == isOnline) continue;
      isOnline = works;
      _status = works ? 'online' : 'not answering';
      final now = DateTime.now().toString().substring(11, 16);
      stdout.writeln(
        works
            ? 'Status:  online again since $now'
            : 'Status:  not answering since $now. Check the internet '
                'connection of this computer.',
      );
    }
  }

  void _showStatus() => stdout.writeln(
        'Local:   $_local\n'
        'Public:  ${_public ?? 'none'}\n'
        'Status:  $_status',
      );

  StreamSubscription<List<int>>? _listenToKeys() {
    if (!stdin.hasTerminal) return null;
    try {
      stdin
        ..echoMode = false
        ..lineMode = false;
    } on StdinException {
      // Then the keys need Enter after them.
    }
    return stdin.listen((bytes) async {
      for (final key in utf8.decode(bytes, allowMalformed: true).split('')) {
        switch (key.toLowerCase()) {
          case 'q' || '\x03':
            _stop();
          case 's':
            _showStatus();
          case 'l':
            if (options.isLocal) {
              stdout.writeln('Started with --local, so there is no link.');
            } else if (_tunnel != null) {
              stdout.writeln('The link is still open. S shows it.');
            } else {
              unawaited(_openTunnel());
            }
          case 'r':
            if (await _build()) {
              stdout.writeln('Updated. Reload the page to see it.');
            }
        }
      }
    });
  }

  void _stop() {
    if (_isStopping) return;
    _isStopping = true;
    if (stdin.hasTerminal) {
      try {
        stdin
          ..lineMode = true
          ..echoMode = true;
      } on StdinException {
        // Closing the window resets it.
      }
    }
    // Only the tunnel that this program started.
    _tunnel?.kill();
    _stopped.complete(0);
  }
}
