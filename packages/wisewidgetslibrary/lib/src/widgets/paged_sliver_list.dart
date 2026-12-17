import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Builds a widget with a callback that retries the failed fetch.
typedef RetryWidgetBuilder =
    Widget Function(BuildContext context, VoidCallback onRetry);

/// The sliver behind `PagedList`, `SliverPagedList` and
/// `BiDirectionalPagedList`: shows the items with a loading or error footer,
/// or a first page state when there are no items, and asks for the next page
/// when the list nears its end.
///
/// Fetches go through [onFetchData] without debouncing:
/// `InfiniteScrollController.onFetchData` shares a fetch that is in flight
/// and does nothing on the last page. When a fetch finishes, the list checks
/// the threshold again, so a list that is still too short keeps fetching.
class PagedSliverList extends StatefulWidget {
  /// [PagedSliverList] constructor
  const PagedSliverList({
    required this.itemCount,
    required this.itemBuilder,
    required this.isLoading,
    required this.hasError,
    required this.hasReachedMax,
    required this.onFetchData,
    required this.firstPageLoadingBuilder,
    required this.firstPageErrorBuilder,
    required this.firstPageNoItemsBuilder,
    required this.loadMoreLoadingBuilder,
    required this.loadMoreErrorBuilder,
    this.loadMoreIdleBuilder,
    this.loadMoreNoMoreItemsBuilder,
    this.separatorBuilder,
    this.invisibleItemsThreshold = 5,
    this.fillRemainingForFirstPage = false,
    super.key,
  });

  /// Number of items.
  final int itemCount;

  /// Builds the item at the given index.
  final IndexedWidgetBuilder itemBuilder;

  /// Builds the separator between the item at the given index and the next
  /// one. There is no separator before the footer.
  final IndexedWidgetBuilder? separatorBuilder;

  /// Whether a page is being fetched.
  final bool isLoading;

  /// Whether the last fetch failed.
  final bool hasError;

  /// Whether the last page has been fetched.
  final bool hasReachedMax;

  /// Fetches the next page. Also used to retry a failed fetch.
  final Future<void> Function() onFetchData;

  /// Shown instead of the items while the first page loads.
  final WidgetBuilder firstPageLoadingBuilder;

  /// Shown instead of the items when the first page failed.
  final RetryWidgetBuilder firstPageErrorBuilder;

  /// Shown instead of the items when there are none.
  final WidgetBuilder firstPageNoItemsBuilder;

  /// Shown after the items while the next page loads.
  final WidgetBuilder loadMoreLoadingBuilder;

  /// Shown after the items when the next page failed.
  final RetryWidgetBuilder loadMoreErrorBuilder;

  /// Shown after the items when there are more pages, but none is loading.
  final WidgetBuilder? loadMoreIdleBuilder;

  /// Shown after the items once the last page has been fetched.
  final WidgetBuilder? loadMoreNoMoreItemsBuilder;

  /// The next page is fetched once the item this many items before the end
  /// is built.
  final int invisibleItemsThreshold;

  /// Whether the first page states fill the remaining space of the viewport.
  /// When false they take the size of their content.
  final bool fillRemainingForFirstPage;

  @override
  State<PagedSliverList> createState() => _PagedSliverListState();
}

class _PagedSliverListState extends State<PagedSliverList> {
  /// The fetch index that last triggered a fetch, so building the same item
  /// again does not fetch again. Kept unclamped: a short list that grows
  /// gets a new value, and fetches again.
  int? _lastFetchIndex;

  bool get _canFetch =>
      !widget.hasReachedMax && !widget.isLoading && !widget.hasError;

  bool get _hasFooter => widget.isLoading || widget.hasError;

  /// The index of the item that triggers the next fetch: the last child
  /// (counting the footer) minus [PagedSliverList.invisibleItemsThreshold].
  int get _fetchIndex =>
      widget.itemCount +
      (_hasFooter ? 1 : 0) -
      1 -
      widget.invisibleItemsThreshold;

  @override
  void initState() {
    super.initState();
    // Fetch the first page once the list is laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fetch();
    });
  }

  @override
  void didUpdateWidget(covariant PagedSliverList oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The controller went back to an earlier page, e.g. after a refresh.
    if (oldWidget.hasReachedMax && !widget.hasReachedMax) _scheduleFetch();
  }

  /// Fetches after the current frame, since fetching changes the state the
  /// list is being built from.
  void _scheduleFetch() {
    if (!_canFetch) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _canFetch) _fetch();
    });
  }

  /// Fetches, then rebuilds with the threshold check reset: if the item that
  /// triggers the next fetch is still built, it fetches again.
  void _fetch() {
    widget.onFetchData().whenComplete(() {
      if (mounted) setState(() => _lastFetchIndex = null);
    });
  }

  Widget _buildItem(BuildContext context, int index) {
    final fetchIndex = _fetchIndex;
    if (index == math.max(fetchIndex, 0) && _lastFetchIndex != fetchIndex) {
      _lastFetchIndex = fetchIndex;
      _scheduleFetch();
    }
    return widget.itemBuilder(context, index);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.itemCount == 0) {
      final child = widget.isLoading
          ? widget.firstPageLoadingBuilder(context)
          : widget.hasError
          ? widget.firstPageErrorBuilder(context, _fetch)
          : widget.firstPageNoItemsBuilder(context);
      return widget.fillRemainingForFirstPage
          ? SliverFillRemaining(hasScrollBody: false, child: child)
          : SliverToBoxAdapter(child: child);
    }

    final itemCount = widget.itemCount;
    final separatorBuilder = widget.separatorBuilder;
    // Items and separators alternate, with no separator before the footer.
    final itemChildCount = separatorBuilder == null
        ? itemCount
        : itemCount * 2 - 1;
    final footer = _buildFooter(context);

    // The footer is the last child of the same list, not a sliver of its own,
    // so it stays at the far end when the list grows in reverse (before the
    // center sliver of a CustomScrollView).
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          if (index == itemChildCount) return footer;
          if (separatorBuilder == null) return _buildItem(context, index);
          return index.isEven
              ? _buildItem(context, index ~/ 2)
              : separatorBuilder(context, index ~/ 2);
        },
        childCount: itemChildCount + (footer == null ? 0 : 1),
        semanticIndexCallback: (_, index) {
          if (index >= itemChildCount) return null;
          if (separatorBuilder == null) return index;
          return index.isEven ? index ~/ 2 : null;
        },
      ),
    );
  }

  Widget? _buildFooter(BuildContext context) {
    if (widget.isLoading) return widget.loadMoreLoadingBuilder(context);
    if (widget.hasError) return widget.loadMoreErrorBuilder(context, _fetch);
    if (widget.hasReachedMax) {
      return widget.loadMoreNoMoreItemsBuilder?.call(context);
    }
    return widget.loadMoreIdleBuilder?.call(context);
  }
}
