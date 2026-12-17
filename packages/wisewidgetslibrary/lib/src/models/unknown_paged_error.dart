import 'paged_error.dart';

/// [PagedError] used by `InfiniteScrollController` when `fetchNewPage` throws
/// something that is not a [PagedError], so the paged lists still show their
/// error state instead of silently stopping.
class UnknownPagedError extends PagedError {
  /// Constructor for [UnknownPagedError]
  UnknownPagedError(this.cause) : super(message: cause.toString());

  /// The original exception
  final Object cause;

  @override
  String get sheetBody => message;
}
