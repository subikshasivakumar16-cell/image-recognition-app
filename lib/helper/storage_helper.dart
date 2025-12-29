import 'dart:convert';
import 'dart:io' as io;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/face_model.dart';

class StorageHelper {
  static const String _userDataKey = 'face_recognition_users';
  static late SharedPreferences _prefs;

  static Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
  }

  static Future<String> get _localPath async {
    if (kIsWeb) {
      // For web, return a dummy path
      return '/web_storage/faces';
    }

    io.Directory? directory;
    try {
      // Get the external storage directory
      if (io.Platform.isAndroid) {
        // Get external storage directory for Android
        directory =
            await io.Directory('/storage/emulated/0/Pictures/FaceRecognition')
                .create(recursive: true);
      } else if (io.Platform.isIOS) {
        // For iOS, we'll continue using the documents directory as external storage works differently
        final appDir = await getApplicationDocumentsDirectory();
        directory =
            await io.Directory('${appDir.path}/faces').create(recursive: true);
      }

      if (directory == null) {
        // Fallback to application documents directory if external storage is not available
        final appDir = await getApplicationDocumentsDirectory();
        directory =
            await io.Directory('${appDir.path}/faces').create(recursive: true);
      }
    } catch (e) {
      // Fallback to application documents directory if there's any error
      final appDir = await getApplicationDocumentsDirectory();
      directory =
          await io.Directory('${appDir.path}/faces').create(recursive: true);
    }

    return directory.path;
  }

  static Future<void> saveFaceImage(String userId, List<int> imageBytes) async {
    if (kIsWeb) {
      // For web, we can't save files to the filesystem
      debugPrint('File saving not supported on web');
      return;
    }

    final path = await _localPath;
    final file = io.File('$path/$userId.jpg');
    await file.writeAsBytes(imageBytes);
  }

  static Future<io.File?> getFaceImage(String userId) async {
    if (kIsWeb) {
      // For web, we can't access files from the filesystem
      debugPrint('File access not supported on web');
      return null;
    }

    final path = await _localPath;
    final file = io.File('$path/$userId.jpg');
    if (await file.exists()) {
      return file;
    }
    return null;
  }

  static Future<void> saveUsers(List<User> users) async {
    final List<Map<String, dynamic>> usersData = users
        .map((user) => {
              'id': user.id,
              'name': user.name,
              'vectorList': user.vectorList,
            })
        .toList();

    await _prefs.setString(_userDataKey, jsonEncode(usersData));
  }

  static Future<List<User>> loadUsers() async {
    final String? usersJson = _prefs.getString(_userDataKey);
    if (usersJson == null) return [];

    final List<dynamic> usersData = jsonDecode(usersJson);
    return usersData
        .map((userData) => User(
              userData['name'],
              (userData['vectorList'] as List).cast<double>(),
              id: userData['id'],
            ))
        .toList();
  }

  static Future<void> deleteUser(String userId) async {
    if (kIsWeb) {
      // For web, we can't delete files from the filesystem
      debugPrint('File deletion not supported on web');
      return;
    }

    final path = await _localPath;
    final file = io.File('$path/$userId.jpg');
    if (await file.exists()) {
      await file.delete();
    }
  }

  static Future<String> getStoragePath() async {
    final path = await _localPath;
    debugPrint('Face images are stored at: $path');
    return path;
  }

  static Future<bool> requestStoragePermission() async {
    if (kIsWeb) {
      // For web, we don't need storage permissions
      return true;
    }

    if (io.Platform.isAndroid) {
      try {
        // Create the directory path
        final dir = io.Directory('/storage/emulated/0/Pictures/FaceRecognition');
        // Try to create the directory
        await dir.create(recursive: true);
        return true;
      } catch (e) {
        debugPrint('Error requesting storage permission: $e');
        return false;
      }
    }
    return true; // iOS doesn't need explicit permission for app directory
  }

  static Future<bool> checkStoragePermission() async {
    if (kIsWeb) {
      // For web, we don't need storage permissions
      return true;
    }

    if (io.Platform.isAndroid) {
      try {
        final dir = io.Directory('/storage/emulated/0/Pictures/FaceRecognition');
        return await dir.exists();
      } catch (e) {
        return false;
      }
    }
    return true; // iOS doesn't need explicit permission for app directory
  }
}
