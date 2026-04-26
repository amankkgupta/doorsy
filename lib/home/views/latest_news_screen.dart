import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:doorsy/app_theme.dart';
import 'package:doorsy/home/models/news_item.dart';
import 'package:doorsy/shared/refresh_debounce_mixin.dart';

class LatestNewsScreen extends StatefulWidget {
  const LatestNewsScreen({super.key, this.isTab = false});

  final bool isTab;

  @override
  State<LatestNewsScreen> createState() => _LatestNewsScreenState();
}

class _LatestNewsScreenState extends State<LatestNewsScreen>
    with RefreshDebounceMixin<LatestNewsScreen> {
  static const int _pageSize = 10;

  final List<NewsItem> _items = [];
  bool _isInitialLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _loadNews(reset: true);
  }

  Future<List<NewsItem>> _fetchNewsPage({
    required int from,
    required int to,
  }) async {
    final response = await Supabase.instance.client
        .from('updates')
        .select('title, created_at, launch_url, image_url')
        .order('created_at', ascending: false)
        .range(from, to);

    return List<Map<String, dynamic>>.from(
      response,
    ).map((item) => NewsItem.fromMap(item)).toList(growable: false);
  }

  Future<void> _loadNews({bool reset = false}) async {
    if ((_isInitialLoading || _isLoadingMore) && !reset) {
      return;
    }

    if (reset) {
      setState(() {
        _isInitialLoading = true;
        _isLoadingMore = false;
        _hasMore = true;
        _error = null;
        _items.clear();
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
      final from = _items.length;
      final to = from + _pageSize - 1;
      final items = await _fetchNewsPage(from: from, to: to);

      if (!mounted) {
        return;
      }

      setState(() {
        _items.addAll(items);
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

  Future<void> _openNews(NewsItem item) async {
    if (item.launchUrl.isEmpty) {
      return;
    }

    final uri = Uri.tryParse(item.launchUrl);
    if (uri == null) {
      return;
    }

    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final content = SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                children: [
                  if (!widget.isTab) ...[
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: AppTheme.primaryTextColor,
                      ),
                      tooltip: 'Back',
                    ),
                    const SizedBox(width: 4),
                  ],
                  const Expanded(
                    child: Text(
                      'Latest News',
                      style: TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed:
                        _isInitialLoading ||
                            _isLoadingMore ||
                            isRefreshDebouncing
                        ? null
                        : () =>
                              runDebouncedRefresh(() => _loadNews(reset: true)),
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: AppTheme.seedColor,
                    ),
                    tooltip: 'Refresh news',
                  ),
                ],
              ),
            ),
            Expanded(
              child: Builder(
                builder: (context) {
                  if (_isInitialLoading && _items.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (_error != null && _items.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Unable to load latest news right now.',
                          style: TextStyle(
                            color: AppTheme.secondaryTextColor,
                            fontSize: 15,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  if (_items.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No news available right now.',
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
                    padding: EdgeInsets.zero,
                    itemCount: _items.length + 1,
                    itemBuilder: (context, index) {
                      if (index == _items.length) {
                        if (_isLoadingMore) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }

                        if (_hasMore) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: OutlinedButton(
                                onPressed: _loadNews,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppTheme.seedColor,
                                  side: const BorderSide(
                                    color: AppTheme.seedColor,
                                  ),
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
                      }

                      return _NewsTile(
                        item: _items[index],
                        onTap: () => _openNews(_items[index]),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );

    if (widget.isTab) {
      return content;
    }

    return Scaffold(backgroundColor: const Color(0xFFF3FAFD), body: content);
  }
}

class _NewsTile extends StatelessWidget {
  const _NewsTile({required this.item, required this.onTap});

  final NewsItem item;
  final VoidCallback onTap;

  String _formatDate(String value) {
    if (value.trim().isEmpty) {
      return '';
    }

    final dateTime = DateTime.tryParse(value);
    if (dateTime == null) {
      return value;
    }

    final local = dateTime.toLocal();
    const months = [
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
    ];

    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final formattedDate = _formatDate(item.createdAt);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: AppTheme.cardShadowColor,
                blurRadius: 12,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: _NewsImage(imageUrl: item.imageUrl),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.primaryTextColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                      if (formattedDate.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          formattedDate,
                          style: const TextStyle(
                            color: AppTheme.secondaryTextColor,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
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

class _NewsImage extends StatelessWidget {
  const _NewsImage({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) {
      return const SizedBox(
        width: 42,
        height: 42,
        child: Icon(
          Icons.campaign_rounded,
          color: AppTheme.seedColor,
          size: 36,
        ),
      );
    }

    return Image.network(
      imageUrl,
      width: 88,
      height: 88,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return const SizedBox(
          width: 42,
          height: 42,
          child: Icon(
            Icons.campaign_rounded,
            color: AppTheme.seedColor,
            size: 36,
          ),
        );
      },
    );
  }
}
