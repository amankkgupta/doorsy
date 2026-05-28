export 'document_download_stub.dart'
    if (dart.library.io) 'document_download_io.dart'
    if (dart.library.html) 'document_download_web.dart';
