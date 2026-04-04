import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:doorsy/app_constants.dart';
import 'package:doorsy/app_routes.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/auth/viewmodels/auth_view_model.dart';

import '../models/service_item.dart';
import 'latest_news_screen.dart';
import '../viewmodels/home_view_model.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<HomeViewModel>(
      builder: (context, viewModel, _) {
        final pages = [
          HomeTab(viewModel: viewModel),
          const SupportTab(),
          const ChatTab(),
          const OrdersTab(),
          const LatestNewsScreen(isTab: true),
        ];

        return Scaffold(
          body: IndexedStack(
            index: viewModel.currentIndex,
            children: pages,
          ),
          bottomNavigationBar: NavigationBar(
            height: 76,
            selectedIndex: viewModel.currentIndex,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.assignment_late_outlined),
                selectedIcon: Icon(Icons.assignment_late_rounded),
                label: 'Requests',
              ),
              NavigationDestination(
                icon: Icon(Icons.chat_bubble_outline_rounded),
                selectedIcon: Icon(Icons.chat_bubble_rounded),
                label: 'Chats',
              ),
              NavigationDestination(
                icon: Icon(Icons.assignment_outlined),
                selectedIcon: Icon(Icons.assignment_rounded),
                label: 'Orders',
              ),
              NavigationDestination(
                icon: Icon(Icons.newspaper_outlined),
                selectedIcon: Icon(Icons.newspaper_rounded),
                label: 'News',
              ),
            ],
            onDestinationSelected: viewModel.updateCurrentIndex,
          ),
        );
      },
    );
  }
}

