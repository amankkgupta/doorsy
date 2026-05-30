import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorsy/app_logger.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/shared/adaptive_page_route.dart';
import 'package:doorsy/shared/platform_file_reader.dart';
import 'package:doorsy/shared/refresh_debounce_mixin.dart';
import 'package:doorsy/shared/tablet_width_page.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({
    super.key,
    this.selectionMode = false,
    this.singleSelection = false,
    this.initialSelectedDocumentIds = const [],
  });

  final bool selectionMode;
  final bool singleSelection;
  final List<Object?> initialSelectedDocumentIds;

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _VaultTypeButton extends StatelessWidget {
  const _VaultTypeButton({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.isDisabled,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final bool isDisabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foregroundColor = isDisabled
        ? AppTheme.secondaryTextColor
        : isSelected
        ? AppTheme.seedColor
        : AppTheme.primaryTextColor;

    return Material(
      color: isSelected
          ? AppTheme.seedColor.withValues(alpha: 0.08)
          : const Color(0xFFF8FBFD),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: isDisabled ? null : onTap,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? AppTheme.seedColor : const Color(0xFFDCEBF1),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 19, color: foregroundColor),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: foregroundColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DocumentsScreenState extends State<DocumentsScreen>
    with RefreshDebounceMixin<DocumentsScreen> {
  static const String _documentsBucket = 'documents';
  static String? _cachedUserId;
  static List<Map<String, dynamic>> _cachedDocuments = const [];
  static bool _hasCachedDocuments = false;

  List<Map<String, dynamic>> _documents = const [];
  late Set<Object?> _selectedDocumentIds;
  bool _isLoading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _selectedDocumentIds = widget.initialSelectedDocumentIds.toSet();
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (_hasCachedDocuments && _cachedUserId == userId) {
      _documents = _cachedDocuments
          .map((item) => Map<String, dynamic>.from(item))
          .toList(growable: false);
      _isLoading = false;
      _error = null;
    } else {
      _loadDocuments();
    }
  }

  Future<void> _loadDocuments({bool forceRefresh = false}) async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      setState(() {
        _documents = const [];
        _isLoading = false;
        _error = null;
      });
      _cachedUserId = userId;
      _cachedDocuments = const [];
      _hasCachedDocuments = true;
      return;
    }

    if (!forceRefresh && _hasCachedDocuments && _cachedUserId == userId) {
      setState(() {
        _documents = _cachedDocuments
            .map((item) => Map<String, dynamic>.from(item))
            .toList(growable: false);
        _isLoading = false;
        _error = null;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await Supabase.instance.client
          .from('vault')
          .select('id, name, value, type')
          .eq('user_id', userId);

      if (!mounted) {
        return;
      }

      setState(() {
        _documents = List<Map<String, dynamic>>.from(response)
            .where((item) => (item['name'] ?? '').toString().trim().isNotEmpty)
            .toList(growable: false);
      });
      _cachedUserId = userId;
      _cachedDocuments = _documents
          .map((item) => Map<String, dynamic>.from(item))
          .toList(growable: false);
      _hasCachedDocuments = true;
    } catch (error) {
      AppLogger.log('$error');
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<PlatformFile?> _pickFile(BuildContext context) async {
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
    } on MissingPluginException {
      try {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.any,
          withData: true,
        );

        if (result == null || result.files.isEmpty) {
          return null;
        }

        return result.files.single;
      } on MissingPluginException {
        if (!context.mounted) {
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

  bool _isImageDocument(Map<String, dynamic> document) {
    final type = (document['type'] ?? '').toString().toLowerCase();
    if (type == 'text') {
      return false;
    }

    final name = (document['name'] ?? '').toString().toLowerCase();
    final value = (document['value'] ?? '').toString().toLowerCase();
    return name.endsWith('.jpg') ||
        name.endsWith('.jpeg') ||
        name.endsWith('.png') ||
        name.endsWith('.webp') ||
        value.endsWith('.jpg') ||
        value.endsWith('.jpeg') ||
        value.endsWith('.png') ||
        value.endsWith('.webp');
  }

  bool _isTextDocument(Map<String, dynamic> document) {
    return (document['type'] ?? '').toString().toLowerCase() == 'text';
  }

  FaIconData _documentTypeIcon(Map<String, dynamic> document) {
    if (_isImageDocument(document)) {
      return FontAwesomeIcons.image;
    }

    return FontAwesomeIcons.newspaper;
  }

  Future<String> _resolveDocumentUrl(String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return trimmed;
    }

    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.hasScheme) {
      return trimmed;
    }

    return Supabase.instance.client.storage
        .from(_documentsBucket)
        .createSignedUrl(trimmed, 60 * 5);
  }

  Future<void> _previewDocument(Map<String, dynamic> document) async {
    if (!_isImageDocument(document)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Preview is available only for image files.'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    final value = (document['value'] ?? '').toString();
    if (value.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to open this file.'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    try {
      final imageUrl = await _resolveDocumentUrl(value);
      if (!mounted) {
        return;
      }

      await Navigator.of(context).push(
        adaptivePageRoute<void>(
          builder: (_) {
            final preview = _VaultImagePreviewScreen(
              title: (document['name'] ?? 'Preview').toString(),
              imageUrl: imageUrl,
            );

            if (!kIsWeb) {
              return preview;
            }

            return TabletWidthPage(child: preview);
          },
        ),
      );
    } catch (error) {
      AppLogger.log('Vault preview failed: $error');
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to open this file.'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  Future<void> _openDocument(Map<String, dynamic> document) async {
    if (_isTextDocument(document)) {
      await _editTextDocument(document);
      return;
    }

    await _previewDocument(document);
  }

  Future<void> _showAddVaultDialog() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      return;
    }

    final nameController = TextEditingController();
    final textController = TextEditingController();
    PlatformFile? selectedFile;
    bool isSubmitting = false;
    String? errorMessage;
    bool didSubmit = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        bool isFileUpload = true;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> handleSubmit() async {
              final name = nameController.text.trim();
              final textValue = textController.text.trim();

              String finalName = name;
              if (finalName.isEmpty) {
                if (isFileUpload && selectedFile != null) {
                  finalName = selectedFile!.name;
                } else {
                  finalName = 'Text Document';
                }
              }

              if (isFileUpload && selectedFile == null) {
                setDialogState(() {
                  errorMessage = 'Please choose a file before submitting.';
                });
                return;
              }

              if (!isFileUpload && textValue.isEmpty) {
                setDialogState(() {
                  errorMessage = 'Please enter the text value.';
                });
                return;
              }

              setDialogState(() {
                isSubmitting = true;
                errorMessage = null;
              });

              try {
                String value = textValue;

                if (isFileUpload && selectedFile != null) {
                  final fileBytes = await _readFileBytes(selectedFile!);
                  final storagePath = _buildStoragePath(
                    userId,
                    selectedFile!.name,
                  );

                  await Supabase.instance.client.storage
                      .from(_documentsBucket)
                      .uploadBinary(
                        storagePath,
                        fileBytes,
                        fileOptions: FileOptions(
                          contentType: _contentTypeForFileName(
                            selectedFile!.name,
                          ),
                        ),
                      );

                  value = storagePath;
                }

                await Supabase.instance.client.from('vault').insert({
                  'user_id': userId,
                  'name': finalName,
                  'value': value,
                  'type': isFileUpload ? 'file' : 'text',
                });

                didSubmit = true;
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
              } catch (_) {
                setDialogState(() {
                  isSubmitting = false;
                  errorMessage = 'Unable to save right now. Please try again.';
                });
              }
            }

            final screenSize = MediaQuery.sizeOf(context);
            final dialogWidth = screenSize.width >= 720
                ? 520.0
                : screenSize.width - 32;
            final dialogMaxHeight = screenSize.height - 48;

            return PopScope(
              canPop: !isSubmitting,
              child: Dialog(
                insetPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                clipBehavior: Clip.antiAlias,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: dialogWidth,
                    maxHeight: dialogMaxHeight,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Add to Secure Vault',
                          style: TextStyle(
                            color: AppTheme.primaryTextColor,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Save a file or text value for faster bookings later.',
                          style: TextStyle(
                            color: AppTheme.secondaryTextColor,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Flexible(
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: _VaultTypeButton(
                                        label: 'File',
                                        icon: Icons.upload_file_rounded,
                                        isSelected: isFileUpload,
                                        isDisabled: isSubmitting,
                                        onTap: () {
                                          setDialogState(() {
                                            isFileUpload = true;
                                            errorMessage = null;
                                          });
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _VaultTypeButton(
                                        label: 'Text',
                                        icon: Icons.notes_rounded,
                                        isSelected: !isFileUpload,
                                        isDisabled: isSubmitting,
                                        onTap: () {
                                          setDialogState(() {
                                            isFileUpload = false;
                                            errorMessage = null;
                                          });
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                TextField(
                                  controller: nameController,
                                  enabled: !isSubmitting,
                                  textInputAction: TextInputAction.next,
                                  decoration: InputDecoration(
                                    labelText: isFileUpload
                                        ? 'File Name (Optional)'
                                        : 'Text Name (Optional)',
                                    filled: true,
                                    fillColor: const Color(0xFFF4FAFC),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(18),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                if (isFileUpload) ...[
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      onPressed: isSubmitting
                                          ? null
                                          : () async {
                                              final file = await _pickFile(
                                                context,
                                              );
                                              if (file == null) {
                                                return;
                                              }

                                              setDialogState(() {
                                                selectedFile = file;
                                                errorMessage = null;
                                              });
                                            },
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppTheme.seedColor,
                                        side: const BorderSide(
                                          color: AppTheme.seedColor,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 14,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.attach_file_rounded,
                                        size: 20,
                                      ),
                                      label: const Text(
                                        'Choose File',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (selectedFile != null) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 12,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEAF5F9),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: const Color(0xFFC9E1E9),
                                        ),
                                      ),
                                      child: Text(
                                        selectedFile!.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AppTheme.primaryTextColor,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ] else ...[
                                  TextField(
                                    controller: textController,
                                    enabled: !isSubmitting,
                                    minLines: 4,
                                    maxLines: 6,
                                    decoration: InputDecoration(
                                      labelText: 'Text Value',
                                      alignLabelWithHint: true,
                                      filled: true,
                                      fillColor: const Color(0xFFF4FAFC),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(18),
                                        borderSide: BorderSide.none,
                                      ),
                                    ),
                                  ),
                                ],
                                if (errorMessage != null) ...[
                                  const SizedBox(height: 12),
                                  Text(
                                    errorMessage!,
                                    style: const TextStyle(
                                      color: Color(0xFFB3261E),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: isSubmitting ? null : handleSubmit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.seedColor,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: isSubmitting
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Submit',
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
            );
          },
        );
      },
    );

    if (!didSubmit || !mounted) {
      return;
    }

    await _loadDocuments(forceRefresh: true);

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Vault item added successfully.')),
    );
  }

  Future<void> _editTextDocument(Map<String, dynamic> document) async {
    final documentId = document['id'];
    if (documentId == null) {
      return;
    }

    final updatedValue = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _EditTextDocumentDialog(
        documentId: documentId,
        documentName: (document['name'] ?? 'Text document').toString(),
        initialValue: (document['value'] ?? '').toString(),
      ),
    );

    if (updatedValue == null || !mounted) {
      return;
    }

    setState(() {
      _documents = _documents
          .map((item) {
            if (item['id'] != documentId) {
              return item;
            }
            return {...item, 'value': updatedValue, 'type': 'text'};
          })
          .toList(growable: false);
    });
    _cachedDocuments = _documents
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
    _hasCachedDocuments = true;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Text updated'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  Future<void> _deleteDocument(Map<String, dynamic> document) async {
    final documentId = document['id'];
    if (documentId == null) {
      return;
    }

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text('Delete document?'),
          content: const Text(
            'If you delete this document, you may need to upload it again while booking other services. Keep it saved if you want to avoid extra hassle next time.',
            style: TextStyle(
              color: AppTheme.secondaryTextColor,
              fontSize: 14,
              height: 1.5,
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          actions: [
            SizedBox(
              height: 42,
              child: ElevatedButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.seedColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Cancel',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 42,
              child: TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFD24B4B),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                child: const Text(
                  'Delete',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true) {
      return;
    }

    try {
      await Supabase.instance.client
          .from('vault')
          .delete()
          .eq('id', documentId);

      if (!mounted) {
        return;
      }

      setState(() {
        _documents = _documents
            .where((item) => item['id'] != documentId)
            .toList(growable: false);
      });
      _cachedDocuments = _documents
          .map((item) => Map<String, dynamic>.from(item))
          .toList(growable: false);
      _hasCachedDocuments = true;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Document deleted'),
          duration: Duration(seconds: 1),
        ),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to delete document'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  Future<void> _renameDocument(Map<String, dynamic> document) async {
    final documentId = document['id'];
    if (documentId == null) {
      return;
    }

    final currentName = (document['name'] ?? '').toString();
    final updatedName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _RenameDocumentDialog(
        documentId: documentId,
        initialName: currentName,
      ),
    );

    if (updatedName == null || !mounted) {
      return;
    }

    setState(() {
      _documents = _documents
          .map((item) {
            if (item['id'] != documentId) {
              return item;
            }
            return {...item, 'name': updatedName};
          })
          .toList(growable: false);
    });
    _cachedDocuments = _documents
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
    _hasCachedDocuments = true;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Document renamed'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  void _toggleSelection(Map<String, dynamic> document, bool isSelected) {
    final documentId = document['id'];
    if (documentId == null) {
      return;
    }

    setState(() {
      if (isSelected) {
        if (widget.singleSelection) {
          _selectedDocumentIds
            ..clear()
            ..add(documentId);
        } else {
          _selectedDocumentIds.add(documentId);
        }
      } else {
        _selectedDocumentIds.remove(documentId);
      }
    });
  }

  void _submitSelection() {
    final selectedDocuments = _documents
        .where((item) => _selectedDocumentIds.contains(item['id']))
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);

    Navigator.of(context).pop(selectedDocuments);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Secure Vault'),
        actions: [
          IconButton(
            onPressed: _isLoading || isRefreshDebouncing
                ? null
                : () => runDebouncedRefresh(
                    () => _loadDocuments(forceRefresh: true),
                  ),
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh vault',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddVaultDialog,
        backgroundColor: AppTheme.seedColor,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add_rounded),
      ),
      bottomNavigationBar: widget.selectionMode
          ? SafeArea(
              minimum: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _selectedDocumentIds.isEmpty
                          ? null
                          : _submitSelection,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.seedColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: Text(
                        widget.singleSelection
                            ? 'Select'
                            : _selectedDocumentIds.isEmpty
                            ? 'Select'
                            : 'Select (${_selectedDocumentIds.length})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          : null,
      body: SafeArea(
        child: Builder(
          builder: (context) {
            if (_isLoading) {
              return const Center(child: CircularProgressIndicator());
            }

            if (_error != null) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Unable to load documents right now.',
                    style: TextStyle(
                      color: AppTheme.secondaryTextColor,
                      fontSize: 15,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            if (_documents.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    widget.selectionMode
                        ? 'No vault items available to select yet.'
                        : 'No vault items available yet. Use the + button to add one.',
                    style: const TextStyle(
                      color: AppTheme.secondaryTextColor,
                      fontSize: 15,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              itemCount: _documents.length,
              itemBuilder: (context, index) {
                final document = _documents[index];
                final documentName = (document['name'] ?? 'Document')
                    .toString();
                final documentIcon = _documentTypeIcon(document);
                final isSelected = _selectedDocumentIds.contains(
                  document['id'],
                );

                return Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(18),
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
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: widget.selectionMode
                              ? () => _toggleSelection(document, !isSelected)
                              : () => _openDocument(document),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: AppTheme.seedColor.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: FaIcon(
                                    documentIcon,
                                    color: AppTheme.seedColor,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    documentName,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppTheme.primaryTextColor,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      widget.selectionMode
                          ? Checkbox(
                              value: isSelected,
                              activeColor: AppTheme.seedColor,
                              onChanged: (value) {
                                _toggleSelection(document, value ?? false);
                              },
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  onPressed: () => _renameDocument(document),
                                  icon: const Icon(
                                    Icons.drive_file_rename_outline_rounded,
                                    color: AppTheme.seedColor,
                                  ),
                                  tooltip: 'Rename document',
                                ),
                                IconButton(
                                  onPressed: () => _deleteDocument(document),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: Color(0xFFD24B4B),
                                  ),
                                  tooltip: 'Delete document',
                                ),
                              ],
                            ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _VaultImagePreviewScreen extends StatelessWidget {
  const _VaultImagePreviewScreen({required this.title, required this.imageUrl});

  final String title;
  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      backgroundColor: const Color(0xFFF6FBFD),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.8,
          maxScale: 4,
          child: Image.network(
            imageUrl,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Unable to load image preview.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.secondaryTextColor,
                    fontSize: 15,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _EditTextDocumentDialog extends StatefulWidget {
  const _EditTextDocumentDialog({
    required this.documentId,
    required this.documentName,
    required this.initialValue,
  });

  final Object documentId;
  final String documentName;
  final String initialValue;

  @override
  State<_EditTextDocumentDialog> createState() =>
      _EditTextDocumentDialogState();
}

class _EditTextDocumentDialogState extends State<_EditTextDocumentDialog> {
  late final TextEditingController _valueController;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _valueController = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _valueController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    final nextValue = _valueController.text.trim();
    if (nextValue.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter the text value.';
      });
      return;
    }

    if (nextValue == widget.initialValue.trim()) {
      Navigator.of(context).pop(nextValue);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await Supabase.instance.client
          .from('vault')
          .update({'value': nextValue, 'type': 'text'})
          .eq('id', widget.documentId);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(nextValue);
    } catch (error) {
      AppLogger.log('Vault text update failed: $error');
      if (!mounted) {
        return;
      }
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Unable to update right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(widget.documentName),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _valueController,
            enabled: !_isSubmitting,
            autofocus: true,
            maxLines: 5,
            textInputAction: TextInputAction.newline,
            decoration: InputDecoration(
              labelText: 'Text Value',
              alignLabelWithHint: true,
              filled: true,
              fillColor: const Color(0xFFF4FAFC),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              style: const TextStyle(
                color: Color(0xFFB3261E),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSubmitting ? null : _handleSave,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.seedColor,
            foregroundColor: Colors.white,
          ),
          child: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}

class _RenameDocumentDialog extends StatefulWidget {
  const _RenameDocumentDialog({
    required this.documentId,
    required this.initialName,
  });

  final Object documentId;
  final String initialName;

  @override
  State<_RenameDocumentDialog> createState() => _RenameDocumentDialogState();
}

class _RenameDocumentDialogState extends State<_RenameDocumentDialog> {
  bool _isSubmitting = false;
  String? _errorMessage;
  late String _currentValue;

  @override
  void initState() {
    super.initState();
    _currentValue = widget.initialName;
  }

  Future<void> _handleRename() async {
    final nextName = _currentValue.trim();
    if (nextName.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter a name.';
      });
      return;
    }

    if (nextName == widget.initialName.trim()) {
      Navigator.of(context).pop(nextName);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await Supabase.instance.client
          .from('vault')
          .update({'name': nextName})
          .eq('id', widget.documentId);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(nextName);
    } catch (error) {
      AppLogger.log('Vault rename failed: $error');
      if (!mounted) {
        return;
      }
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Unable to rename right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text('Rename document'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            initialValue: widget.initialName,
            enabled: !_isSubmitting,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onChanged: (value) {
              _currentValue = value;
            },
            onFieldSubmitted: (_) {
              if (!_isSubmitting) {
                _handleRename();
              }
            },
            decoration: InputDecoration(
              labelText: 'Document name',
              filled: true,
              fillColor: const Color(0xFFF4FAFC),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              style: const TextStyle(
                color: Color(0xFFB3261E),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSubmitting ? null : _handleRename,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.seedColor,
            foregroundColor: Colors.white,
          ),
          child: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Rename'),
        ),
      ],
    );
  }
}
