typedef CreateFreeOrderCallback =
    Future<void> Function({
      required String userId,
      required String applicantName,
      required String phone,
      required bool isMine,
      required String? supportPhone,
      required List<Object?> selectedDocumentIds,
    });

typedef CreatePaidOrderCallback =
    Future<String> Function({
      required String userId,
      required String applicantName,
      required String phone,
      required bool isMine,
      required String? supportPhone,
      required List<Object?> selectedDocumentIds,
    });

typedef StartPaidCheckoutCallback =
    Future<void> Function({
      required String orderId,
      required String userId,
      required String applicantName,
      required String phone,
      required bool isMine,
      required String? supportPhone,
      required num payableAmount,
      required List<Object?> selectedDocumentIds,
    });
