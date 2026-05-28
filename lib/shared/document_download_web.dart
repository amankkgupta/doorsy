import 'package:web/web.dart' as web;

Future<String> downloadDocumentFromUri({
  required Uri uri,
  required String fileName,
}) async {
  final anchor = web.HTMLAnchorElement()
    ..href = uri.toString()
    ..download = fileName
    ..target = '_blank'
    ..rel = 'noopener';

  web.document.body?.appendChild(anchor);
  anchor.click();
  anchor.remove();

  return 'Opened $fileName in your browser.';
}
