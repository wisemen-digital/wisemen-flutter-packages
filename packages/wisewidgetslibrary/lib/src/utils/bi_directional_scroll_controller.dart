import 'package:flutter/foundation.dart';

import '../models/models.dart';
import 'infinite_scroll_controller.dart';

/// Scroll controller for paginated data that grows in two directions from an
/// anchor point, e.g. a calendar that opens on today and pages into both the
/// past and the future.
///
/// Works like [InfiniteScrollController], once per direction: implement
/// [fetchBackwardPage] and [fetchForwardPage], and read each direction's
/// cursor, loading and error state from [backward] and [forward].
///
/// ```dart
/// class EventsController extends BiDirectionalScrollController<String> {
///   EventsController()
///     : super(
///         backwardInitialData: const EventsMeta(next: 'today', pageSize: 20),
///         forwardInitialData: const EventsMeta(next: 'today', pageSize: 20),
///       );
///
///   @override
///   Future<EventsMeta> fetchBackwardPage() =>
///       repository.fetchEvents(before: backward.value.pageKey);
///
///   @override
///   Future<EventsMeta> fetchForwardPage() =>
///       repository.fetchEvents(after: forward.value.pageKey);
///
///   @override
///   Future<void> logError(Object error, StackTrace stackTrace) => ...;
/// }
/// ```
///
/// Like [InfiniteScrollController], the controller only tracks pagination:
/// the fetched items are owned by the consumer and passed to the paged list.
abstract class BiDirectionalScrollController<PageKeyType> {
  /// [BiDirectionalScrollController] constructor
  BiDirectionalScrollController({
    required PaginationMeta<PageKeyType> backwardInitialData,
    required PaginationMeta<PageKeyType> forwardInitialData,
  }) : _backwardInitialData = backwardInitialData,
       _forwardInitialData = forwardInitialData;

  final PaginationMeta<PageKeyType> _backwardInitialData;
  final PaginationMeta<PageKeyType> _forwardInitialData;

  /// Pagination state of the items before the anchor: the cursor
  /// (`backward.value`), `isLoading`, `error` and `hasCompletedFirstFetch`.
  ///
  /// Its `onFetchData`, `refresh` and `reset` act on this direction only.
  late final InfiniteScrollController<PageKeyType> backward =
      _DirectionController(
        initialData: _backwardInitialData,
        fetch: fetchBackwardPage,
        log: logError,
      );

  /// Pagination state of the items from the anchor onward: the cursor
  /// (`forward.value`), `isLoading`, `error` and `hasCompletedFirstFetch`.
  ///
  /// Its `onFetchData`, `refresh` and `reset` act on this direction only.
  late final InfiniteScrollController<PageKeyType> forward =
      _DirectionController(
        initialData: _forwardInitialData,
        fetch: fetchForwardPage,
        log: logError,
      );

  /// Fetches the next page before the anchor, starting from
  /// `backward.value.pageKey`.
  /// Should throw a [PagedError] on exceptions; any other exception is
  /// wrapped in an [UnknownPagedError].
  Future<PaginationMeta<PageKeyType>> fetchBackwardPage();

  /// Fetches the next page from the anchor onward, starting from
  /// `forward.value.pageKey`.
  /// Should throw a [PagedError] on exceptions; any other exception is
  /// wrapped in an [UnknownPagedError].
  Future<PaginationMeta<PageKeyType>> fetchForwardPage();

  /// Logs the error for debugging purposes. (usually to Sentry)
  Future<void> logError(Object error, StackTrace stackTrace);

  /// Resets both directions to their first page and fetches them again.
  ///
  /// See [InfiniteScrollController.refresh].
  Future<void> refresh() async {
    await Future.wait([backward.refresh(), forward.refresh()]);
  }

  /// Resets both directions to their initial data without fetching.
  ///
  /// Use this to move the anchor: clear the items, pass the list its new
  /// anchor, call [reset] with cursors starting at the new anchor, and jump
  /// the scroll position back to 0.
  ///
  /// See [InfiniteScrollController.reset].
  void reset({
    PaginationMeta<PageKeyType>? backwardInitialData,
    PaginationMeta<PageKeyType>? forwardInitialData,
  }) {
    backward.reset(initialData: backwardInitialData);
    forward.reset(initialData: forwardInitialData);
  }

  /// Disposes both directions.
  @mustCallSuper
  void dispose() {
    backward.dispose();
    forward.dispose();
  }
}

/// One direction of a [BiDirectionalScrollController], fetching through the
/// callbacks of its parent.
class _DirectionController<PageKeyType>
    extends InfiniteScrollController<PageKeyType> {
  _DirectionController({
    required super.initialData,
    required Future<PaginationMeta<PageKeyType>> Function() fetch,
    required Future<void> Function(Object error, StackTrace stackTrace) log,
  }) : _fetch = fetch,
       _log = log;

  final Future<PaginationMeta<PageKeyType>> Function() _fetch;
  final Future<void> Function(Object error, StackTrace stackTrace) _log;

  @override
  Future<PaginationMeta<PageKeyType>> fetchNewPage() => _fetch();

  @override
  Future<void> logError(Object error, StackTrace stackTrace) =>
      _log(error, stackTrace);
}
