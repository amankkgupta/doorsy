import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorsy/app_logger.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/home/models/service_item.dart';
import 'package:doorsy/home/viewmodels/home_view_model.dart';
import 'package:doorsy/product/views/payment_page.dart';
import 'package:doorsy/product/views/product_flow_types.dart';
import 'package:doorsy/profile/views/documents_screen.dart';
import 'package:doorsy/shared/adaptive_page_route.dart';
import 'package:doorsy/shared/platform_file_reader.dart';
import 'package:doorsy/shared/tablet_width_page.dart';
import 'package:doorsy/shared/time_slot_picker.dart';

class ApplicantDetailsScreen extends StatefulWidget {
  const ApplicantDetailsScreen({
    super.key,
    required this.service,
    required this.isFreeProduct,
    required this.totalChargeText,
    required this.totalChargeValue,
    required this.requiredDocuments,
    required this.otherRequirements,
    required this.isTimeSlotEnabled,
    required this.formatApplicantName,
    required this.isValidTenDigitPhone,
    required this.openTermsUrl,
    required this.paymentFlowLoading,
    required this.createFreeOrder,
    required this.createPaidOrder,
    required this.startPaidCheckout,
    required this.onPaymentSkipped,
  });

  final ServiceItem service;
  final bool isFreeProduct;
  final String totalChargeText;
  final num totalChargeValue;
  final List<String> requiredDocuments;
  final List<String> otherRequirements;
  final bool isTimeSlotEnabled;
  final String Function(String value) formatApplicantName;
  final bool Function(String value) isValidTenDigitPhone;
  final Future<void> Function() openTermsUrl;
  final ValueNotifier<bool> paymentFlowLoading;
  final CreateFreeOrderCallback createFreeOrder;
  final CreatePaidOrderCallback createPaidOrder;
  final StartPaidCheckoutCallback startPaidCheckout;
  final VoidCallback onPaymentSkipped;

  @override
  State<ApplicantDetailsScreen> createState() => _ApplicantDetailsScreenState();
}

class _ApplicantDetailsScreenState extends State<ApplicantDetailsScreen> {
  static const String _documentsBucket = 'documents';
  final TextEditingController _nameController = TextEditingController();
  final FocusNode _nameFocusNode = FocusNode();
  final Map<String, TextEditingController> _otherRequirementControllers = {};
  bool _isLoading = false;
  bool _isApplied = false;
  String? _errorMessage;
  String _phoneNumber = '';
  String _supportPhoneNumber = '';
  bool _isMine = true;
  bool _hasAgreedToShareDocuments = false;
  Map<String, Map<String, dynamic>> _selectedDocumentsByRequirement = const {};
  DateTime? _selectedTimeSlot;

