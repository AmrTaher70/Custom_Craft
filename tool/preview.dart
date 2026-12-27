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

const _types = {
  'html': 'text/html; charset=utf-8',
  'js': 'text/javascript; charset=utf-8',
  'mjs': 'text/javascript; charset=utf-8',
  'json': 'application/json; charset=utf-8',
  'css': 'text/css; charset=utf-8',
  'wasm': 'application/wasm',
  'png': 'image/png',
  'jpg': 'image/jpeg',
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
    final local = 'http://127.0.0.1:${server.port}';
    stdout.writeln('\nLocal:   $local');

    final signals = [
      ProcessSignal.sigint.watch().listen((_) => _stop()),
      if (!Platform.isWindows)
        ProcessSignal.sigterm.watch().listen((_) => _stop()),
    ];
    final keys = _listenToKeys(local);
    if (options.isLocal) {
      stdout.writeln('Public:  off (--local)');
    } else {
      unawaited(_openTunnel(local));
    }
    stdout.writeln('Keys:    R rebuild   Q stop\n');

    final code = await _stopped.future;
    for (final signal in signals) {
      await signal.cancel();
    }
    await keys?.cancel();
    await server.close(force: true);
    stdout.writeln('Stopped. The public link no longer works.');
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
          '--dart-define=STABILITY_API_KEY=',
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

  Future<HttpServer> _bind() async {
    try {
      return await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        options.port,
      );
    } on SocketException {
      // A named tunnel or a bookmark may depend on the port, so say it.
      stdout.writeln('Port ${options.port} is in use. Taking a free one.');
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

  Future<void> _openTunnel(String local) async {
    final named = options.tunnel;
    final command = named == null
        ? [
            'tunnel',
            '--no-autoupdate',
            '--url',
            local,
            for (final mail in options.allowedMails) ...[
              '--allowed-mail',
              mail
            ],
          ]
        : ['tunnel', '--no-autoupdate', 'run', '--url', local, named];
    stdout.writeln('Public:  starting …');
    final Process process;
    try {
      process = _tunnel = await Process.start('cloudflared', command);
    } on ProcessException {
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
      unawaited(_announce(address));
    }

    for (final stream in [process.stdout, process.stderr]) {
      stream
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter())
          .listen(read);
    }
    final code = await process.exitCode;
    _tunnel = null;
    if (_isStopping) return;
    stderr.writeln('${log.join('\n')}\n'
        'Public:  the tunnel closed (code $code). The local address still '
        'works. Press Q and start again for a new link.');
  }

  /// Shows [address] once it answers, which can take some seconds.
  Future<void> _announce(String address) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    var works = false;
    for (var i = 0; i < 12 && !works && !_isStopping; i++) {
      await Future<void>.delayed(const Duration(seconds: 2));
      try {
        final request = await client.getUrl(Uri.parse(address));
        final response = await request.close();
        await response.drain<void>();
        // With --allowed-mail, visitors first get a sign-in page.
        works = response.statusCode < 400;
      } catch (_) {
        // Not there yet.
      }
    }
    client.close(force: true);
    if (_isStopping) return;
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
  }

  StreamSubscription<List<int>>? _listenToKeys(String local) {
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
