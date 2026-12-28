import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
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

  test('keeps names and folders, also of designs without a picture', () async {
    final storage = HiveDesignStorage(folder: folder.path);
    final project = designWith('1', []).project;
    final design = SavedDesign(id: '1', project: project);
    await storage.save('ü', design);
    expect((await storage.load('ü')).single.image, isNull);
    await storage.label(
      'ü',
      design.copyWith(givenName: 'Beach', folder: () => 'Summer'),
    );
    final loaded = (await storage.load('ü')).single;
    expect((loaded.name, loaded.folder), ('Beach', 'Summer'));

    await storage.saveFolders('ü', ['Summer', 'Empty']);
    expect(await storage.loadFolders('ü'), ['Summer', 'Empty']);
    expect(await storage.loadFolders('b'), isEmpty);

    // A picture that was taken before stays when only the project is stored.
    await storage.save('ü', designWith('1', []));
    await storage.save('ü', design);
    expect((await storage.load('ü')).single.image, testPicture);
  });

  test('20 elements survive saving, a restart, changes and undo', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final model = StudioModel()
      ..start((await Catalog.load()).product('tshirt'));
    for (var i = 0; i < 20; i++) {
      model.add(
        i.isEven
            ? TextContent(text: 'Text $i', font: 'Lato', color: Colors.red)
            : model.addImage(Uint8List.fromList([...testPicture, i])),
        Anchor(
          part: i < 10 ? 'front' : 'back',
          position: Vector3(i / 100, 0.1, 0.12),
          normal: Vector3(0, 0, 1),
          turn: i / 10,
        ),
        0.05 + i / 100,
      );
    }
    final before = jsonEncode(model.design.toJson());
    await HiveDesignStorage(folder: folder.path).save(
      'a',
      SavedDesign(id: model.design.id, project: model.design),
      photos: model.images,
    );
    await Hive.close();

    final storage = HiveDesignStorage(folder: folder.path);
    final loaded = (await storage.load('a')).single;
    expect(jsonEncode(loaded.project!.toJson()), before);
    final photos = await storage.loadPhotos('a', loaded);
    expect(photos, hasLength(10));

    final opened = StudioModel()..open(loaded.project!, photos);
    opened
      ..update(opened.design.elements[7].copyWith(width: 0.4))
      ..removeAll([opened.design.elements[3]])
      ..goTo(0);
    expect(
        jsonEncode(opened.design.elements), jsonEncode(model.design.elements));
  });
}
