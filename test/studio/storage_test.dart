import 'dart:io';

import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:vector_math/vector_math.dart' show Vector3;

import '../helpers.dart';

void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('designs'));
  tearDown(() async {
    await Hive.close();
    folder.deleteSync(recursive: true);
  });

  SavedDesign designWith(String id, List<String> photos) => SavedDesign(
        id: id,
        image: testPicture,
        project: DesignDocument(
          id: id,
          name: 'T-Shirt',
          createdAt: DateTime(2027),
          updatedAt: DateTime(2027, 1, int.parse(id)),
          productId: 'tshirt',
          modelVersion: 1,
          color: Colors.black,
          fabric: 'cotton',
          elements: [
            for (final file in photos)
              DesignElement(
                id: file,
                name: 'Photo',
                content: ImageContent(file),
                anchor: Anchor(
                  part: 'front',
                  position: Vector3.zero(),
                  normal: Vector3(0, 0, 1),
                ),
                width: 0.2,
              ),
          ],
        ),
      );

  test('opens the pictures that the app saved before the studio', () async {
    // Written by hive 2.2.3, which the app used until then.
    File('test/studio/old_app/designs.hive')
        .copySync('${folder.path}/designs.hive');
    final storage = HiveDesignStorage(folder: folder.path);
    final designs = await storage.load('user:Sara');
    expect(designs.single.image, testPicture);
    expect(designs.single.project, isNull);
    expect(await storage.load('guest'), hasLength(1));
  });

  test('keeps projects with their photos, newest last', () async {
    final storage = HiveDesignStorage(folder: folder.path);
    await storage.save('a', designWith('2', []));
    await storage.save('a', designWith('1', ['x']), photos: {'x': testPicture});
    final designs = await storage.load('a');
    expect([for (final design in designs) design.id], ['1', '2']);
    expect(await storage.loadPhotos('a', designs.first), {'x': testPicture});
    expect(await storage.load('b'), isEmpty);
  });

  test('deletes photos only when no design needs them', () async {
    final storage = HiveDesignStorage(folder: folder.path);
    final photos = {'x': testPicture, 'y': testPicture};
    await storage.save('a', designWith('1', ['x', 'y']), photos: photos);
    await storage.save('a', designWith('2', ['x']), photos: photos);
    await storage.delete('a', '1');
    final left = (await storage.load('a')).single;
    expect(await storage.loadPhotos('a', left), hasLength(1));
    expect(
      () => storage.loadPhotos('a', designWith('1', ['y'])),
      throwsStateError,
    );
  });
}
