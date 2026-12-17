import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:wisewidgetslibrary/wisewidgetslibrary.dart';

import '../models/paged_error_test.dart';
import '../models/pagination_meta_test.dart';

class FailingOnceController extends InfiniteScrollController<int> {
  FailingOnceController({required super.initialData});

  int fetchCount = 0;

  @override
  Future<TestPaginationMeta> fetchNewPage() async {
    fetchCount++;
    if (fetchCount == 1) throw Exception('refresh failed');
    return const TestPaginationMeta(
      next: 2,
      pageSize: TestPaginationMeta.appPageSize,
    );
  }

  @override
  Future<void> logError(Object error, StackTrace stackTrace) => Future.value();
}

/// Each fetch waits for its own completer, so tests decide when (and in
/// which order) fetches finish.
class ManualController extends InfiniteScrollController<int> {
  ManualController({required super.initialData});

  final List<Completer<TestPaginationMeta>> fetches = [];
  final List<Object> loggedErrors = [];

  @override
  Future<TestPaginationMeta> fetchNewPage() {
    final completer = Completer<TestPaginationMeta>();
    fetches.add(completer);
    return completer.future;
  }

  @override
  Future<void> logError(Object error, StackTrace stackTrace) async {
    loggedErrors.add(error);
  }
}

TestPaginationMeta page(int? next) =>
    TestPaginationMeta(next: next, pageSize: TestPaginationMeta.appPageSize);

void main() {
  test('a failed refresh stores the error and does not block the next '
      'onFetchData', () async {
    final controller = FailingOnceController(
      initialData: TestPaginationMeta.firstPage,
    );

    await controller.refresh();
    expect(controller.isLoading.value, false);
    expect(controller.error.value, isA<UnknownPagedError>());

    await controller.onFetchData();
    expect(controller.fetchCount, 2);
    expect(controller.error.value, isNull);
    expect(controller.value.next, 2);
  });

  test('refresh keeps the fetched cursor', () async {
    final controller = ManualController(
      initialData: TestPaginationMeta.firstPage,
    );

    final refresh = controller.refresh();
    controller.fetches.single.complete(page(7));
    await refresh;

    expect(controller.value.next, 7);
  });

  test('concurrent onFetchData calls share one fetch', () async {
    final controller = ManualController(
      initialData: TestPaginationMeta.firstPage,
    );

    final first = controller.onFetchData();
    final second = controller.onFetchData();
    expect(controller.fetches, hasLength(1));

    controller.fetches.single.complete(page(2));
    await Future.wait([first, second]);

    // Once the shared fetch is done, the next call starts a new one.
    unawaited(controller.onFetchData());
    expect(controller.fetches, hasLength(2));
    controller.fetches.last.complete(page(null));
  });

  test('a non PagedError is wrapped in an UnknownPagedError', () async {
    final controller = ManualController(
      initialData: TestPaginationMeta.firstPage,
    );

    final fetch = controller.onFetchData();
    controller.fetches.single.completeError(StateError('boom'));
    await fetch;

    final error = controller.error.value;
    expect(error, isA<UnknownPagedError>());
    expect((error! as UnknownPagedError).cause, isA<StateError>());
    expect(error.sheetBody, contains('boom'));
    expect(controller.loggedErrors.single, isA<StateError>());
  });

  test('a PagedError is stored as is', () async {
    final controller = ManualController(
      initialData: TestPaginationMeta.firstPage,
    );

    final fetch = controller.onFetchData();
    final pagedError = TestPagedError(message: 'nope');
    controller.fetches.single.completeError(pagedError);
    await fetch;

    expect(controller.error.value, same(pagedError));
  });

  test(
    'reset discards the result of a fetch that is still in flight',
    () async {
      final controller = ManualController(
        initialData: TestPaginationMeta.firstPage,
      );

      final staleFetch = controller.onFetchData();
      controller.reset(initialData: page(10));

      expect(controller.isLoading.value, false);
      expect(controller.hasCompletedFirstFetch.value, false);
      expect(controller.value.next, 10);

      controller.fetches.single.complete(page(99));
      await staleFetch;

      expect(controller.value.next, 10);
      expect(controller.isLoading.value, false);
      expect(controller.hasCompletedFirstFetch.value, false);

      // A new fetch is not blocked by the discarded one.
      final freshFetch = controller.onFetchData();
      expect(controller.fetches, hasLength(2));
      controller.fetches.last.complete(page(11));
      await freshFetch;
      expect(controller.value.next, 11);
      expect(controller.hasCompletedFirstFetch.value, true);
    },
  );

  test('reset discards a stale error', () async {
    final controller = ManualController(
      initialData: TestPaginationMeta.firstPage,
    );

    final staleFetch = controller.onFetchData();
    controller.reset();
    controller.fetches.single.completeError(TestPagedError(message: 'late'));
    await staleFetch;

    expect(controller.error.value, isNull);
  });

  test('onFetchData on the last page completes the first fetch without '
      'fetching', () async {
    final controller = ManualController(initialData: page(null));

    await controller.onFetchData();

    expect(controller.fetches, isEmpty);
    expect(controller.hasCompletedFirstFetch.value, true);
  });

  test('a fetch finishing after dispose does not throw', () async {
    final controller = ManualController(
      initialData: TestPaginationMeta.firstPage,
    );

    final fetch = controller.onFetchData();
    controller.dispose();
    controller.fetches.single.complete(page(2));

    await expectLater(fetch, completes);
  });
}
