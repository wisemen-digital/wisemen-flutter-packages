import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:wisewidgetslibrary/wisewidgetslibrary.dart';

import '../models/pagination_meta_test.dart';

TestPaginationMeta page(int? next) =>
    TestPaginationMeta(next: next, pageSize: TestPaginationMeta.appPageSize);

/// Each fetch waits for its own completer, so tests decide when fetches
/// finish. Records the cursor each fetch started from.
class ManualBiDirectionalController extends BiDirectionalScrollController<int> {
  ManualBiDirectionalController()
    : super(backwardInitialData: page(-1), forwardInitialData: page(0));

  final List<Completer<TestPaginationMeta>> backwardFetches = [];
  final List<Completer<TestPaginationMeta>> forwardFetches = [];
  final List<int?> backwardCursors = [];
  final List<int?> forwardCursors = [];
  final List<Object> loggedErrors = [];

  @override
  Future<TestPaginationMeta> fetchBackwardPage() {
    backwardCursors.add(backward.value.pageKey);
    final completer = Completer<TestPaginationMeta>();
    backwardFetches.add(completer);
    return completer.future;
  }

  @override
  Future<TestPaginationMeta> fetchForwardPage() {
    forwardCursors.add(forward.value.pageKey);
    final completer = Completer<TestPaginationMeta>();
    forwardFetches.add(completer);
    return completer.future;
  }

  @override
  Future<void> logError(Object error, StackTrace stackTrace) async {
    loggedErrors.add(error);
  }
}

void main() {
  late ManualBiDirectionalController controller;

  setUp(() => controller = ManualBiDirectionalController());
  tearDown(() => controller.dispose());

  test('each direction starts at its own initial data', () {
    expect(controller.backward.value.pageKey, -1);
    expect(controller.forward.value.pageKey, 0);
  });

  test('each direction fetches through its own method and cursor', () async {
    final backwardDone = controller.backward.onFetchData();
    expect(controller.backwardFetches, hasLength(1));
    expect(controller.forwardFetches, isEmpty);
    expect(controller.backward.isLoading.value, true);
    expect(controller.forward.isLoading.value, false);

    controller.backwardFetches.single.complete(page(-2));
    await backwardDone;
    expect(controller.backward.value.pageKey, -2);
    expect(controller.forward.value.pageKey, 0);

    unawaited(controller.backward.onFetchData());
    expect(controller.backwardCursors, [-1, -2]);

    final forwardDone = controller.forward.onFetchData();
    controller.forwardFetches.single.complete(page(1));
    await forwardDone;
    expect(controller.forwardCursors, [0]);
    expect(controller.forward.value.pageKey, 1);
  });

  test('a failure in one direction does not touch the other', () async {
    final backwardDone = controller.backward.onFetchData();
    controller.backwardFetches.single.completeError(StateError('boom'));
    await backwardDone;

    expect(controller.backward.error.value, isA<UnknownPagedError>());
    expect(controller.forward.error.value, isNull);
    expect(controller.loggedErrors, hasLength(1));
  });

  test('refresh fetches both directions from their initial data', () async {
    final backwardDone = controller.backward.onFetchData();
    controller.backwardFetches.single.complete(page(-2));
    await backwardDone;

    final refreshed = controller.refresh();
    expect(controller.backwardCursors.last, -1);
    expect(controller.forwardCursors.last, 0);

    controller.backwardFetches.last.complete(page(-2));
    controller.forwardFetches.last.complete(page(1));
    await refreshed;
    expect(controller.backward.value.pageKey, -2);
    expect(controller.forward.value.pageKey, 1);
  });

  test('reset moves both directions to new initial data without fetching', () {
    unawaited(controller.forward.onFetchData());

    controller.reset(
      backwardInitialData: page(-10),
      forwardInitialData: page(10),
    );

    expect(controller.backward.value.pageKey, -10);
    expect(controller.forward.value.pageKey, 10);
    expect(controller.forward.isLoading.value, false);
    expect(controller.forward.hasCompletedFirstFetch.value, false);
    expect(controller.backwardFetches, isEmpty);
    expect(controller.forwardFetches, hasLength(1));
  });
}
