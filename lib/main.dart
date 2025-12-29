import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_recognizer/helper/storage_helper.dart';
import 'package:image_recognizer/model/face_registry.dart';
import 'package:image_recognizer/view/face_detection_screen.dart';
import 'package:http/http.dart' as http; // For HTTP requests
import 'dart:convert';                    // To encode data in JSON format

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    await StorageHelper.initialize();
    await FaceRegistry.initialize();
  } else {
    debugPrint('Warning: This app has limited functionality on web platforms');
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Face recognition - POC',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        listTileTheme: const ListTileThemeData(
          titleTextStyle: TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 17,
            color: Colors.black,
          ),
        ),
        useMaterial3: true,
      ),
      home: const FaceDetectionScreen(),
    );
  }
}
Future<void> markAttendance(String name) async {
  final now = DateTime.now();
  final url = 'https://script.google.com/macros/s/AKfycbwcJ0ZVG50oMm4fc1Waiw2TwYcmA9biCVjki4YBaxNWjjZfEyDjnxNWuzr0yrdjzsYxHw/exec'; // Replace with your URL

  print("🟡 Sending name: $name"); // DEBUG

  final response = await http.post(
    Uri.parse(url),
    headers: {"Content-Type": "application/json"},
    body: jsonEncode({
      'name': name,
      'date': '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
      'time': '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}',
    }),
  );

  if (response.statusCode == 200) {
    print("✅ Attendance marked");
  } else {
    print("❌ Error sending data: ${response.body}");
  }
}
