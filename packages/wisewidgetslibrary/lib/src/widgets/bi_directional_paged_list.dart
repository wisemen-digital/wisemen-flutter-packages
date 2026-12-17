import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shimmer/shimmer.dart';

import '../../wisewidgetslibrary.dart';
import 'paged_sliver_list.dart';

/// [BiDirectionalPagedList] that displays items growing both backward and
/// forward from an anchor item, paged by a [BiDirectionalScrollController].
///
/// Useful for lists that open on a starting point and can page further in
/// either direction, e.g. a calendar list that opens on today and lets the
/// user scroll up into the past or down into the future.
///
/// [items] is one list in display order. The first item matching
/// [anchorWhere] is the anchor: it starts at scroll offset 0, so
/// `scrollController.jumpTo(0)` brings it back to the position set by
/// [anchor]. The items before it live at negative scroll offsets.
class BiDirectionalPagedList<T> extends StatefulWidget {
  /// [BiDirectionalPagedList] constructor
  const BiDirectionalPagedList({
    required this.items,
    required this.anchorWhere,
    required this.itemBuilder,
    required this.controller,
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

  /// All items, in display order (e.g. oldest day first). Pages fetched
  /// backward are prepended, pages fetched forward are appended.
  final List<T> items;

  /// Finds the anchor: the first item in [items] for which this returns true.
  ///
  /// The anchor and every item after it are shown from the seam onward; the
  /// items before it are shown above the seam. When no item matches, all
  /// items are shown above the seam.
  ///
  /// Since only the first match counts, [items] has to be sorted so that
  /// every item after the anchor matches too, e.g.
  /// `(day) => !day.isBefore(today)` for days sorted oldest first.
  ///
  /// To move the anchor, pass a new predicate and call
  /// [BiDirectionalScrollController.reset].
  final bool Function(T item) anchorWhere;

  /// A builder function that builds an item widget at the given index.
  ///
  /// The index is the item's position in [items].
  final Widget Function(BuildContext context, T item, int index) itemBuilder;

  /// A builder function that builds a separator widget between two items.
  /// No separator is built at the outer ends of the list.
  ///
  /// The index is the position in [items] of the item above (or before) the
  /// separator. The separator between the anchor and the item before it sits
  /// above the seam, so the anchor stays at scroll offset 0.
  final Widget Function(BuildContext, int)? separatorBuilder;

  /// [BiDirectionalScrollController] that manages pagination and loading
  /// state for both directions
  final BiDirectionalScrollController<dynamic> controller;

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
    final items = widget.items;
    final firstMatch = items.indexWhere(widget.anchorWhere);
    final anchorIndex = firstMatch == -1 ? items.length : firstMatch;
    final separatorBuilder = widget.separatorBuilder;
    final hasSeamSeparator =
        separatorBuilder != null &&
        anchorIndex > 0 &&
        anchorIndex < items.length;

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
            // Grows away from the seam: index 0 is the item right before the
            // anchor.
            itemCount: anchorIndex,
            itemIndex: (index) => anchorIndex - 1 - index,
            controller: widget.controller.backward,
            isBackward: true,
            emptyState: widget.backwardEmptyState ?? widget.emptyState,
          ),
        ),
        // The sliver right before the center one is laid out against the
        // seam, so this separator ends where the anchor starts.
        if (hasSeamSeparator)
          SliverPadding(
            padding: _crossAxisPadding(padding),
            sliver: SliverToBoxAdapter(
              child: separatorBuilder(context, anchorIndex - 1),
            ),
          ),
        SliverPadding(
          key: _centerKey,
          padding: padding,
          sliver: _buildSliver(
            itemCount: items.length - anchorIndex,
            itemIndex: (index) => anchorIndex + index,
            controller: widget.controller.forward,
            isBackward: false,
            emptyState: widget.forwardEmptyState ?? widget.emptyState,
          ),
        ),
      ],
    );
  }

  /// Keeps only the padding across the scroll axis, for the separator at
  /// the seam: the main axis padding belongs to the ends of the list.
  EdgeInsets _crossAxisPadding(EdgeInsets padding) {
    return switch (widget.scrollDirection) {
      Axis.vertical => EdgeInsets.only(
        left: padding.left,
        right: padding.right,
      ),
      Axis.horizontal => EdgeInsets.only(
        top: padding.top,
        bottom: padding.bottom,
      ),
    };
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

  /// Builds one direction. [itemIndex] maps an index within the sliver to a
  /// position in [BiDirectionalPagedList.items].
  Widget _buildSliver({
    required int itemCount,
    required int Function(int index) itemIndex,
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
            itemCount == 0 &&
            !hasError &&
            !controller.hasCompletedFirstFetch.value;

        final separatorBuilder = widget.separatorBuilder;

        return PagedSliverList(
          isLoading: isLoading || isAwaitingFirstFetch,
          itemCount: itemCount,
          hasError: hasError,
          hasReachedMax: controller.value.isLastPage,
          itemBuilder: (context, index) {
            final position = itemIndex(index);
            return widget.itemBuilder(
              context,
              widget.items[position],
              position,
            );
          },
          // The separator after sliver index i sits between i and i + 1. In
          // the backward direction i + 1 is the item above, so the separator
          // follows the item at itemIndex(i + 1).
          separatorBuilder: separatorBuilder == null
              ? null
              : (context, index) => separatorBuilder(
                  context,
                  isBackward ? itemIndex(index + 1) : itemIndex(index),
                ),
          onFetchData: controller.onFetchData,
          firstPageErrorBuilder: (context, onRetry) => Center(
            child: (widget.firstPageErrorBuilder ?? widget.errorBuilder)(
              context,
              onRetry,
            ),
          ),
          firstPageLoadingBuilder: (context) =>
              _loadingIndicator(context, isBackward: isBackward),
          loadMoreLoadingBuilder: (context) =>
              _loadingIndicator(context, isBackward: isBackward),
          firstPageNoItemsBuilder: (context) =>
              Center(child: emptyState ?? const SizedBox.shrink()),
          loadMoreErrorBuilder: (context, onRetry) =>
              Center(child: widget.errorBuilder(context, onRetry)),
          invisibleItemsThreshold: widget.invisibleItemsThreshold,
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
