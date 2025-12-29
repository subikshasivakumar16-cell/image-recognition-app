// This is a stub file for web platform compatibility
// It provides mock implementations of the tflite_flutter classes used in the app
import 'dart:math';

import 'package:flutter/foundation.dart';

class Interpreter {
  static Interpreter fromBuffer(List<int> buffer) {
    debugPrint('TFLite Web Stub: Creating mock interpreter');
    return Interpreter();
  }

  static Future<Interpreter> fromAsset(String assetName, {InterpreterOptions? options}) async {
    debugPrint('TFLite Web Stub: Loading mock interpreter from asset: $assetName');
    return Interpreter();
  }

  void run(List input, List output) {
    debugPrint('TFLite Web Stub: Running mock inference');
    // Mock implementation for web
    // Fill output with random values for testing
    try {
      if (output.isNotEmpty && output[0] is List) {
        final random = Random();
        for (int i = 0; i < output[0].length; i++) {
          output[0][i] = random.nextDouble() * 0.1; // Small random values
        }
      }
    } catch (e) {
      debugPrint('TFLite Web Stub: Error in mock run: $e');
    }
  }

  void close() {
    debugPrint('TFLite Web Stub: Closing mock interpreter');
    // No-op for web
  }
}

class InterpreterOptions {
  int? threads;
  bool? useNnApiForAndroid;
  bool? useMetalDelegateForIOS;

  InterpreterOptions({this.threads, this.useNnApiForAndroid, this.useMetalDelegateForIOS});
}

extension ListReshape on List {
  List reshape(List<int> shape) {
    debugPrint('TFLite Web Stub: Reshaping list with shape: $shape');
    // Return the original list for web
    return this;
  }
}
