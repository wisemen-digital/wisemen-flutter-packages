import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shimmer/shimmer.dart';

import '../../wisewidgetslibrary.dart';
import '../pagination/pagination.dart';

/// [BiDirectionalPagedList] that displays items growing both backward and
/// forward from an anchor point, each direction driven by its own
/// [InfiniteScrollController].
///
/// Useful for lists that open on a starting point and can page further in
/// either direction, e.g. a calendar list that opens on today and lets the
/// user scroll up into the past or down into the future.
///
/// The forward items start at scroll offset 0, so
/// `scrollController.jumpTo(0)` brings the anchor back to the position set by
/// [anchor]. The backward items live at negative scroll offsets.
class BiDirectionalPagedList<T> extends StatefulWidget {
  /// [BiDirectionalPagedList] constructor
  const BiDirectionalPagedList({
    required this.backwardItems,
    required this.forwardItems,
    required this.itemBuilder,
    required this.backwardController,
    required this.forwardController,
    required this.errorBuilder,
    this.emptyState,
    this.forwardEmptyState,
    this.backwardEmptyState,
    super.key,
    this.separatorBuilder,
    this.physics,
    this.padding = EdgeInsets.zero,
    this.shimmerItem,
    this.pageSize = 25,
    this.animationInterval = 200,
    this.shimmerColor,
    this.shimmerHighlightColor,
    this.invisibleItemsThreshold = 5,
    this.scrollDirection = Axis.vertical,
    this.scrollController,
    this.loadingIndicatorColor,
    this.firstPageErrorBuilder,
    this.anchor = 0.0,
    this.scrollCacheExtent,
  });

  /// Items before the anchor, ordered nearest-to-anchor first
  /// (e.g. yesterday, the day before, ...)
  final List<T> backwardItems;

  /// Items from the anchor onward, ordered nearest-to-anchor first
  /// (e.g. today, tomorrow, ...)
  final List<T> forwardItems;

  /// A builder function that builds an item widget at the given index.
  ///
  /// The index is relative to the direction the item belongs to: index 0 is
  /// the item nearest to the anchor in both [backwardItems] and
  /// [forwardItems].
  final Widget Function(BuildContext context, T item, int index) itemBuilder;

  /// A builder function that builds a separator widget between items
  final Widget Function(BuildContext, int)? separatorBuilder;

  /// [InfiniteScrollController] that manages pagination and loading state
  /// for the backward (before the anchor) direction
  final InfiniteScrollController<dynamic> backwardController;

  /// [InfiniteScrollController] that manages pagination and loading state
  /// for the forward (from the anchor onward) direction
  final InfiniteScrollController<dynamic> forwardController;

  /// Empty state widget to display when a direction has no items.
  /// Reused for both the backward and forward direction.
  final Widget? emptyState;

  /// Empty state widget to display when there are no forward items.
  /// This overrides [emptyState] for the forward direction.
  final Widget? forwardEmptyState;

  /// Empty state widget to display when there are no backward items.
  /// This overrides [emptyState] for the backward direction.
  final Widget? backwardEmptyState;

  /// Scroll physics for the list
  final ScrollPhysics? physics;

  /// Padding applied around the whole list.
  ///
  /// The padding on the side of the anchor is only applied once: the
  /// backward direction leaves out its padding at the seam with the forward
  /// direction.
  final EdgeInsetsGeometry padding;

  /// Error builder function to display when loading a page fails.
  /// Reused for both the backward and forward direction, and for both the
  /// first page and the next pages unless [firstPageErrorBuilder] is set.
  final Widget Function(BuildContext context, void Function() onRetry)
  errorBuilder;

  /// Optional error builder for when the first page of a direction fails.
  /// Defaults to [errorBuilder].
  final Widget Function(BuildContext context, void Function() onRetry)?
  firstPageErrorBuilder;

  /// Optional shimmer item to display while loading
  final T? shimmerItem;

  /// Number of items to display in the shimmer loading indicator
  /// Defaults to 25, can be changed to match the expected page size
  final int pageSize;

  /// Animation interval for shimmer items
  /// Defaults to 200 milliseconds, can be adjusted for faster APIs
  final int animationInterval;

  /// Optional shimmer colors for the loading indicator
  final Color? shimmerColor;

  /// Optional shimmer highlight color for the loading indicator
  final Color? shimmerHighlightColor;

  /// The threshold for the number of invisible items to trigger fetching more data.
  final int invisibleItemsThreshold;

  /// The [Axis] along which the scroll view's offset increases.
  /// Defaults to [Axis.vertical].
  final Axis scrollDirection;

  /// Optional [ScrollController] for the underlying [CustomScrollView]
  final ScrollController? scrollController;

  /// Optional color for the loading indicator.
  final Color? loadingIndicatorColor;

  /// The relative position of the anchor (the seam between the backward and
  /// forward items) in the viewport, see [CustomScrollView.anchor].
  /// 0.0 places the first forward item at the leading edge.
  final double anchor;

  /// How far outside the viewport items are built, see
  /// [ScrollView.scrollCacheExtent].
  final ScrollCacheExtent? scrollCacheExtent;

  @override
  State<BiDirectionalPagedList<T>> createState() =>
      _BiDirectionalPagedListState<T>();
}

class _BiDirectionalPagedListState<T> extends State<BiDirectionalPagedList<T>> {
  // The anchor sliver key must stay stable across rebuilds, since
  // CustomScrollView.center identifies the anchor sliver by key identity.
  final Key _centerKey = UniqueKey();

