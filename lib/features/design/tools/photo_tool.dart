import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/models/design_model.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

/// Adds the user's own photos. Tapping the selected photo removes it.
class PhotoTool extends StatelessWidget {
  const PhotoTool({super.key});

  Future<void> _addPhoto(BuildContext context) async {
    final design = context.read<DesignModel>();
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file != null) design.addPhoto(await file.readAsBytes());
    } catch (error) {
      debugPrint('Could not open the photo: $error');
      if (context.mounted) showMessage(context, 'Could not open the photo');
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = context.watch<DesignModel>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: ToolAppBar(title: 'Photos', onDone: () => Navigator.pop(context)),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add a photo',
        onPressed: () => _addPhoto(context),
        child: const Icon(Icons.add_a_photo),
      ),
      body: design.photos.isEmpty
          ? const Center(
              child: Text(
                'Tap the camera button to add a photo',
                style: TextStyle(fontSize: 16, color: AppColors.mutedText),
              ),
            )
          : GridView.count(
              crossAxisCount: 2,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              padding: const EdgeInsets.all(16),
              children: [
                for (final photo in design.photos)
                  GestureDetector(
                    onTap: () =>
                        design.setPhoto(photo == design.photo ? null : photo),
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          width: 3,
                          color: photo == design.photo
                              ? AppColors.primary
                              : Colors.transparent,
                        ),
                      ),
                      child: Image.memory(photo, fit: BoxFit.cover),
                    ),
                  ),
              ],
            ),
    );
  }
}