  @override
  void initState() {
    super.initState();
    for (final req in widget.otherRequirements) {
      _otherRequirementControllers[req] = TextEditingController();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocusNode.dispose();
    for (final controller in _otherRequirementControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _formatNameField() {
    final formattedValue = widget.formatApplicantName(_nameController.text);
    if (formattedValue == _nameController.text) {
      return;
    }

    _nameController.value = TextEditingValue(
      text: formattedValue,
      selection: TextSelection.collapsed(offset: formattedValue.length),
    );
  }

  List<Object?> get _selectedDocumentIds => _selectedDocumentsByRequirement
      .values
      .map((item) => item['id'])
      .where((id) => id != null)
      .toSet()
      .toList(growable: false);

  Future<PlatformFile?> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        withData: true,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      );

      if (result == null || result.files.isEmpty) {
        return null;
      }

      return result.files.single;
    } on MissingPluginException catch (error) {
      AppLogger.log('Apply file picker missing plugin: $error');

      try {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.any,
          withData: true,
        );

        if (result == null || result.files.isEmpty) {
          return null;
        }

        return result.files.single;
      } on MissingPluginException catch (fallbackError) {
        AppLogger.log(
          'Apply fallback file picker missing plugin: $fallbackError',
        );
        if (!mounted) {
          return null;
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'File picker is not available yet. Please fully restart the app.',
            ),
          ),
        );
        return null;
      }
    } catch (error) {
      AppLogger.log('Apply file pick failed: $error');
      return null;
    }
  }

  Future<Uint8List> _readFileBytes(PlatformFile file) async {
    return readPlatformFileBytes(file);
  }

  String _buildStoragePath(String userId, String fileName) {
    final sanitizedFileName = fileName.replaceAll(
      RegExp(r'[^A-Za-z0-9._-]'),
      '_',
    );
    return '$userId/vault/${DateTime.now().millisecondsSinceEpoch}_$sanitizedFileName';
  }

  String _contentTypeForFileName(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    switch (extension) {
      case 'pdf':
        return 'application/pdf';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'application/octet-stream';
    }
  }

  Future<void> _selectFromVault(String requirementName) async {
    if (_isLoading) {
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();

    final result = await Navigator.of(context).push<List<Map<String, dynamic>>>(
      adaptivePageRoute<List<Map<String, dynamic>>>(
        builder: (_) =>
            const DocumentsScreen(selectionMode: true, singleSelection: true),
      ),
    );

    if (result == null || result.isEmpty) {
      return;
    }

    final selectedDoc = result.first;

    setState(() {
      _errorMessage = null;
      _selectedDocumentsByRequirement =
          Map<String, Map<String, dynamic>>.from(
              _selectedDocumentsByRequirement,
            )
            ..[requirementName] = {
              'id': selectedDoc['id'],
              'name': selectedDoc['name'],
              'value': selectedDoc['value'],
            };
    });
  }

  Future<void> _uploadDocumentForRequirement(String requirementName) async {
    if (_isLoading) {
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();

    final file = await _pickFile();
    if (file == null) {
      return;
    }

    setState(() {
      _errorMessage = null;
      _selectedDocumentsByRequirement =
          Map<String, Map<String, dynamic>>.from(
              _selectedDocumentsByRequirement,
            )
            ..[requirementName] = {
              'id': null,
              'name': file.name,
              'value': '',
              'file': file,
            };
    });
  }

  Future<void> _uploadPendingDocuments(String userId) async {
    final updatedDocuments = Map<String, Map<String, dynamic>>.from(
      _selectedDocumentsByRequirement,
    );

    for (final entry in updatedDocuments.entries) {
      final requirementName = entry.key;
      final document = Map<String, dynamic>.from(entry.value);
      if (document['id'] != null) {
        continue;
      }

      final file = document['file'];
      if (file is! PlatformFile) {
        throw Exception('Missing file for $requirementName.');
      }

      try {
        final fileBytes = await _readFileBytes(file);
        final storagePath = _buildStoragePath(userId, file.name);

        await Supabase.instance.client.storage
            .from(_documentsBucket)
            .uploadBinary(
              storagePath,
              fileBytes,
              fileOptions: FileOptions(
                contentType: _contentTypeForFileName(file.name),
              ),
            );

        final response = await Supabase.instance.client
            .from('vault')
            .insert({
              'user_id': userId,
              'name': file.name,
              'value': storagePath,
              'type': 'file',
            })
            .select('id, name, value')
            .single();

        updatedDocuments[requirementName] = {
          ...Map<String, dynamic>.from(response),
          'file': file,
        };
      } catch (error) {
        AppLogger.log(
          'Apply document upload failed for $requirementName: $error',
        );
        rethrow;
      }
    }

    _selectedDocumentsByRequirement = updatedDocuments;
  }

  Future<Object?> _saveOtherDetailToVault({
    required String userId,
    required String name,
    required String value,
  }) async {
    final client = Supabase.instance.client;
    final existingItems = await client
        .from('vault')
        .select('id')
        .eq('user_id', userId)
        .eq('name', name)
        .limit(1);

    if (existingItems.isNotEmpty) {
      final existingId = existingItems.first['id'];
      await client
          .from('vault')
          .update({'value': value, 'type': 'text'})
          .eq('id', existingId);
      return existingId;
    }

    final vaultResponse = await client
        .from('vault')
        .insert({
          'user_id': userId,
          'name': name,
          'value': value,
          'type': 'text',
        })
        .select('id')
        .single();

    return vaultResponse['id'];
  }

  Future<void> _selectTimeSlot() async {
    final pickedTimeSlot = await showTimeSlotPicker(
      context,
      selectedTimeSlot: _selectedTimeSlot,
    );
    if (pickedTimeSlot == null || !mounted) {
      return;
    }

    setState(() {
      _selectedTimeSlot = pickedTimeSlot;
    });
  }

  InputDecoration _inputDecoration({
    required String labelText,
    required String hintText,
  }) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: Color(0xFFDCEBF1)),
    );

    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      filled: true,
      fillColor: const Color(0xFFF6FBFD),
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: AppTheme.seedColor, width: 1.2),
      ),
      disabledBorder: border,
      border: border,
    );
  }

  Future<void> _handleSubmit() async {
    _formatNameField();
    final trimmedName = widget.formatApplicantName(_nameController.text);
    final trimmedPhone = _phoneNumber.trim();

    if (trimmedName.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter your name.';
      });
      return;
    }

    if (trimmedPhone.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter your phone number.';
      });
      return;
    }

    if (!widget.isValidTenDigitPhone(trimmedPhone)) {
      setState(() {
        _errorMessage = 'Phone number must be exactly 10 digits.';
      });
      return;
    }

    final trimmedSupportPhone = _supportPhoneNumber.trim();
    if (!_isMine && trimmedSupportPhone.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter the support number.';
      });
      return;
    }

    if (!_isMine && !widget.isValidTenDigitPhone(trimmedSupportPhone)) {
      setState(() {
        _errorMessage = 'Support number must be exactly 10 digits.';
      });
      return;
    }

    if (!_hasAgreedToShareDocuments) {
      setState(() {
        _errorMessage = 'Please agree to share the documents for this service.';
      });
      return;
    }

    if (widget.requiredDocuments.isNotEmpty &&
        _selectedDocumentsByRequirement.length <
            widget.requiredDocuments.length) {
      setState(() {
        _errorMessage =
            'Please select one document from Secure Vault for each requirement.';
      });
      return;
    }

    for (final req in widget.otherRequirements) {
      final text = _otherRequirementControllers[req]?.text.trim() ?? '';
      if (text.isEmpty) {
        setState(() {
          _errorMessage = 'Please provide details for $req.';
        });
        return;
      }
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null || userId.isEmpty) {
        throw Exception('User not signed in.');
      }

      await _uploadPendingDocuments(userId);

      for (final req in widget.otherRequirements) {
        final text = _otherRequirementControllers[req]?.text.trim() ?? '';
        if (text.isNotEmpty &&
            !_selectedDocumentsByRequirement.containsKey(req)) {
          final vaultDocumentId = await _saveOtherDetailToVault(
            userId: userId,
            name: req,
            value: text,
          );

          _selectedDocumentsByRequirement[req] = {'id': vaultDocumentId};
        }
      }

      if (widget.isFreeProduct) {
        await widget.createFreeOrder(
          userId: userId,
          applicantName: trimmedName,
          phone: trimmedPhone,
          isMine: _isMine,
          supportPhone: _isMine ? null : trimmedSupportPhone,
          selectedDocumentIds: _selectedDocumentIds,
          timeSlot: widget.isTimeSlotEnabled ? _selectedTimeSlot : null,
        );

        if (!mounted) {
          return;
        }

        context.read<HomeViewModel>().requestOrdersRefresh();
        setState(() {
          _isApplied = true;
        });
        return;
      }

      if (!mounted) {
        return;
      }

      final orderId = await widget.createPaidOrder(
        userId: userId,
        applicantName: trimmedName,
        phone: trimmedPhone,
        isMine: _isMine,
        supportPhone: _isMine ? null : trimmedSupportPhone,
        selectedDocumentIds: _selectedDocumentIds,
        timeSlot: widget.isTimeSlotEnabled ? _selectedTimeSlot : null,
      );

      if (!mounted) {
        return;
      }

      context.read<HomeViewModel>().requestOrdersRefresh();

      final skippedPayment = await Navigator.of(context).push<bool>(
        adaptivePageRoute<bool>(
          builder: (_) => TabletWidthPage(
            child: PaymentSummaryScreen(
              orderId: orderId,
              service: widget.service,
              applicantName: trimmedName,
              phone: trimmedPhone,
              isMine: _isMine,
              supportPhone: _isMine ? null : trimmedSupportPhone,
              totalChargeText: widget.totalChargeText,
              totalChargeValue: widget.totalChargeValue,
              selectedDocumentIds: _selectedDocumentIds,
              paymentFlowLoading: widget.paymentFlowLoading,
              startPaidCheckout: widget.startPaidCheckout,
            ),
          ),
        ),
      );

      if (!mounted) {
        return;
      }

      if (skippedPayment == true) {
        widget.onPaymentSkipped();
        return;
      }
    } on PostgrestException catch (error) {
      AppLogger.log('Applicant details submit failed: ${error.message}');
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = widget.isFreeProduct
            ? 'Unable to create your order right now.'
            : 'Unable to prepare your order right now.';
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = 'Unable to create the order right now.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _goToOrders() {
    context.read<HomeViewModel>().updateCurrentIndex(
      HomeViewModel.ordersTabIndex,
    );
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: widget.paymentFlowLoading,
      builder: (context, isPaymentFlowLoading, _) {
        final isBusy = _isLoading || isPaymentFlowLoading;

        return Scaffold(
          appBar: AppBar(title: const Text('Applicant Details')),
          bottomNavigationBar: _isApplied
              ? null
              : SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    decoration: const BoxDecoration(color: Color(0xFFF4FAFC)),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: const [
                          BoxShadow(
                            color: AppTheme.cardShadowColor,
                            blurRadius: 18,
                            offset: Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: isBusy
                                ? null
                                : () {
                                    setState(() {
                                      _hasAgreedToShareDocuments =
                                          !_hasAgreedToShareDocuments;
                                    });
                                  },
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Theme(
                                  data: Theme.of(context).copyWith(
                                    checkboxTheme: CheckboxThemeData(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ),
                                  child: Checkbox(
                                    value: _hasAgreedToShareDocuments,
                                    onChanged: isBusy
                                        ? null
                                        : (value) {
                                            setState(() {
                                              _hasAgreedToShareDocuments =
                                                  value ?? false;
                                            });
                                          },
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      const Text(
                                        'I agree to ',
                                        style: TextStyle(
                                          color: AppTheme.primaryTextColor,
                                          fontSize: 13,
                                          height: 1.4,
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: widget.openTermsUrl,
                                        child: const Text(
                                          'terms and conditions',
                                          style: TextStyle(
                                            color: AppTheme.seedColor,
                                            fontSize: 13,
                                            height: 1.4,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_errorMessage != null) ...[
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(
                                  color: Colors.redAccent,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              onPressed: isBusy ? null : _handleSubmit,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.seedColor,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.4,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                              Colors.white,
                                            ),
                                      ),
                                    )
                                  : const Text(
                                      'Book Service',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          body: SafeArea(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
              child: Stack(
                children: [
                  SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      0,
                      16,
                      _isApplied ? 20 : 220,
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: const [
                          BoxShadow(
                            color: AppTheme.cardShadowColor,
                            blurRadius: 18,
                            offset: Offset(0, 10),
                          ),
                        ],
                      ),
                      child: _isApplied
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 72,
                                  height: 72,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      colors: [
                                        Color(0xFF239D55),
                                        Color(0xFF53C87B),
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.check_rounded,
                                    color: Colors.white,
                                    size: 40,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                const Text(
                                  'Booking Successful',
                                  style: TextStyle(
                                    color: AppTheme.primaryTextColor,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Your booking has been created successfully.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppTheme.secondaryTextColor,
                                    fontSize: 14,
                                    height: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 22),
                                SizedBox(
                                  width: double.infinity,
                                  height: 48,
                                  child: ElevatedButton(
                                    onPressed: _goToOrders,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.seedColor,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                    child: const Text(
                                      'Go to Bookings',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Please fill in the details for the person booking this service.',
                                  style: TextStyle(
                                    color: AppTheme.secondaryTextColor,
                                    fontSize: 14,
                                    height: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 16),

                                TextField(
                                  controller: _nameController,
                                  focusNode: _nameFocusNode,
                                  enabled: !_isLoading,
                                  onEditingComplete: _formatNameField,
                                  onTapOutside: (_) => _formatNameField(),
                                  textCapitalization: TextCapitalization.words,
                                  textInputAction: TextInputAction.next,
                                  decoration: _inputDecoration(
                                    labelText: 'Name',
                                    hintText: 'Enter your full name',
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  enabled: !_isLoading,
                                  onChanged: (value) {
                                    _phoneNumber = value;
                                  },
                                  onTapOutside: (_) => FocusManager
                                      .instance
                                      .primaryFocus
                                      ?.unfocus(),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(10),
                                  ],
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.done,
                                  decoration: _inputDecoration(
                                    labelText: 'Phone Number',
                                    hintText: 'Enter your phone number',
                                  ),
                                ),
                                if (_isMine) ...[
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Note: We may call you for the further process.',
                                    style: TextStyle(
                                      color: AppTheme.secondaryTextColor,
                                      fontSize: 13,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                                if (!_isMine) ...[
                                  const SizedBox(height: 18),
                                  const Text(
                                    'Support Number',
                                    style: TextStyle(
                                      color: AppTheme.primaryTextColor,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextField(
                                    enabled: !_isLoading,
                                    onChanged: (value) {
                                      _supportPhoneNumber = value;
                                    },
                                    onTapOutside: (_) => FocusManager
                                        .instance
                                        .primaryFocus
                                        ?.unfocus(),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                      LengthLimitingTextInputFormatter(10),
                                    ],
                                    keyboardType: TextInputType.phone,
                                    textInputAction: TextInputAction.done,
                                    decoration: _inputDecoration(
                                      labelText: 'Support Number',
                                      hintText: 'Enter support phone number',
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Note: This is only for support and contact. We may call on this number for the further process.',
                                    style: TextStyle(
                                      color: AppTheme.secondaryTextColor,
                                      fontSize: 13,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                                if (widget.isTimeSlotEnabled) ...[
                                  const SizedBox(height: 16),
                                  const Text(
                                    'Time Slot (Optional)',
                                    style: TextStyle(
                                      color: AppTheme.primaryTextColor,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  InkWell(
                                    onTap: _selectTimeSlot,
                                    borderRadius: BorderRadius.circular(16),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 14,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: const Color(0xFFDCEBF1),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.calendar_month_rounded,
                                            color: AppTheme.seedColor,
                                            size: 20,
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              _selectedTimeSlot == null
                                                  ? 'Select Date & Time'
                                                  : '${_selectedTimeSlot!.day}/${_selectedTimeSlot!.month}/${_selectedTimeSlot!.year} at ${TimeOfDay.fromDateTime(_selectedTimeSlot!).format(context)}',
                                              style: TextStyle(
                                                color: _selectedTimeSlot == null
                                                    ? AppTheme
                                                          .secondaryTextColor
                                                    : AppTheme.primaryTextColor,
                                                fontSize: 15,
                                                fontWeight:
                                                    _selectedTimeSlot == null
                                                    ? FontWeight.w500
                                                    : FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          const Icon(
                                            Icons.chevron_right_rounded,
                                            color: AppTheme.secondaryTextColor,
                                            size: 20,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'At your selected time slot, please open the chat and send "Hi" so our team can connect with you quickly.',
                                    style: TextStyle(
                                      color: AppTheme.secondaryTextColor,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      height: 1.35,
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                ] else
                                  const SizedBox(height: 16),
                                const Text(
                                  'Documents',
                                  style: TextStyle(
                                    color: AppTheme.primaryTextColor,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                if (widget.requiredDocuments.isEmpty) ...[
                                  const SizedBox(height: 8),
                                  const Text(
                                    'No document requirements listed for this service.',
                                    style: TextStyle(
                                      color: AppTheme.secondaryTextColor,
                                      fontSize: 12,
                                      height: 1.4,
                                    ),
                                  ),
                                ] else ...[
                                  ...widget.requiredDocuments.map((
                                    requirementName,
                                  ) {
                                    final selectedDocument =
                                        _selectedDocumentsByRequirement[requirementName];
                                    final selectedName =
                                        (selectedDocument?['name'] ??
                                                'Document')
                                            .toString();

                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 10,
                                      ),
                                      child: Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF6FBFD),
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          border: Border.all(
                                            color: const Color(0xFFDCEBF1),
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.center,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    requirementName,
                                                    style: const TextStyle(
                                                      color: AppTheme
                                                          .primaryTextColor,
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      height: 1.4,
                                                    ),
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                OutlinedButton(
                                                  onPressed: isBusy
                                                      ? null
                                                      : () => _selectFromVault(
                                                          requirementName,
                                                        ),
                                                  style: OutlinedButton.styleFrom(
                                                    foregroundColor:
                                                        AppTheme.seedColor,
                                                    side: const BorderSide(
                                                      color: AppTheme.seedColor,
                                                    ),
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 14,
                                                          vertical: 10,
                                                        ),
                                                    minimumSize: Size.zero,
                                                    tapTargetSize:
                                                        MaterialTapTargetSize
                                                            .shrinkWrap,
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            12,
                                                          ),
                                                    ),
                                                  ),
                                                  child: const Text(
                                                    'Vault',
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                OutlinedButton(
                                                  onPressed: isBusy
                                                      ? null
                                                      : () =>
                                                            _uploadDocumentForRequirement(
                                                              requirementName,
                                                            ),
                                                  style: OutlinedButton.styleFrom(
                                                    foregroundColor:
                                                        AppTheme.seedColor,
                                                    side: const BorderSide(
                                                      color: AppTheme.seedColor,
                                                    ),
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 14,
                                                          vertical: 10,
                                                        ),
                                                    minimumSize: Size.zero,
                                                    tapTargetSize:
                                                        MaterialTapTargetSize
                                                            .shrinkWrap,
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            12,
                                                          ),
                                                    ),
                                                  ),
                                                  child: const Text(
                                                    "Upload",
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            if (selectedDocument != null) ...[
                                              const SizedBox(height: 5),
                                              Container(
                                                width: double.infinity,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 12,
                                                      vertical: 10,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: const Color(
                                                      0xFFDCEBF1,
                                                    ),
                                                  ),
                                                ),
                                                child: Text(
                                                  selectedName,
                                                  style: const TextStyle(
                                                    color: AppTheme
                                                        .primaryTextColor,
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    height: 1.4,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    );
                                  }),
                                ],
                                if (widget.otherRequirements.isNotEmpty) ...[
                                  const SizedBox(height: 16),
                                  const Text(
                                    'Other Requirements',
                                    style: TextStyle(
                                      color: AppTheme.primaryTextColor,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  ...widget.otherRequirements.map((req) {
                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 12,
                                      ),
                                      child: TextField(
                                        controller:
                                            _otherRequirementControllers[req],
                                        enabled: !_isLoading,
                                        onTapOutside: (_) => FocusManager
                                            .instance
                                            .primaryFocus
                                            ?.unfocus(),
                                        textCapitalization:
                                            TextCapitalization.sentences,
                                        decoration: _inputDecoration(
                                          labelText: req,
                                          hintText: 'Enter details for $req',
                                        ),
                                      ),
                                    );
                                  }),
                                ],
                              ],
                            ),
                    ),
                  ),
                  if (isPaymentFlowLoading)
                    Positioned.fill(
                      child: ColoredBox(
                        color: const Color(0xAAFFFFFF),
                        child: Center(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 32),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 20,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: const [
                                BoxShadow(
                                  color: AppTheme.cardShadowColor,
                                  blurRadius: 18,
                                  offset: Offset(0, 10),
                                ),
                              ],
                            ),
                            child: const Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 28,
                                  height: 28,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.8,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      AppTheme.seedColor,
                                    ),
                                  ),
                                ),
                                SizedBox(height: 14),
                                Text(
                                  'Processing payment...',
                                  style: TextStyle(
                                    color: AppTheme.primaryTextColor,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                SizedBox(height: 6),
                                Text(
                                  'Please wait while we update your payment status.',
                                  style: TextStyle(
                                    color: AppTheme.secondaryTextColor,
                                    fontSize: 13,
                                    height: 1.4,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
