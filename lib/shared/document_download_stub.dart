Future<String> downloadDocumentFromUri({
  required Uri uri,
  required String fileName,
}) async {
  throw UnsupportedError(
    'Document download is not supported on this platform.',
  );
}
