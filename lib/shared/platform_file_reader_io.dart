import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

Future<Uint8List> readPlatformFileBytes(
  PlatformFile file, {
  String failureMessage = 'Unable to read the selected file.',
}) async {
  final bytes = file.bytes;
  if (bytes != null) {
    return bytes;
  }

  final filePath = file.path;
  if (filePath == null || filePath.isEmpty) {
    throw FileSystemException(failureMessage);
  }

  return File(filePath).readAsBytes();
}
