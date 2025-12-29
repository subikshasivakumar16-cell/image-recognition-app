import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_recognizer/model/face_model.dart';
import 'package:image_recognizer/model/face_registry.dart';
import 'package:image_recognizer/helper/storage_helper.dart';
import 'package:image/image.dart' as img;

class RegisterFaceDialog extends StatelessWidget {
  final BuildContext context;
  final Uint8List imageBytes;
  final User person;
  const RegisterFaceDialog(
      {super.key,
      required this.imageBytes,
      required this.person,
      required this.context});

  Future<void> show() async {
    await showDialog(
        context: context,
        builder: (ctx) => RegisterFaceDialog(
            context: context, imageBytes: imageBytes, person: person));
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: MediaQuery.of(context).size.width * 0.7,
        child: Card(
          margin:
              EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              spacing: 10,
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.memory(imageBytes),
                TextField(
                  onChanged: (text) {
                    person.name = text;
                  },
                  decoration: const InputDecoration(
                      hintText: 'Name', border: OutlineInputBorder()),
                ),
                ElevatedButton(
                    onPressed: () async {
                      // Check and request storage permission
                      bool hasPermission =
                          await StorageHelper.checkStoragePermission();
                      if (!hasPermission) {
                        hasPermission =
                            await StorageHelper.requestStoragePermission();
                        if (!hasPermission) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(
                                    'Storage permission is required to save faces')),
                          );
                          return;
                        }
                      }

                      await FaceRegistry.addUser(person.copyWith(), imageBytes);
                      final path = await StorageHelper.getStoragePath();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Face saved at: $path')),
                      );
                      Navigator.pop(context);
                    },
                    child: const Text("Save this face"))
              ],
            ),
          ),
        ),
      ),
    );
  }
}
