import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_recognizer/helper/cordinates_translator.dart';
import 'package:image_recognizer/model/face_registry.dart';

class FaceDetectorPainter extends CustomPainter {
  FaceDetectorPainter(
    this.faces,
    this.imageSize,
    this.image,
  );
  final ui.Image image;
  final List<FaceMatch> faces;
  final Size imageSize;

  // Define the oval parameters relative to the screen size
  static const double ovalWidthRatio = 0.7; // Width of oval as a ratio of screen width
  static const double ovalHeightRatio = 0.8; // Height of oval as a ratio of screen height

  @override
  void paint(Canvas canvas, Size size) {
    // Draw the image
    canvas.drawImage(image, Offset.zero, Paint());

    // Calculate the oval dimensions
    final double ovalWidth = size.width * ovalWidthRatio;
    final double ovalHeight = size.height * ovalHeightRatio;

    // Calculate the oval position (centered)
    final double left = (size.width - ovalWidth) / 2;
    final double top = (size.height - ovalHeight) / 2;
    final Rect ovalRect = Rect.fromLTWH(left, top, ovalWidth, ovalHeight);

    // Default oval color is gray (when no face is detected)
    Color ovalColor = Colors.grey.withAlpha(180);

    // Check if any face is inside the oval
    bool faceInsideOval = false;
    bool faceOutsideOval = false;

    // Draw face rectangles and check if they're inside the oval
    for (final FaceMatch faceMeta in faces) {
      final faceBounding = faceMeta.boundingRect;
      final person = faceMeta.user;
      final left = translateX(faceBounding.left, size, imageSize);
      final top = translateY(faceBounding.top, size, imageSize);
      final right = translateX(faceBounding.right, size, imageSize);
      final bottom = translateY(faceBounding.bottom, size, imageSize);

      // Create face rectangle
      final Rect faceRect = Rect.fromLTRB(left, top, right, bottom);

      // Check if the face is inside the oval
      if (isRectInsideOval(faceRect, ovalRect)) {
        faceInsideOval = true;
      } else {
        faceOutsideOval = true;
      }

      // Draw face rectangle
      var path = Path();
      path
        ..moveTo(left, top)
        ..lineTo(right, top)
        ..lineTo(right, bottom)
        ..lineTo(left, bottom)
        ..lineTo(left, top);

      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = Colors.green
            ..strokeWidth = 1.7);

      // Draw name label
      final textPainter = TextPainter(textDirection: TextDirection.ltr)
        ..text = TextSpan(
            text: "Name: ${person.name}",
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                background: Paint()..color = Colors.blue,
                foreground: Paint()
                  ..color = Colors.white
                  ..isAntiAlias = false))
        ..layout(maxWidth: 200);

      textPainter.paint(canvas, Offset(left, top));
    }

    // Set the oval color based on face position
    if (faceInsideOval) {
      ovalColor = Colors.green.withAlpha(180);
    } else if (faceOutsideOval) {
      ovalColor = Colors.red.withAlpha(180);
    }

    // Draw the oval
    canvas.drawOval(
      ovalRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = ovalColor
        ..strokeWidth = 3.0,
    );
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
  bool shouldRepaint(FaceDetectorPainter oldDelegate) {
    return oldDelegate.imageSize != imageSize || oldDelegate.faces != faces;
  }
}