class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.viewModel});

  final HomeViewModel viewModel;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  String? _lastSyncedUserId;
  bool _hasRequestedBanners = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final authViewModel = context.watch<AuthViewModel>();
    final userId = authViewModel.user?.id;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      if (_lastSyncedUserId != userId) {
        _lastSyncedUserId = userId;
        widget.viewModel.syncProductsForUser(userId);
      }

      if (!_hasRequestedBanners) {
        _hasRequestedBanners = true;
        widget.viewModel.syncBanners();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final authViewModel = context.watch<AuthViewModel>();
    final userId = authViewModel.user?.id;
    final avatarUrl = authViewModel.user?.userMetadata?['avatar_url']?.toString();
    final viewModel = widget.viewModel;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Doorsy',
                  style: TextStyle(
                    color: AppTheme.primaryTextColor,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (authViewModel.isLoggedIn)
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => Navigator.pushNamed(
                      context,
                      AppRoutes.profile,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: const Color(0xFFDCEBF1)),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: avatarUrl != null && avatarUrl.isNotEmpty
                            ? Image.network(
                                avatarUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return const Icon(
                                    Icons.person_rounded,
                                    color: AppTheme.seedColor,
                                    size: 24,
                                  );
                                },
                              )
                            : const Icon(
                                Icons.person_rounded,
                                color: AppTheme.seedColor,
                                size: 24,
                              ),
                      ),
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 42,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pushNamed(
                      context,
                      AppRoutes.profile,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.seedColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'Login',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if(viewModel.bannerUrls.isNotEmpty) ...[
            _HomeBannerCarousel(
              key: ValueKey(viewModel.bannerUrls.join('|')),
              bannerUrls: viewModel.bannerUrls,
            ),
            const SizedBox(height: 18),
          ],
          if (viewModel.isLoadingProducts)
            const Padding(
              padding: EdgeInsets.only(top: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (viewModel.productsError != null)
            Padding(
              padding: const EdgeInsets.only(top: 20),
              child: Column(
                children: [
                  Text(
                    viewModel.productsError!,
                    style: const TextStyle(
                      color: AppTheme.secondaryTextColor,
                      fontSize: 15,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton(
                    onPressed: () => viewModel.loadProducts(userId),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          else ...[
            if (viewModel.personalizedServices.isNotEmpty) ...[
              const Text(
                'For You',
                style: TextStyle(
                  color: AppTheme.primaryTextColor,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              ...viewModel.personalizedServices.map(
                (service) => ServiceTile(service: service),
              ),
              const SizedBox(height: 8),
            ],
            const Text(
              'Explore Services',
              style: TextStyle(
                color: AppTheme.primaryTextColor,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            ...viewModel.services.map((service) => ServiceTile(service: service)),
          ],
        ],
      ),
    );
  }
}

class _HomeBannerCarousel extends StatefulWidget {
  const _HomeBannerCarousel({
    super.key,
    required this.bannerUrls,
  });

  final List<String> bannerUrls;

  @override
  State<_HomeBannerCarousel> createState() => _HomeBannerCarouselState();
}

class _HomeBannerCarouselState extends State<_HomeBannerCarousel> {
  late final PageController _pageController;
  Timer? _autoScrollTimer;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 1);
    _startAutoScroll();
  }

  @override
  void didUpdateWidget(covariant _HomeBannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bannerUrls.length != widget.bannerUrls.length) {
      _currentIndex = 0;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
      _startAutoScroll();
    }
  }

  void _startAutoScroll() {
    _autoScrollTimer?.cancel();
    if (widget.bannerUrls.length <= 1) {
      return;
    }

    _autoScrollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_pageController.hasClients) {
        return;
      }

      final nextIndex = (_currentIndex + 1) % widget.bannerUrls.length;
      _pageController.animateToPage(
        nextIndex,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final bannerHeight = constraints.maxWidth * 7 / 16;
            return SizedBox(
              height: bannerHeight,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: widget.bannerUrls.length,
                  onPageChanged: (index) {
                    if (!mounted) {
                      return;
                    }
                    setState(() {
                      _currentIndex = index;
                    });
                  },
                  itemBuilder: (context, index) {
                    final bannerUrl = widget.bannerUrls[index];
                    return Container(
                      color: Colors.white,
                      child: Image.network(
                        bannerUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: const Color(0xFFEAF5F9),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.image_outlined,
                              color: AppTheme.seedColor,
                              size: 42,
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
        if (widget.bannerUrls.length > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List<Widget>.generate(widget.bannerUrls.length, (index) {
              final isActive = index == _currentIndex;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: isActive ? 18 : 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: isActive
                      ? AppTheme.seedColor
                      : const Color(0xFFC9DDE5),
                  borderRadius: BorderRadius.circular(999),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }
}

class ServiceTile extends StatelessWidget {
  const ServiceTile({super.key, required this.service});

  final ServiceItem service;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Navigator.pushNamed(
            context,
            AppRoutes.productDetails,
            arguments: service,
          );
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(
                color: AppTheme.cardShadowColor,
                blurRadius: 14,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(
                      colors: service.colors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      Center(
                        child: Icon(
                          service.icon,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        service.title,
                        style: const TextStyle(
                          color: AppTheme.primaryTextColor,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        service.description,
                        style: const TextStyle(
                          color: AppTheme.secondaryTextColor,
                          fontSize: 12,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: AppTheme.secondaryTextColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class InfoTab extends StatelessWidget {
  const InfoTab({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(32),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x120B6E8A),
                  blurRadius: 24,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 86,
                  height: 86,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [AppTheme.seedColor, AppTheme.splashLight],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Icon(icon, color: Colors.white, size: 38),
                ),
                const SizedBox(height: 18),
                Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.primaryTextColor,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppTheme.secondaryTextColor,
                    fontSize: 15,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pushNamed(
                      context,
                      AppRoutes.profile,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.seedColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: const Text(
                      'Login',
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
  }
}

class SupportTab extends StatefulWidget {
  const SupportTab({super.key});

  @override
  State<SupportTab> createState() => _SupportTabState();
}

class _SupportTabState extends State<SupportTab> {
  static const String _documentsBucket = 'documents';

  List<Map<String, dynamic>> _requirements = const [];
  String? _lastUserId;
  int? _lastIndex;
  bool _hasAutoLoaded = false;
  bool _isLoading = false;
  Object? _error;

  Future<List<Map<String, dynamic>>> _fetchRequirements(String userId) async {
    final response = await Supabase.instance.client
        .from('requirements')
        .select('''
          requirement_id,
          requirement_name,
          requirement_desc,
          requirement_type,
          order_id,
          orders (
            order_id,
            applicant_name,
            product_name
          )
        ''')
        .eq('user_id', userId)
        .or('is_fixed.is.false,is_fixed.is.null')
        .order('requirement_id');

    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> _loadRequirements(String userId) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final items = await _fetchRequirements(userId);
      if (!mounted) {
        return;
      }

      setState(() {
        _requirements = items;
      });
    } catch (error) {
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

  void _scheduleLoad(String userId) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _loadRequirements(userId);
    });
  }

  Future<void> _closeRequirementDialog(BuildContext dialogContext) async {
    FocusScope.of(dialogContext).unfocus();
    await Future<void>.delayed(const Duration(milliseconds: 16));
    if (!dialogContext.mounted) {
      return;
    }
    Navigator.of(dialogContext).pop();
  }

  Future<void> _openTermsUrl() async {
    final uri = Uri.tryParse(AppConstants.termsUrl);
    if (uri == null) {
      return;
    }

    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<PlatformFile?> _pickFile(BuildContext context) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        withData: true,
        allowedExtensions: const [
          'pdf',
          'jpg',
          'jpeg',
          'png',
          'webp',
          'heic',
        ],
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
    if (file.bytes != null) {
      return file.bytes!;
    }

    final filePath = file.path;
    if (filePath == null || filePath.isEmpty) {
      throw const FileSystemException('Unable to read the selected file.');
    }

    return File(filePath).readAsBytes();
  }

  String _buildStoragePath(String userId, Object requirementId, String fileName) {
    final sanitizedFileName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return '$userId/${DateTime.now().millisecondsSinceEpoch}_$sanitizedFileName';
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
      case 'heic':
        return 'image/heic';
      default:
        return 'application/octet-stream';
    }
  }

  Future<void> _submitRequirement({
    required String userId,
    required Map<String, dynamic> requirement,
    PlatformFile? file,
    String? docValue,
  }) async {
    final client = Supabase.instance.client;
    final requirementId = requirement['requirement_id'];
    final requirementName =
        (requirement['requirement_name'] ?? 'Requirement').toString();
    final documentType = (requirement['requirement_type'] ?? '').toString().trim();

    try {
      if (file != null) {
        final fileBytes = await _readFileBytes(file);
        final storagePath = _buildStoragePath(userId, requirementId, file.name);

        await client.storage.from(_documentsBucket).uploadBinary(
          storagePath,
          fileBytes,
          fileOptions: FileOptions(
            contentType: _contentTypeForFileName(file.name),
          ),
        );

        docValue = storagePath;
      }

      final documentPayload = <String, dynamic>{
        'user_id': userId,
        'order_id': requirement['order_id'],
        'document_name': requirementName,
        'document_value': docValue,
      };

      if (documentType.isNotEmpty) {
        documentPayload['document_type'] = documentType;
      }

      await client.from('documents').insert(documentPayload);

      await client
          .from('requirements')
          .update({'is_fixed': true})
          .eq('requirement_id', requirementId);
    } catch (e) {
      print(e);
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _requirements = _requirements
          .where((item) => item['requirement_id'] != requirementId)
          .toList(growable: false);
    });
  }

  Future<void> _showRequirementDialog(
    BuildContext context,
    String userId,
    Map<String, dynamic> requirement,
  ) async {
    final parentContext = context;
    final requirementType =
        (requirement['requirement_type'] ?? 'file').toString().toLowerCase();
    final isTextRequirement = requirementType == 'text';
    final textController = TextEditingController();
    final requirementName =
        (requirement['requirement_name'] ?? 'Requirement').toString();
    PlatformFile? selectedFile;
    bool isSubmitting = false;
    String? errorMessage;
    bool didSubmit = false;
    bool hasAgreedToTerms = false;

    await showDialog<void>(
      context: parentContext,
      barrierDismissible: false,
      builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              Future<void> handleSubmit() async {
                final textValue = textController.text.trim();
                if (isTextRequirement && textValue.isEmpty) {
                  setDialogState(() {
                    errorMessage = 'Please enter the required details.';
                  });
                  return;
                }

                if (!isTextRequirement && selectedFile == null) {
                  setDialogState(() {
                    errorMessage = 'Please choose a file before submitting.';
                  });
                  return;
                }

                if (!hasAgreedToTerms) {
                  setDialogState(() {
                    errorMessage =
                        'Please agree to the terms and conditions to continue.';
                  });
                  return;
                }

                setDialogState(() {
                  isSubmitting = true;
                  errorMessage = null;
                });

                try {
                  await _submitRequirement(
                    userId: userId,
                    requirement: requirement,
                    file: selectedFile,
                    docValue: isTextRequirement ? textValue : null,
                  );

                  didSubmit = true;
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop();
                  }
                } catch (_) {
                  setDialogState(() {
                    isSubmitting = false;
                    errorMessage = 'Unable to submit right now. Please try again.';
                  });
                }
              }

              return AlertDialog(
                insetPadding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 24,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Align(
                        alignment: Alignment.topRight,
                        child: IconButton(
                          onPressed: isSubmitting
                              ? null
                              : () => _closeRequirementDialog(dialogContext),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: AppTheme.secondaryTextColor,
                            size: 30,
                          ),
                          iconSize: 30,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          tooltip: 'Close',
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        requirementName,
                        style: const TextStyle(
                          color: AppTheme.primaryTextColor,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        (requirement['requirement_desc'] ??
                                'Provide the requested details to continue.')
                            .toString(),
                        style: const TextStyle(
                          color: AppTheme.secondaryTextColor,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (isTextRequirement) ...[
                        TextField(
                          controller: textController,
                          maxLines: 4,
                          decoration: InputDecoration(
                            hintText: 'Enter details here',
                            filled: true,
                            fillColor: const Color(0xFFF4FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ] else ...[
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: isSubmitting
                                ? null
                                : () async {
                                    final file = await _pickFile(context);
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
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Text(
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
                          const Text(
                            'Selected file',
                            style: TextStyle(
                              color: AppTheme.secondaryTextColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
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
                              style: const TextStyle(
                                color: AppTheme.primaryTextColor,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                      const SizedBox(height: 18),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF6FBFD),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(0xFFDCEBF1),
                          ),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.lock_rounded,
                              color: AppTheme.seedColor,
                              size: 20,
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Documents are stored in Secure Vault.\nYou can delete them anytime.',
                                style: TextStyle(
                                  color: AppTheme.secondaryTextColor,
                                  fontSize: 13,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: isSubmitting
                            ? null
                            : () {
                                setDialogState(() {
                                  hasAgreedToTerms = !hasAgreedToTerms;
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
                                value: hasAgreedToTerms,
                                onChanged: isSubmitting
                                    ? null
                                    : (value) {
                                        setDialogState(() {
                                          hasAgreedToTerms = value ?? false;
                                        });
                                      },
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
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
                                    onTap: _openTermsUrl,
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
                      const SizedBox(height: 22),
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
              );
            },
          );
      },
    );

    if (didSubmit && parentContext.mounted) {
      ScaffoldMessenger.of(parentContext).showSnackBar(
        SnackBar(
          content: Text('$requirementName submitted successfully.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authViewModel = context.watch<AuthViewModel>();
    final homeViewModel = context.watch<HomeViewModel>();
    final userId = authViewModel.user?.id;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    if (userId == null || userId.isEmpty) {
      _requirements = const [];
      _lastUserId = null;
      _lastIndex = homeViewModel.currentIndex;
      _hasAutoLoaded = false;
      _isLoading = false;
      _error = null;
      return const InfoTab(
        title: 'Requests',
        subtitle: 'Sign in to view and upload pending requirements.',
        icon: Icons.assignment_late_rounded,
      );
    }

    if (_lastUserId != userId) {
      _requirements = const [];
      _error = null;
      _hasAutoLoaded = false;
      _lastUserId = userId;
    }

    final isSupportActive =
        homeViewModel.currentIndex == HomeViewModel.supportTabIndex;
    final shouldLoad =
        isSupportActive &&
        !_hasAutoLoaded &&
        _lastIndex != HomeViewModel.supportTabIndex;

    if (shouldLoad) {
      _hasAutoLoaded = true;
      _scheduleLoad(userId);
    }
    _lastIndex = homeViewModel.currentIndex;

    return SafeArea(
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Requests',
                      style: TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _isLoading ? null : () => _loadRequirements(userId),
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: AppTheme.seedColor,
                    ),
                    tooltip: 'Refresh requests',
                  ),
                ],
              ),
            ),
            Expanded(
              child: _requirements.isEmpty
                  ? _SupportStateView(
                      isLoading: _isLoading,
                      hasError: _error != null,
                    )
                  : ListView.builder(
                      padding: EdgeInsets.zero,
                      itemCount: _requirements.length,
                      itemBuilder: (context, index) {
                        final requirement = _requirements[index];
                        return _RequirementTile(
                          requirement: requirement,
                          onAction: () => _showRequirementDialog(
                            context,
                            userId,
                            requirement,
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SupportStateView extends StatelessWidget {
  const _SupportStateView({
    required this.isLoading,
    required this.hasError,
  });

  final bool isLoading;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (hasError) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Unable to load requirements right now.',
            style: TextStyle(
              color: AppTheme.secondaryTextColor,
              fontSize: 15,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'No pending requirements at the moment.',
          style: TextStyle(
            color: AppTheme.secondaryTextColor,
            fontSize: 15,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _RequirementTile extends StatelessWidget {
  const _RequirementTile({
    required this.requirement,
    required this.onAction,
  });

  final Map<String, dynamic> requirement;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final order = requirement['orders'] as Map<String, dynamic>?;
    final requirementName =
        (requirement['requirement_name'] ?? 'Requirement').toString();
    final productName =
        (order?['product_name'] ?? 'Unknown Product').toString();
    final applicantName =
        (order?['applicant_name'] ?? 'Unknown Applicant').toString();
    final requirementDesc =
        (requirement['requirement_desc'] ?? 'No description available.')
            .toString();
    final requirementType =
        (requirement['requirement_type'] ?? 'file').toString().toLowerCase();
    final actionLabel = requirementType == 'text' ? 'Add' : 'Upload';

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  requirementName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.primaryTextColor,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                height: 40,
                child: ElevatedButton(
                  onPressed: onAction,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.seedColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    minimumSize: const Size(92, 40),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    actionLabel,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            productName,
            style: const TextStyle(
              color: AppTheme.primaryTextColor,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            applicantName,
            style: const TextStyle(
              color: AppTheme.secondaryTextColor,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            requirementDesc,
            style: const TextStyle(
              color: AppTheme.secondaryTextColor,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class ChatTab extends StatefulWidget {
  const ChatTab({super.key});

  @override
  State<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<ChatTab> {
  static const int _pageSize = 10;

  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<Map<String, dynamic>> _messages = [];
  String? _lastUserId;
  int? _lastIndex;
  bool _hasLoadedInSession = false;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _isSending = false;
  bool _hasMoreMessages = true;
  Object? _error;

  Future<List<Map<String, dynamic>>> _fetchMessages(
    String userId, {
    required int from,
    required int to,
  }) async {
    try {
      final response = await Supabase.instance.client
          .from('chats')
          .select('message_id, message, sender_id, receiver_id, created_at')
          .or('sender_id.eq.$userId,receiver_id.eq.$userId')
          .order('created_at', ascending: false)
          .range(from, to);

      return List<Map<String, dynamic>>.from(response).reversed.toList();
    } catch (error) {
      print(error);
      rethrow;
    }
  }

  Future<void> _loadMessages(String userId, {bool reset = false}) async {
    if ((_isLoading || _isLoadingMore) && !reset) {
      return;
    }

    if (reset) {
      setState(() {
        _isLoading = true;
        _isLoadingMore = false;
        _error = null;
        _hasMoreMessages = true;
        _messages.clear();
      });
    } else {
      if (!_hasMoreMessages) {
        return;
      }
      setState(() {
        _isLoadingMore = true;
        _error = null;
      });
    }

    try {
      final from = _messages.length;
      final to = from + _pageSize - 1;
      final items = await _fetchMessages(
        userId,
        from: from,
        to: to,
      );
      if (!mounted) {
        return;
      }

      setState(() {
        if (reset) {
          _messages
            ..clear()
            ..addAll(items);
        } else {
          _messages.insertAll(0, items);
        }
        _hasMoreMessages = items.length == _pageSize;
      });
    } catch (error) {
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
          _isLoadingMore = false;
        });
      }
    }
  }

  void _scheduleLoad(String userId) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _loadMessages(userId, reset: true);
      _scrollToBottom();
    });
  }

  Future<void> _sendMessage(String userId) async {
    final message = _messageController.text.trim();
    if (message.isEmpty || _isSending) {
      return;
    }

    setState(() {
      _isSending = true;
    });

    try {
      await Supabase.instance.client.from('chats').insert({
        'sender_id': userId,
        'message': message,
      });

      if (!mounted) {
        return;
      }

      _messageController.clear();
      setState(() {
        _messages.add({
          'message_id': 'local_${DateTime.now().millisecondsSinceEpoch}',
          'message': message,
          'sender_id': userId,
          'receiver_id': null,
          'created_at': DateTime.now().toIso8601String(),
        });
      });
      _scrollToBottom();
    } catch (error) {
      print(error);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to send message'),
          duration: Duration(seconds: 1),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final authViewModel = context.watch<AuthViewModel>();
    final homeViewModel = context.watch<HomeViewModel>();
    final userId = authViewModel.user?.id;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    if (userId == null || userId.isEmpty) {
      _messages.clear();
      _lastUserId = null;
      _lastIndex = homeViewModel.currentIndex;
      _hasLoadedInSession = false;
      _isLoading = false;
      _isLoadingMore = false;
      _isSending = false;
      _hasMoreMessages = true;
      _error = null;
      return const InfoTab(
        title: 'Chat',
        subtitle: 'Sign in to view and send messages.',
        icon: Icons.chat_bubble_rounded,
      );
    }

    if (_lastUserId != userId) {
      _messages.clear();
      _error = null;
      _hasLoadedInSession = false;
      _hasMoreMessages = true;
      _lastUserId = userId;
    }

    final isChatActive =
        homeViewModel.currentIndex == HomeViewModel.chatTabIndex;
    final shouldLoad =
        isChatActive &&
        !_hasLoadedInSession &&
        _lastIndex != HomeViewModel.chatTabIndex;

    if (shouldLoad) {
      _hasLoadedInSession = true;
      _scheduleLoad(userId);
    }
    if (isChatActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom();
      });
    }
    _lastIndex = homeViewModel.currentIndex;

    return SafeArea(
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Chat',
                      style: TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _isLoading ? null : () => _loadMessages(userId, reset: true),
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: AppTheme.seedColor,
                    ),
                    tooltip: 'Refresh chat',
                  ),
                ],
              ),
            ),
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.zero,
                boxShadow: const [
                  BoxShadow(
                    color: AppTheme.cardShadowColor,
                    blurRadius: 16,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [AppTheme.seedColor, Color(0xFF63A8DA)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: const Icon(
                      Icons.support_agent_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Text(
                      'Cybercafe Specialist',
                      style: TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _messages.isEmpty
                  ? _ChatStateView(
                      isLoading: _isLoading,
                      hasError: _error != null,
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.only(top: 4, bottom: 12),
                      itemCount: _messages.length + (_hasMoreMessages ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (_hasMoreMessages && index == 0) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Center(
                              child: TextButton(
                                onPressed: _isLoadingMore
                                    ? null
                                    : () => _loadMessages(userId),
                                child: _isLoadingMore
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Text(
                                        'Load more',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                            ),
                          );
                        }

                        final messageIndex =
                            _hasMoreMessages ? index - 1 : index;
                        final message = _messages[messageIndex];
                        final isReceived =
                            (message['receiver_id'] ?? '').toString() == userId;
                        return _ChatBubble(
                          message: (message['message'] ?? '').toString(),
                          isReceived: isReceived,
                        );
                      },
                    ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [
                  BoxShadow(
                    color: AppTheme.cardShadowColor,
                    blurRadius: 16,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: 'Type a message',
                        border: InputBorder.none,
                        isCollapsed: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 42,
                    child: ElevatedButton(
                      onPressed: _isSending ? null : () => _sendMessage(userId),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.seedColor,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _isSending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Send',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatStateView extends StatelessWidget {
  const _ChatStateView({
    required this.isLoading,
    required this.hasError,
  });

  final bool isLoading;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (hasError) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Unable to load chat right now.',
            style: TextStyle(
              color: AppTheme.secondaryTextColor,
              fontSize: 15,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'No messages yet.',
          style: TextStyle(
            color: AppTheme.secondaryTextColor,
            fontSize: 15,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.message,
    required this.isReceived,
  });

  final String message;
  final bool isReceived;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isReceived ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        constraints: const BoxConstraints(maxWidth: 280),
        decoration: BoxDecoration(
          color: isReceived ? const Color(0xFFEAF4F8) : AppTheme.seedColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isReceived ? 4 : 18),
            bottomRight: Radius.circular(isReceived ? 18 : 4),
          ),
        ),
        child: Text(
          message,
          style: TextStyle(
            color: isReceived ? AppTheme.primaryTextColor : Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            height: 1.4,
          ),
        ),
      ),
    );
  }
}

class OrdersTab extends StatefulWidget {
  const OrdersTab({super.key});

  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  static const int _pageSize = 5;

  final List<Map<String, dynamic>> _orders = [];
  String? _lastUserId;
  int? _lastIndex;
  bool _isInitialLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  Object? _error;

  Future<List<Map<String, dynamic>>> _fetchOrdersPage(
    String userId, {
    required int from,
    required int to,
  }) async {
    final response = await Supabase.instance.client
        .from('orders')
        .select(
          'order_id, product_name, applicant_name, status, created_at, message',
        )
        .eq('user_id', userId)
        .range(from, to)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> _loadOrders(
    String userId, {
    bool reset = false,
  }) async {
    if ((_isInitialLoading || _isLoadingMore) && !reset) {
      return;
    }

    if (reset) {
      setState(() {
        _isInitialLoading = true;
        _isLoadingMore = false;
        _error = null;
        _hasMore = true;
        _orders.clear();
      });
    } else {
      if (!_hasMore) {
        return;
      }
      setState(() {
        _isLoadingMore = true;
        _error = null;
      });
    }

    try {
      final from = _orders.length;
      final to = from + _pageSize - 1;
      final items = await _fetchOrdersPage(
        userId,
        from: from,
        to: to,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        if (reset) {
          _orders
            ..clear()
            ..addAll(items);
        } else {
          _orders.addAll(items);
        }
        _hasMore = items.length == _pageSize;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isInitialLoading = false;
          _isLoadingMore = false;
        });
      }
    }
  }

  void _scheduleRefresh(String userId) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _loadOrders(userId, reset: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final authViewModel = context.watch<AuthViewModel>();
    final homeViewModel = context.watch<HomeViewModel>();
    final userId = authViewModel.user?.id;

    homeViewModel.registerOrdersRefreshAction(() async {
      final currentUserId = authViewModel.user?.id;
      if (currentUserId == null || currentUserId.isEmpty || !mounted) {
        return;
      }
      await _loadOrders(currentUserId, reset: true);
    });

    if (userId == null || userId.isEmpty) {
      _orders.clear();
      _lastUserId = null;
      _lastIndex = homeViewModel.currentIndex;
      _hasMore = true;
      _isInitialLoading = false;
      _isLoadingMore = false;
      _error = null;
      homeViewModel.clearOrdersRefreshAction();
      return const InfoTab(
        title: 'Orders',
        subtitle: 'Sign in to view your applications and service orders.',
        icon: Icons.assignment_rounded,
      );
    }

    final isOrdersActive =
        homeViewModel.currentIndex == HomeViewModel.ordersTabIndex;
    final shouldRefresh =
        _lastUserId != userId ||
        (_orders.isEmpty &&
            isOrdersActive &&
            _lastIndex != HomeViewModel.ordersTabIndex);

    if (shouldRefresh) {
      _lastUserId = userId;
      _scheduleRefresh(userId);
    }
    _lastIndex = homeViewModel.currentIndex;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Orders',
                      style: TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _isInitialLoading || _isLoadingMore
                        ? null
                        : () => _loadOrders(userId, reset: true),
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: AppTheme.seedColor,
                    ),
                    tooltip: 'Refresh orders',
                  ),
                ],
              ),
            ),
            Expanded(
              child: Builder(
                builder: (context) {
                  if (_isInitialLoading && _orders.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (_error != null && _orders.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Unable to load orders right now.',
                          style: TextStyle(
                            color: AppTheme.secondaryTextColor,
                            fontSize: 15,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  if (_orders.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No orders yet. Your applications will appear here once created.',
                          style: TextStyle(
                            color: AppTheme.secondaryTextColor,
                            fontSize: 15,
                            height: 1.5,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: EdgeInsets.zero,
                    itemCount: _orders.length + 1,
                    itemBuilder: (context, index) {
                      if (index < _orders.length) {
                        return _OrderTile(order: _orders[index]);
                      }

                      if (_isLoadingMore) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }

                      if (_hasMore) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: OutlinedButton(
                              onPressed: () => _loadOrders(userId),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.seedColor,
                                side: const BorderSide(color: AppTheme.seedColor),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: const Text(
                                'Load more',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        );
                      }

                      return const SizedBox(height: 8);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    context.read<HomeViewModel>().clearOrdersRefreshAction();
    super.dispose();
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});

  final Map<String, dynamic> order;

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return const Color(0xFF239D55);
      case 'rejected':
        return const Color(0xFFD24B4B);
      case 'refunded':
        return const Color(0xFF9C6ADE);
      case 'in progress':
      case 'in_progress':
        return const Color(0xFFE39A22);
      case 'applied':
      default:
        return AppTheme.seedColor;
    }
  }

  String _formatDate(dynamic value) {
    if (value is! String || value.isEmpty) {
      return '--';
    }

    final dateTime = DateTime.tryParse(value);
    if (dateTime == null) {
      return value;
    }

    final local = dateTime.toLocal();
    final month = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ][local.month - 1];
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '${local.day} $month ${local.year}, $hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final productName = (order['product_name'] ?? 'Unknown Product').toString();
    final orderId = (order['order_id'] ?? '').toString();
    final applicantName =
        (order['applicant_name'] ?? 'Unknown Applicant').toString();
    final status = (order['status'] ?? 'Applied').toString();
    final createdAt = _formatDate(order['created_at']);
    final message = (order['message'] ?? 'No message available').toString();
    final statusColor = _statusColor(status);
    final hasErrorMessage = message.contains('!');
    final openDetails = orderId.isEmpty
        ? null
        : () => Navigator.pushNamed(
              context,
              AppRoutes.orderDetails,
              arguments: orderId,
            );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: openDetails,
        child: Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: hasErrorMessage
                ? Border.all(
                    color: const Color(0xFFD24B4B),
                    width: 1.4,
                  )
                : null,
            boxShadow: const [
              BoxShadow(
                color: AppTheme.cardShadowColor,
                blurRadius: 18,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      productName,
                      style: const TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      status,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _OrderDetailRow(label: 'Applicant', value: applicantName),
              const SizedBox(height: 8),
              _OrderDetailRow(label: 'Created At', value: createdAt),
              const SizedBox(height: 8),
              _OrderDetailRow(
                label: 'Message',
                value: message,
                highlight: hasErrorMessage,
              ),
              const SizedBox(height: 12),
              Center(
                child: TextButton(
                  onPressed: openDetails,
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.seedColor,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  child: const Text(
                    'View Details',
                    style: TextStyle(fontWeight: FontWeight.w700),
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

class _OrderDetailRow extends StatelessWidget {
  const _OrderDetailRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 104,
          child: Text(
            label,
            style: const TextStyle(
              color: AppTheme.secondaryTextColor,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              color: highlight
                  ? const Color(0xFFD24B4B)
                  : AppTheme.primaryTextColor,
              fontSize: 14,
              fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
