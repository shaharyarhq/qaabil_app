import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'member_api.dart';

class QuizAnswerFile {
  const QuizAnswerFile(this.file, this.name, {this.temporary = false});
  final XFile file;
  final String name;
  final bool temporary;
  Future<void> release() async {
    if (temporary) {
      try {
        await File(file.path).delete();
      } on FileSystemException {
        /* OS may have cleared cache. */
      }
    }
  }
}

class QuizAnswerPicker {
  static const _channel = MethodChannel('qaabil/video_picker');
  static Future<QuizAnswerFile?> pick() async {
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final result = await _channel.invokeMapMethod<String, dynamic>(
          'pickDocument',
          {'maxBytes': 10 * 1024 * 1024},
        );
        if (result == null) return null;
        return QuizAnswerFile(
          XFile(result['path'] as String),
          result['name'] as String,
          temporary: true,
        );
      }
      final file = await openFile(
        acceptedTypeGroups: [
          const XTypeGroup(
            label: 'Answer documents',
            extensions: [
              'pdf',
              'jpg',
              'jpeg',
              'png',
              'webp',
              'txt',
              'doc',
              'docx',
              'ppt',
              'pptx',
            ],
          ),
        ],
      );
      return file == null ? null : QuizAnswerFile(file, file.name);
    } on PlatformException catch (e) {
      throw ApiException(
        e.code == 'file_too_large' ? 'Choose a file up to 10 MB.' : 'Could not read the selected document. Choose another file or try again.',
      );
    }
  }
}
