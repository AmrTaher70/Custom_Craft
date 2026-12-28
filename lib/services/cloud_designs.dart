import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:custom_craft/core/config.dart';
import 'package:custom_craft/services/api_client.dart';

/// The name of a file in the account: a file never changes, so that it is only
/// sent once.
String fileNameOf(Uint8List bytes) =>
    _fileNames[bytes] ??= sha256.convert(bytes).toString();

/// Pictures are compared often, and reading all of one takes time.
final _fileNames = Expando<String>();

/// A design as the account has it.
class CloudDesign {
  const CloudDesign({
    required this.revision,
    this.project,
    this.name,
    this.folder,
    this.picture,
  });

  /// Goes up with every change.
  final int revision;

  /// The project as JSON. The server keeps it without looking inside.
  final String? project;
  final String? name;
  final String? folder;

  /// The file name of the picture.
  final String? picture;
}

/// The designs in the account of whoever is logged in.
///
/// SERVER_DESIGNS.md says how the server has to answer. Every method throws an
/// [ApiException] when it does not accept the request.
class CloudDesigns {
  const CloudDesigns(this._api);

  final ApiClient _api;

  /// Designs are private, so they are only sent over a safe connection, or to
  /// a server on the same computer during development.
  static bool isAvailableAt(String address) {
    final uri = Uri.tryParse(address);
    return uri != null &&
        (uri.scheme == 'https' ||
            uri.host == 'localhost' ||
            uri.host == '127.0.0.1');
  }

  static bool get isSetUp =>
      AppConfig.hasCloudDesigns && isAvailableAt(AppConfig.apiBaseUrl);

  /// The revision of every design, by id.
  Future<Map<String, int>> list() => _reading(() async {
        final answer = await _api.get('/Designs') as Map<String, dynamic>;
        return {
          for (final design in answer['designs'] as List)
            (design as Map)['id'] as String: design['revision'] as int,
        };
      });

  Future<CloudDesign> fetch(String id) => _reading(() async {
        final answer = await _api.get(_path(id)) as Map<String, dynamic>;
        return CloudDesign(
          revision: answer['revision'] as int,
          project: answer['project'] as String?,
          name: answer['name'] as String?,
          folder: answer['folder'] as String?,
          picture: answer['picture'] as String?,
        );
      });

  /// Stores [design] and returns its new revision. Its revision must be the
  /// one that the account has now, or 0 for a new design.
  Future<int> store(String id, CloudDesign design) => _reading(() async {
        final answer = await _api.put(_path(id), {
          'baseRevision': design.revision,
          'project': design.project,
          'name': design.name,
          'folder': design.folder,
          'picture': design.picture,
        }) as Map<String, dynamic>;
        return answer['revision'] as int;
      });

  Future<void> delete(String id, int revision) async {
    try {
      await _api.delete('${_path(id)}?baseRevision=$revision');
    } on ApiException catch (error) {
      if (!error.isNotFound) rethrow;
    }
  }

  /// Which of the [files] the account does not have yet.
  Future<Set<String>> missing(Iterable<String> files) => _reading(() async {
        final answer = await _api.post(
          '/DesignFiles/missing',
          {'files': files.toList()},
        ) as Map<String, dynamic>;
        return (answer['missing'] as List).cast<String>().toSet();
      });

  Future<void> storeFile(Uint8List bytes) =>
      _api.putBytes('/DesignFiles/${fileNameOf(bytes)}', bytes);

  Future<Uint8List> fetchFile(String file) async {
    final bytes = await _api.getBytes('/DesignFiles/$file');
    if (fileNameOf(bytes) != file) {
      throw const ApiException('A file arrived damaged', statusCode: 200);
    }
    return bytes;
  }

  static String _path(String id) => '/Designs/${Uri.encodeComponent(id)}';

  /// Turns an answer in another form into an [ApiException].
  Future<T> _reading<T>(Future<T> Function() read) async {
    try {
      return await read();
    } on TypeError catch (error) {
      throw ApiException('Unexpected answer: $error', statusCode: 200);
    }
  }
}
