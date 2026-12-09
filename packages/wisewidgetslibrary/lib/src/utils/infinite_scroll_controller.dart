import 'package:flutter/foundation.dart';

import '../models/models.dart';

/// Infinite scroll controller for paginated data fetching.
///
/// The controller only tracks the pagination cursor ([value]), the loading
/// state and the error state. The fetched items themselves are owned by the
/// consumer and passed to the paged list widgets.
abstract class InfiniteScrollController<PageKeyType>
    extends ValueNotifier<PaginationMeta<PageKeyType>> {
  /// [InfiniteScrollController] constructor
  InfiniteScrollController({required PaginationMeta<PageKeyType> initialData})
    : initial = initialData,
      super(initialData);

  /// Pagination metadata for first page
  final PaginationMeta<PageKeyType> initial;

  /// Value notifier to indicate if data is currently being loaded.
  final ValueNotifier<bool> isLoading = ValueNotifier(false);

  /// Value notifier to hold any error that occurs during data fetching.
  ///
  /// Exceptions that are not a [PagedError] are wrapped in an
  /// [UnknownPagedError], so the list always shows its error state.
  final ValueNotifier<PagedError?> error = ValueNotifier(null);

  final ValueNotifier<bool> _hasCompletedFirstFetch = ValueNotifier(false);

  /// Whether at least one fetch finished (successfully or not) since the
  /// controller was created or last [reset].
  ///
  /// The paged lists show their first page loading state instead of the
  /// empty state until this is true.
  ValueListenable<bool> get hasCompletedFirstFetch => _hasCompletedFirstFetch;

  int _generation = 0;
  Future<void>? _inFlight;
  bool _isDisposed = false;

  /// Fetches a new page of data if lastPage is false.
  /// Should throw a [PagedError] on exceptions; any other exception is
  /// wrapped in an [UnknownPagedError].
  Future<PaginationMeta<PageKeyType>> fetchNewPage();

  /// Logs the error for debugging purposes. (usually to Sentry)
  Future<void> logError(Object error, StackTrace stackTrace);

  /// Fetches the next page and sets the loading state.
  ///
  /// Calls made while a fetch is in flight share that fetch instead of
  /// starting a second one.
  Future<void> onFetchData() {
    final inFlight = _inFlight;
    if (inFlight != null) return inFlight;

    if (value.isLastPage) {
      error.value = null;
      _hasCompletedFirstFetch.value = true;
      return Future.value();
    }

    return _fetch();
  }

  /// Resets the controller to the first page and fetches it again.
  ///
  /// A fetch that is still in flight is discarded: its result no longer
  /// changes the controller. Errors are stored in [error] and logged, like in
  /// [onFetchData], instead of being thrown.
  Future<void> refresh() {
    _generation++;
    _inFlight = null;
    value = initial;
    return _fetch();
  }

  /// Resets the controller to [initialData] (or [initial]) without fetching.
  ///
  /// A fetch that is still in flight is discarded. Call [onFetchData] (or
  /// let the paged list call it) to load the first page again.
  void reset({PaginationMeta<PageKeyType>? initialData}) {
    _generation++;
    _inFlight = null;
    value = initialData ?? initial;
    error.value = null;
    isLoading.value = false;
    _hasCompletedFirstFetch.value = false;
  }

  Future<void> _fetch() {
    final future = _runFetch(_generation);
    _inFlight = future;
    future.whenComplete(() {
      if (identical(_inFlight, future)) _inFlight = null;
    }).ignore();
    return future;
  }

  Future<void> _runFetch(int generation) async {
    bool isCurrent() => generation == _generation && !_isDisposed;

    error.value = null;
    isLoading.value = true;
    try {
      final result = await fetchNewPage();
      if (isCurrent()) value = result;
    } on PagedError catch (e, stackTrace) {
      if (isCurrent()) error.value = e;
      await logError(e, stackTrace);
    } catch (e, stackTrace) {
      if (isCurrent()) error.value = UnknownPagedError(e);
      await logError(e, stackTrace);
    } finally {
      if (isCurrent()) {
        isLoading.value = false;
        _hasCompletedFirstFetch.value = true;
      }
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    isLoading.dispose();
    error.dispose();
    _hasCompletedFirstFetch.dispose();
    super.dispose();
  }
}
