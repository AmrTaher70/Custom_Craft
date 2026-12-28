// A stand-in for the account server, to try accounts and designs that follow
// the user. It only answers this computer and forgets everything when it stops.
//
//   dart run tool/stand_in/run.dart [port]
//   flutter run -d chrome --dart-define=CLOUD_DESIGNS=true
//       --dart-define=API_BASE_URL=http://127.0.0.1:8140/api
import 'dart:io';
import 'dart:typed_data';

import 'cloud_server.dart';

Future<void> main(List<String> arguments) async {
  final port = int.parse(arguments.firstOrNull ?? '8140');
  final cloud = CloudServer();
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  stdout.writeln('Stand-in server on http://127.0.0.1:$port/api');
  await for (final request in server) {
    final response = request.response;
    response.headers
      ..set('Access-Control-Allow-Origin', '*')
      ..set('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE')
      ..set('Access-Control-Allow-Headers', 'authorization, content-type');
    if (request.method != 'OPTIONS') {
      final body = await request.fold(
        BytesBuilder(),
        (bytes, part) => bytes..add(part),
      );
      final answer = cloud.handle(
        request.method,
        request.uri,
        request.headers.value('authorization'),
        body.takeBytes(),
      );
      stdout.writeln('${answer.status} ${request.method} ${request.uri}');
      response
        ..statusCode = answer.status
        ..add(answer.body);
    }
    await response.close();
  }
}
