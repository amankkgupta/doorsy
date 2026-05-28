import 'dart:io';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';

Future<String> downloadDocumentFromUri({
  required Uri uri,
  required String fileName,
}) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(uri);
    final response = await request.close();

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'Download failed with status ${response.statusCode}',
        uri: uri,
      );
    }

    final bytes = await consolidateHttpClientResponseBytes(response);
    final fileExtension = _fileExtension(fileName);
    final fileNameWithoutExtension = _fileNameWithoutExtension(fileName);
    final mimeType = _mimeTypeForFileName(fileName);

    if (Platform.isAndroid) {
      await FileSaver.instance.saveAs(
        name: fileNameWithoutExtension,
        bytes: bytes,
        fileExtension: fileExtension,
        mimeType: mimeType,
      );
      return 'Choose Downloads or Pictures to save $fileName';
    }

    await FileSaver.instance.saveFile(
      name: fileNameWithoutExtension,
      bytes: bytes,
      fileExtension: fileExtension,
      mimeType: mimeType,
    );
    return 'Saved $fileName';
  } finally {
    client.close(force: true);
  }
}

String _fileExtension(String fileName) {
  final parts = fileName.split('.');
  if (parts.length < 2) {
    return '';
  }
  return parts.last;
}

String _fileNameWithoutExtension(String fileName) {
  final parts = fileName.split('.');
  if (parts.length < 2) {
    return fileName;
  }
  parts.removeLast();
  return parts.join('.');
}

MimeType _mimeTypeForFileName(String fileName) {
  final extension = fileName.split('.').last.toLowerCase();
  switch (extension) {
    case 'pdf':
      return MimeType.pdf;
    case 'jpg':
    case 'jpeg':
      return MimeType.jpeg;
    case 'png':
      return MimeType.png;
    case 'webp':
      return MimeType.webp;
    default:
      return MimeType.other;
  }
}
