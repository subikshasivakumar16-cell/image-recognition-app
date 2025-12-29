import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:image_recognizer/helper/face_recognition.dart';
import 'package:image_recognizer/model/face_model.dart';
import 'package:image_recognizer/model/face_registry.dart';
import 'package:image_recognizer/view/face_registry_dialog.dart';

class LiveCameraScreen extends StatefulWidget {
  const LiveCameraScreen({super.key});

  @override
  State<LiveCameraScreen> createState() => _LiveCameraScreenState();
}

class _LiveCameraScreenState extends State<LiveCameraScreen> {
  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  bool _isCameraInitialized = false;
  bool _isProcessing = false;
  List<Face> _detectedFaces = [];
  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.accurate,
      enableTracking: true,
      minFaceSize: 0.15,
    ),
  );
  final FaceRecognition _faceRecognition = FaceRecognition();
  Size _imageSize = Size.zero;
  Timer? _timer;
  XFile? _lastCapturedImage;
  bool _canSave = false;
  String _recognizedName = "";

  @override
  void initState() {
    super.initState();
    _initializeCamera();
    _faceRecognition.loadModel();
  }

  Future<void> _initializeCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No cameras available'),
              duration: Duration(seconds: 3),
            ),
          );
        }
        return;
      }

      // Use the front camera if available
      final frontCamera = _cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => _cameras.first,
      );

      _cameraController = CameraController(
        frontCamera,
        ResolutionPreset.high,
        enableAudio: false,
      );

      await _cameraController!.initialize();

      if (!mounted) return;

      setState(() {
        _isCameraInitialized = true;
        _imageSize = Size(
          _cameraController!.value.previewSize!.height,
          _cameraController!.value.previewSize!.width,
        );
      });

      // Start face detection periodically
      _timer = Timer.periodic(const Duration(milliseconds: 300), (_) {
        _processCameraImage();
      });
    } catch (e) {
      debugPrint('Error initializing camera: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error initializing camera: $e'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Future<void> _processCameraImage() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized || _isProcessing) {
      return;
    }

    _isProcessing = true;

    try {
      final XFile imageFile = await _cameraController!.takePicture();
      _lastCapturedImage = imageFile;

      // Process the image with ML Kit
      final inputImage = InputImage.fromFilePath(imageFile.path);
      final List<Face> faces = await _faceDetector.processImage(inputImage);

      bool faceInOval = false;
      String recognizedName = "";
      List<({Face face, String name, bool isRecognized})> recognizedFaces = [];

      if (faces.isNotEmpty) {
        // Load the image for face recognition
        final imageBytes = await imageFile.readAsBytes();
        final image = img.decodeImage(imageBytes);

        if (image != null) {
          // Process each detected face
          for (final face in faces) {
            // Check if the face is inside the oval
            final Rect faceRect = face.boundingBox;

            // Calculate the oval dimensions
            final double ovalWidth = _imageSize.width * FaceOvalPainter.ovalWidthRatio;
            final double ovalHeight = _imageSize.height * FaceOvalPainter.ovalHeightRatio;

            // Calculate the oval position (centered)
            final double left = (_imageSize.width - ovalWidth) / 2;
            final double top = (_imageSize.height - ovalHeight) / 2;
            final Rect ovalRect = Rect.fromLTWH(left, top, ovalWidth, ovalHeight);

            // Check if the face is inside the oval
            final isInOval = _isRectInsideOval(faceRect, ovalRect);

            if (isInOval) {
              faceInOval = true;
            }

            // Generate facial vector for recognition
            final facialVector = await _faceRecognition.recognizeFace(image, face);

            // Find matching face in registry
            String name = "Unknown";
            bool isRecognized = false;

            if (facialVector.isNotEmpty && !kIsWeb) {
              final faceMatch = FaceRegistry.findFromList(facialVector, face.boundingBox);
              if (faceMatch != null) {
                name = faceMatch.user.name;
                isRecognized = faceMatch.isRecognized;

                // If this is the face in the oval, update the recognized name
                if (isInOval && isRecognized) {
                  recognizedName = name;
                }
              }
            }

            // Add to recognized faces list
            recognizedFaces.add((
              face: face,
              name: name,
              isRecognized: isRecognized
            ));
          }
        }
      }

      if (mounted) {
        setState(() {
          _detectedFaces = faces;
          _recognizedName = recognizedName;
          _canSave = faceInOval && faces.isNotEmpty;
        });
      }
    } catch (e) {
      debugPrint('Error processing camera image: $e');
    } finally {
      _isProcessing = false;
    }
  }

  bool _isRectInsideOval(Rect rect, Rect ovalRect) {
    // Get the center of the oval
    final double ovalCenterX = ovalRect.left + ovalRect.width / 2;
    final double ovalCenterY = ovalRect.top + ovalRect.height / 2;

    // Get the semi-axes of the oval
    final double a = ovalRect.width / 2; // semi-major axis
    final double b = ovalRect.height / 2; // semi-minor axis

    // Check if all four corners of the rectangle are inside the oval
    return _isPointInsideOval(rect.left, rect.top, ovalCenterX, ovalCenterY, a, b) &&
           _isPointInsideOval(rect.right, rect.top, ovalCenterX, ovalCenterY, a, b) &&
           _isPointInsideOval(rect.left, rect.bottom, ovalCenterX, ovalCenterY, a, b) &&
           _isPointInsideOval(rect.right, rect.bottom, ovalCenterX, ovalCenterY, a, b);
  }

  bool _isPointInsideOval(double x, double y, double centerX, double centerY, double a, double b) {
    // Ellipse equation: (x-h)²/a² + (y-k)²/b² <= 1
    // where (h,k) is the center, a is the semi-major axis, b is the semi-minor axis
    final double normalizedX = (x - centerX) / a;
    final double normalizedY = (y - centerY) / b;
    return normalizedX * normalizedX + normalizedY * normalizedY <= 1.0;
  }

  Future<void> _saveFace() async {
    if (_lastCapturedImage == null || !_canSave) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No valid face to save'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    // Pause face detection
    _timer?.cancel();

    try {
      // Load the image
      final imageBytes = await _lastCapturedImage!.readAsBytes();
      final image = img.decodeImage(imageBytes);

      if (image != null && _detectedFaces.isNotEmpty) {
        final face = _detectedFaces.first;

        // Generate facial vector
        final facialVector = await _faceRecognition.recognizeFace(image, face);

        if (facialVector.isNotEmpty) {
          // Show dialog to register the face
          if (mounted) {
            // Crop the face for display
            final croppedImage = _cropFace(image, face);
            final croppedImageBytes = img.encodeJpg(croppedImage);

            await RegisterFaceDialog(
              context: context,
              imageBytes: croppedImageBytes,
              person: User("", facialVector)
            ).show();

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Face saved successfully'),
                  duration: Duration(seconds: 2),
                ),
              );
            }
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Failed to generate facial vector'),
                duration: Duration(seconds: 2),
              ),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('Error saving face: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving face: $e'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      // Resume face detection
      if (mounted) {
        _timer = Timer.periodic(const Duration(milliseconds: 300), (_) {
          _processCameraImage();
        });
      }
    }
  }

  img.Image _cropFace(img.Image image, Face face) {
    double x = face.boundingBox.left - 10.0;
    double y = face.boundingBox.top - 10.0;
    double w = face.boundingBox.width + 20.0;
    double h = face.boundingBox.height + 20.0;

    // Ensure coordinates are within image bounds
    x = x < 0 ? 0 : x;
    y = y < 0 ? 0 : y;
    w = x + w > image.width ? image.width - x : w;
    h = y + h > image.height ? image.height - y : h;

    return img.copyCrop(image, x: x.round(), y: y.round(), width: w.round(), height: h.round());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _cameraController?.dispose();
    _faceDetector.close();
    _faceRecognition.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isCameraInitialized) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Face Detection'),
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Camera preview
                CameraPreview(_cameraController!),

                // Oval overlay
                CustomPaint(
                  painter: FaceOvalPainter(
                    faces: _detectedFaces,
                    imageSize: _imageSize,
                    recognizedName: _recognizedName,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Text(
                  'Detected faces: ${_detectedFaces.length}',
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: _canSave ? _saveFace : null,
                  icon: const Icon(Icons.save),
                  label: const Text('Save Face'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _canSave ? Colors.green : Colors.grey,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey.shade300,
                    disabledForegroundColor: Colors.grey.shade700,
                    minimumSize: const Size(double.infinity, 50),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class FaceOvalPainter extends CustomPainter {
  FaceOvalPainter({
    required this.faces,
    required this.imageSize,
    this.recognizedName = "",
  });

  final List<Face> faces;
  final Size imageSize;
  final String recognizedName;

  // Define the oval parameters relative to the screen size
  static const double ovalWidthRatio = 0.7; // Width of oval as a ratio of screen width
  static const double ovalHeightRatio = 0.8; // Height of oval as a ratio of screen height

  @override
  void paint(Canvas canvas, Size size) {
    // Calculate the oval dimensions
    final double ovalWidth = size.width * ovalWidthRatio;
    final double ovalHeight = size.height * ovalHeightRatio;

    // Calculate the oval position (centered)
    final double left = (size.width - ovalWidth) / 2;
    final double top = (size.height - ovalHeight) / 2;
    final Rect ovalRect = Rect.fromLTWH(left, top, ovalWidth, ovalHeight);

    // Default oval color is red (when no face is detected or face is outside)
    Color ovalColor = Colors.red;

    // Check if any face is inside the oval
    bool faceInsideOval = false;

    for (final Face face in faces) {
      // Get the face bounding box
      final Rect faceRect = face.boundingBox;

      // Scale the face rect to match the display size
      final double scaleX = size.width / imageSize.width;
      final double scaleY = size.height / imageSize.height;

      final Rect scaledFaceRect = Rect.fromLTRB(
        faceRect.left * scaleX,
        faceRect.top * scaleY,
        faceRect.right * scaleX,
        faceRect.bottom * scaleY,
      );

      // Check if the face is inside the oval
      if (isRectInsideOval(scaledFaceRect, ovalRect)) {
        faceInsideOval = true;
        break;
      }
    }

    // Set the oval color based on face position
    if (faceInsideOval) {
      ovalColor = Colors.green;
    }

    // Draw the oval
    canvas.drawOval(
      ovalRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = ovalColor
        ..strokeWidth = 5.0,
    );

    // Display the name if a face is recognized
    if (recognizedName.isNotEmpty && faceInsideOval) {
      final textPainter = TextPainter(textDirection: TextDirection.ltr)
        ..text = TextSpan(
            text: "Name: $recognizedName",
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                background: Paint()..color = Colors.blue.withAlpha(180),
                foreground: Paint()
                  ..color = Colors.white
                  ..isAntiAlias = true))
        ..layout(maxWidth: size.width * 0.8);

      // Position the text below the oval
      final double textX = (size.width - textPainter.width) / 2;
      final double textY = top + ovalHeight + 20;
      textPainter.paint(canvas, Offset(textX, textY));
    }
  }

  /// Check if a rectangle (face) is inside the oval
  bool isRectInsideOval(Rect rect, Rect ovalRect) {
    // Get the center of the oval
    final double ovalCenterX = ovalRect.left + ovalRect.width / 2;
    final double ovalCenterY = ovalRect.top + ovalRect.height / 2;

    // Get the semi-axes of the oval
    final double a = ovalRect.width / 2; // semi-major axis
    final double b = ovalRect.height / 2; // semi-minor axis

    // Check if all four corners of the rectangle are inside the oval
    return isPointInsideOval(rect.left, rect.top, ovalCenterX, ovalCenterY, a, b) &&
           isPointInsideOval(rect.right, rect.top, ovalCenterX, ovalCenterY, a, b) &&
           isPointInsideOval(rect.left, rect.bottom, ovalCenterX, ovalCenterY, a, b) &&
           isPointInsideOval(rect.right, rect.bottom, ovalCenterX, ovalCenterY, a, b);
  }

  /// Check if a point is inside the oval using the ellipse equation
  bool isPointInsideOval(double x, double y, double centerX, double centerY, double a, double b) {
    // Ellipse equation: (x-h)²/a² + (y-k)²/b² <= 1
    // where (h,k) is the center, a is the semi-major axis, b is the semi-minor axis
    final double normalizedX = (x - centerX) / a;
    final double normalizedY = (y - centerY) / b;
    return normalizedX * normalizedX + normalizedY * normalizedY <= 1.0;
  }

  @override
  bool shouldRepaint(FaceOvalPainter oldDelegate) {
    return oldDelegate.faces != faces || oldDelegate.imageSize != imageSize;
  }
}