  @override
  Widget build(BuildContext context) {
    final padding = widget.padding.resolve(Directionality.maybeOf(context));
    final axisDirection = getAxisDirectionFromAxisReverseAndDirectionality(
      context,
      widget.scrollDirection,
      false,
    );

    return CustomScrollView(
      center: _centerKey,
      anchor: widget.anchor,
      scrollCacheExtent: widget.scrollCacheExtent,
      controller: widget.scrollController,
      scrollDirection: widget.scrollDirection,
      physics: widget.physics,
      slivers: [
        SliverPadding(
          padding: _withoutSeamPadding(
            padding,
            flipAxisDirection(axisDirection),
          ),
          sliver: _buildSliver(
            items: widget.backwardItems,
            controller: widget.backwardController,
            isBackward: true,
            emptyState: widget.backwardEmptyState ?? widget.emptyState,
          ),
        ),
        SliverPadding(
          key: _centerKey,
          padding: padding,
          sliver: _buildSliver(
            items: widget.forwardItems,
            controller: widget.forwardController,
            isBackward: false,
            emptyState: widget.forwardEmptyState ?? widget.emptyState,
          ),
        ),
      ],
    );
  }

  /// Removes the padding on the leading edge of a sliver that grows in
  /// [growthAxisDirection], which for the backward sliver is the seam with
  /// the forward sliver.
  EdgeInsets _withoutSeamPadding(
    EdgeInsets padding,
    AxisDirection growthAxisDirection,
  ) {
    return switch (growthAxisDirection) {
      AxisDirection.up => padding.copyWith(bottom: 0),
      AxisDirection.down => padding.copyWith(top: 0),
      AxisDirection.left => padding.copyWith(right: 0),
      AxisDirection.right => padding.copyWith(left: 0),
    };
  }

  Widget _buildSliver({
    required List<T> items,
    required InfiniteScrollController<dynamic> controller,
    required bool isBackward,
    required Widget? emptyState,
  }) {
    // Only this direction rebuilds when its controller changes.
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller,
        controller.isLoading,
        controller.error,
        controller.hasCompletedFirstFetch,
      ]),
      builder: (context, _) {
        final isLoading = controller.isLoading.value;
        final hasError = controller.error.value != null;
        // Show the first page loading state instead of flashing the empty
        // state before the first fetch has started or finished.
        final isAwaitingFirstFetch =
            items.isEmpty &&
            !hasError &&
            !controller.hasCompletedFirstFetch.value;

        return SliverInfiniteListView.separated(
          enableShrinkWrapForFirstPageIndicators: true,
          separatorBuilder:
              widget.separatorBuilder ?? (_, __) => const SizedBox.shrink(),
          delegate: PaginationDelegate(
            isLoading: isLoading || isAwaitingFirstFetch,
            itemCount: items.length,
            hasError: hasError,
            hasReachedMax: controller.value.isLastPage,
            itemBuilder: (context, index) =>
                widget.itemBuilder(context, items[index], index),
            onFetchData: controller.onFetchData,
            firstPageErrorBuilder: (context, onRetry) => Center(
              child: (widget.firstPageErrorBuilder ?? widget.errorBuilder)(
                context,
                onRetry,
              ),
            ),
            firstPageLoadingBuilder: (context) =>
                _loadingIndicator(context, isBackward: isBackward),
            loadMoreLoadingBuilder: (context) => isLoading
                ? _loadingIndicator(context, isBackward: isBackward)
                : const SizedBox.shrink(),
            firstPageNoItemsBuilder: (context) =>
                Center(child: emptyState ?? const SizedBox.shrink()),
            loadMoreErrorBuilder: (context, onRetry) =>
                Center(child: widget.errorBuilder(context, onRetry)),
            loadMoreNoMoreItemsBuilder: (context) => const SizedBox.shrink(),
            invisibleItemsThreshold: widget.invisibleItemsThreshold,
          ),
        );
      },
    );
  }

  Widget _loadingIndicator(BuildContext context, {required bool isBackward}) {
    return widget.shimmerItem == null
        ? _circularLoadingIndicator(context)
        : _shimmerLoadingIndicator(context, isBackward: isBackward);
  }

  Widget _circularLoadingIndicator(BuildContext context) {
    return Center(
      child: PlatformLoadingIndicator(
        color: widget.loadingIndicatorColor,
      ),
    );
  }

  /// Builds [BiDirectionalPagedList.pageSize] shimmer placeholders.
  ///
  /// Placeholder 0 is the one nearest to the loaded items, so it fades in
  /// first. In the backward direction that is the bottom one, since the
  /// loader sits above the backward items.
  Widget _shimmerLoadingIndicator(
    BuildContext context, {
    required bool isBackward,
  }) {
    final count = widget.pageSize;
    final separatorBuilder = widget.separatorBuilder;

    Widget placeholder(int index) =>
        Shimmer.fromColors(
          baseColor: widget.shimmerColor ?? Colors.grey.shade300,
          highlightColor: widget.shimmerHighlightColor ?? Colors.grey.shade100,
          child: widget.itemBuilder(context, widget.shimmerItem as T, index),
        ).animate().fadeIn(
          duration: Duration(milliseconds: index * widget.animationInterval),
          curve: Curves.easeIn,
        );

    final children = <Widget>[];
    for (var position = 0; position < count; position++) {
      final index = isBackward ? count - 1 - position : position;
      if (position > 0 && separatorBuilder != null) {
        children.add(separatorBuilder(context, index));
      }
      children.add(placeholder(index));
    }

    return IgnorePointer(
      child: Flex(
        direction: widget.scrollDirection,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }
}
