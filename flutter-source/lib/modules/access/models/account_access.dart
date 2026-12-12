import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../controllers/app_controller.dart';

String? validateGuestUsername(String? value) =>
    RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9_.-]{2,31}$').hasMatch(value?.trim() ?? '')
    ? null
    : 'Use 3–32 letters, numbers, dots, dashes or underscores.';
String normalizeMobile(String value) =>
    value.replaceAll(RegExp(r'[ ()-]'), '').trim();
String? validateGuestMobile(String? value) =>
    RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(normalizeMobile(value ?? ''))
    ? null
    : 'Include your country code, for example +971501234567.';

enum AccessStep { credentials, code, profile }

class AccessFailure implements Exception {
  final String message;
  const AccessFailure(this.message);
}

class AccountAccessService {
  Uri get endpoint {
    final project = Firebase.app().options.projectId;
    if (emulate) {
      const override = String.fromEnvironment('EMULATOR_HOST');
      final host = override.isNotEmpty
          ? override
          : (!kIsWeb && defaultTargetPlatform == TargetPlatform.android
                ? '10.0.2.2'
                : '127.0.0.1');
      return Uri.parse(
        'http://$host:15001/$project/us-central1/accountAccess/',
      );
    }
    return Uri.https(
      'us-central1-$project.cloudfunctions.net',
      '/accountAccess/',
    );
  }

  Future<Map<String, dynamic>> request(
    String action,
    Map<String, dynamic> body, {
    String? bearer,
  }) async {
    try {
      final response = await http
          .post(
            endpoint.resolve(action),
            headers: {
              'Content-Type': 'application/json',
              if (bearer != null) 'Authorization': 'Bearer $bearer',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) throw const FormatException();
      if (response.statusCode != 200) {
        throw AccessFailure(
          decoded['error'] as String? ?? 'The request could not be completed.',
        );
      }
      return decoded;
    } on AccessFailure {
      rethrow;
    } on TimeoutException {
      throw const AccessFailure(
        'The account service timed out. Please try again.',
      );
    } catch (_) {
      throw const AccessFailure(
        'Cannot reach the Rainlight account service. Check the connection and try again.',
      );
    }
  }

  Future<Uint8List?> choosePhoto() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
      withData: true,
    );
    if (result == null) return null;
    final file = result.files.single;
    if (file.size > 8 * 1024 * 1024 ||
        file.bytes == null ||
        file.bytes!.isEmpty) {
      throw const AccessFailure('Choose a photo under 8 MB.');
    }
    final buffer = await ui.ImmutableBuffer.fromUint8List(file.bytes!);
    try {
      final description = await ui.ImageDescriptor.encoded(buffer);
      try {
        if (description.width * description.height > 32000000) {
          throw const AccessFailure('Choose a smaller photo.');
        }
        final ratio =
            256 /
            [
              description.width,
              description.height,
            ].reduce((a, b) => a > b ? a : b);
        final codec = await description.instantiateCodec(
          targetWidth: ratio < 1
              ? (description.width * ratio).round().clamp(1, 256)
              : description.width,
          targetHeight: ratio < 1
              ? (description.height * ratio).round().clamp(1, 256)
              : description.height,
        );
        try {
          final frame = await codec.getNextFrame();
          try {
            final data = await frame.image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            if (data == null) {
              throw const AccessFailure('Could not read this photo.');
            }
            return data.buffer.asUint8List(
              data.offsetInBytes,
              data.lengthInBytes,
            );
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
      } finally {
        description.dispose();
      }
    } on AccessFailure {
      rethrow;
    } catch (_) {
      throw const AccessFailure('Choose a readable JPEG, PNG or WebP photo.');
    } finally {
      buffer.dispose();
    }
  }
}
