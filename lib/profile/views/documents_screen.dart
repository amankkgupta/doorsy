import 'dart:math';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:doorstep/app_theme.dart';

class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  static const String _documentsBucket = 'documents';

  List<Map<String, dynamic>> _documents = const [];
  bool _isLoading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _loadDocuments();
  }

  Future<void> _loadDocuments() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      setState(() {
        _documents = const [];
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
          .from('documents')
          .select('document_id, document_name, document_value')
          .eq('user_id', userId)
          .eq('document_type', 'file');

      if (!mounted) {
        return;
      }

      setState(() {
        _documents = List<Map<String, dynamic>>.from(response)
            .where((item) => (item['document_value'] ?? '').toString().trim().isNotEmpty)
            .toList(growable: false);
      });
    } catch (error) {
      print(error);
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

  Future<void> _deleteDocument(Map<String, dynamic> document) async {
    final documentId = document['id'];
    if (documentId == null) {
      return;
    }

    try {
      await Supabase.instance.client.from('documents').delete().eq('id', documentId);

      if (!mounted) {
        return;
      }

      setState(() {
        _documents = _documents
            .where((item) => item['id'] != documentId)
            .toList(growable: false);
      });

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

  Future<void> _openDocument(String url) async {
    final resolvedUrl = await _resolveDocumentUrl(url);
    final uri = Uri.tryParse(resolvedUrl);
    if (uri == null) {
      return;
    }

    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (launched || !mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Unable to open document'),
        duration: Duration(seconds: 1),
      ),
    );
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Documents'),
      ),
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
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'No uploaded documents available yet.',
                    style: TextStyle(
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
                final documentName =
                    (document['document_name'] ?? 'Document').toString();
                final documentUrl = (document['document_url'] ?? '').toString();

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
                          onTap: () => _openDocument(documentUrl),
                          borderRadius: BorderRadius.circular(14),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.picture_as_pdf_rounded,
                                  color: AppTheme.seedColor,
                                  size: 22,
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
                );
              },
            );
          },
        ),
      ),
    );
  }
}
