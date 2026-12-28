import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

typedef Answer = ({int status, Uint8List body});

class _Design {
  _Design(this.revision, this.content);

  int revision;
  Map<String, dynamic> content;
}

class _Account {
  _Account(this.userName, this.password);

  final String userName;
  final String password;
  final Map<String, _Design> designs = {};
  final Map<String, Uint8List> files = {};
}

/// Stands in for the real server in tests and on a developer's computer, and
/// shows what SERVER_DESIGNS.md means.
///
/// It forgets everything when it stops and keeps passwords as they are typed,
/// so it must never be used by real people.
class CloudServer {
  final Map<String, _Account> _accounts = {};
  final Map<String, _Account> _tokens = {};
  int _lastToken = 0;

  /// The designs of a user, for tests.
  Map<String, int> revisionsOf(String userName) => {
        for (final MapEntry(:key, :value) in _named(userName).designs.entries)
          key: value.revision,
      };

  Map<String, dynamic> contentOf(String userName, String id) =>
      _named(userName).designs[id]!.content;

  Set<String> filesOf(String userName) => _named(userName).files.keys.toSet();

  _Account _named(String userName) =>
      _accounts.values.firstWhere((account) => account.userName == userName);

  /// Makes an account and returns its login token.
  String register(String email, String userName, String password) {
    final account = _accounts[email] = _Account(userName, password);
    return _logIn(account);
  }

  String _logIn(_Account account) {
    final token = 'token-${++_lastToken}';
    _tokens[token] = account;
    return token;
  }

  /// All logins expire.
  void forgetLogins() => _tokens.clear();

  /// Answers a request to [uri], of which the path starts with "/api".
  Answer handle(
    String method,
    Uri uri,
    String? authorization,
    Uint8List body,
  ) {
    final path = uri.pathSegments.skip(1).toList();
    if (path case ['Account', final action]) {
      if (_publicAnswer(action, body) case final answer?) return answer;
    }
    final account = _tokens[authorization?.replaceFirst('Bearer ', '')];
    if (account == null) return _json(401, {'error': 'Log in first'});
    return switch ((method, path)) {
      ('POST', ['Account', 'LogOut']) => _json(200, {'success': true}),
      ('GET', ['Account', 'ProfilePicture']) => _json(200, ''),
      ('GET', ['Designs']) => _json(200, {
          'designs': [
            for (final MapEntry(:key, :value) in account.designs.entries)
              {'id': key, 'revision': value.revision},
          ],
        }),
      ('GET', ['Designs', final id]) => _fetch(account, id),
      ('PUT', ['Designs', final id]) => _store(account, id, _read(body)),
      ('DELETE', ['Designs', final id]) => _delete(
          account,
          id,
          int.parse(uri.queryParameters['baseRevision'] ?? '0'),
        ),
      ('POST', ['DesignFiles', 'missing']) => _json(200, {
          'missing': [
            for (final file in _read(body)['files'] as List)
              if (!account.files.containsKey(file)) file,
          ],
        }),
      ('PUT', ['DesignFiles', final file]) => _storeFile(account, file, body),
      ('GET', ['DesignFiles', final file]) => switch (account.files[file]) {
          null => _json(404, {'error': 'No such file'}),
          final bytes => (status: 200, body: bytes),
        },
      _ => _json(404, {'error': 'No such address'}),
    };
  }

  Answer? _publicAnswer(String action, Uint8List body) {
    switch (action) {
      case 'register':
        final form = _read(body);
        final email = form['email'] as String;
        if (_accounts.containsKey(email)) {
          return _json(400, 'This email is already in use!');
        }
        register(email, form['userName'] as String, form['password'] as String);
        return _json(200, {'success': true});
      case 'login':
        final form = _read(body);
        final account = _accounts[form['email']];
        if (account == null || account.password != form['password']) {
          return _json(401, 'Wrong email address or password');
        }
        return _json(
          200,
          {'token': _logIn(account), 'userName': account.userName},
        );
    }
    return null;
  }

  Answer _fetch(_Account account, String id) {
    final design = account.designs[id];
    if (design == null) return _json(404, {'error': 'No such design'});
    return _json(200, {...design.content, 'revision': design.revision});
  }

  Answer _store(_Account account, String id, Map<String, dynamic> sent) {
    final revision = account.designs[id]?.revision ?? 0;
    if (sent['baseRevision'] != revision) {
      return _json(409, {'revision': revision});
    }
    final content = {
      for (final key in ['project', 'name', 'folder', 'picture'])
        key: sent[key],
    };
    account.designs[id] = _Design(revision + 1, content);
    return _json(200, {'revision': revision + 1});
  }

  Answer _delete(_Account account, String id, int baseRevision) {
    final design = account.designs[id];
    if (design == null) return _json(404, {'error': 'No such design'});
    if (design.revision != baseRevision) {
      return _json(409, {'revision': design.revision});
    }
    account.designs.remove(id);
    return _json(200, {'success': true});
  }

  Answer _storeFile(_Account account, String file, Uint8List bytes) {
    if (sha256.convert(bytes).toString() != file) {
      return _json(400, {'error': 'The name does not fit the content'});
    }
    account.files[file] = bytes;
    return _json(200, {'success': true});
  }

  static Map<String, dynamic> _read(Uint8List body) =>
      jsonDecode(utf8.decode(body)) as Map<String, dynamic>;

  static Answer _json(int status, Object body) =>
      (status: status, body: utf8.encode(jsonEncode(body)));
}
