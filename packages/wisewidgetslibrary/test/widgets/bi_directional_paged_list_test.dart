import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shimmer/shimmer.dart';
import 'package:wisewidgetslibrary/wisewidgetslibrary.dart';

import '../models/paged_error_test.dart';
import '../models/pagination_meta_test.dart';

class FakeController extends InfiniteScrollController<int> {
  FakeController({required super.initialData});

  @override
  Future<TestPaginationMeta> fetchNewPage() => Future.value(
    const TestPaginationMeta(
      next: null,
      pageSize: TestPaginationMeta.appPageSize,
    ),
  );

  @override
  Future<void> logError(Object error, StackTrace stackTrace) => Future.value();
}

class FakeErrorController extends InfiniteScrollController<int> {
  FakeErrorController({required super.initialData});

  @override
  Future<TestPaginationMeta> fetchNewPage() async {
    throw TestPagedError(
      message: 'An error occurred',
      title: 'Error',
      lastTimeFetched: DateTime.now(),
    );
  }

  @override
  Future<void> logError(Object error, StackTrace stackTrace) => Future.value();
}

class ThrowingController extends InfiniteScrollController<int> {
  ThrowingController({required super.initialData});

  @override
  Future<TestPaginationMeta> fetchNewPage() async => throw StateError('boom');

  @override
  Future<void> logError(Object error, StackTrace stackTrace) => Future.value();
}

class LoadingController extends InfiniteScrollController<int> {
  LoadingController({required super.initialData});

  @override
  Future<TestPaginationMeta> fetchNewPage() async {
    await Future<void>.delayed(const Duration(seconds: 1));
    return const TestPaginationMeta(
      next: null,
      pageSize: TestPaginationMeta.appPageSize,
    );
  }

  @override
  Future<void> logError(Object error, StackTrace stackTrace) => Future.value();
}

class CountingController extends InfiniteScrollController<int> {
  CountingController({required super.initialData});

  int fetchCount = 0;

  @override
  Future<TestPaginationMeta> fetchNewPage() {
    fetchCount++;
    return Future.value(
      TestPaginationMeta(
        next: fetchCount == 1 ? 2 : null,
        pageSize: TestPaginationMeta.appPageSize,
      ),
    );
  }

  @override
  Future<void> logError(Object error, StackTrace stackTrace) => Future.value();
}

class PendingFirstFetchController extends InfiniteScrollController<int> {
  PendingFirstFetchController({required super.initialData});

  final Completer<TestPaginationMeta> firstFetch = Completer();
  int fetchCount = 0;
  int inFlight = 0;
  int maxInFlight = 0;

  @override
  Future<TestPaginationMeta> fetchNewPage() async {
    fetchCount++;
    inFlight++;
    if (inFlight > maxInFlight) maxInFlight = inFlight;
    try {
      return fetchCount == 1
          ? await firstFetch.future
          : const TestPaginationMeta(
              next: null,
              pageSize: TestPaginationMeta.appPageSize,
            );
    } finally {
      inFlight--;
    }
  }

  @override
  Future<void> logError(Object error, StackTrace stackTrace) => Future.value();
}

void main() {
  // The backward direction renders above the anchor at negative scroll
  // offsets, which start outside the initial viewport (which shows the
  // forward direction starting right at the anchor). Dragging down scrolls
  // toward those negative offsets, revealing the backward items.
  Future<void> scrollToRevealBackwardItems(WidgetTester tester) async {
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 2000));
    await tester.pumpAndSettle();
  }

  Widget buildBiDirectionalPagedList({
    List<int> backwardItems = const [2, 1],
    List<int> forwardItems = const [3, 4, 5],
    InfiniteScrollController<int>? backwardController,
    InfiniteScrollController<int>? forwardController,
    Widget? emptyState,
    Widget Function(BuildContext, int, int)? itemBuilder,
    Widget Function(BuildContext, int)? separatorBuilder,
    Widget Function(BuildContext, void Function())? errorBuilder,
    int? shimmerItem,
    int pageSize = 25,
    Color? shimmerColor,
    Color? shimmerHighlightColor,
    Widget? forwardEmptyState,
    Widget? backwardEmptyState,
    Widget Function(BuildContext, void Function())? firstPageErrorBuilder,
    EdgeInsetsGeometry padding = EdgeInsets.zero,
    double anchor = 0.0,
    ScrollController? scrollController,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: BiDirectionalPagedList<int>(
          forwardEmptyState: forwardEmptyState,
          backwardEmptyState: backwardEmptyState,
          firstPageErrorBuilder: firstPageErrorBuilder,
          padding: padding,
          anchor: anchor,
          scrollController: scrollController,
          backwardItems: backwardItems,
          forwardItems: forwardItems,
          backwardController:
              backwardController ??
              FakeController(initialData: TestPaginationMeta.firstPage),
          forwardController:
              forwardController ??
              FakeController(initialData: TestPaginationMeta.firstPage),
          itemBuilder:
              itemBuilder ??
              (context, item, index) => ListTile(title: Text('Item $item')),
          emptyState: emptyState ?? const Text('No items'),
          errorBuilder:
              errorBuilder ??
              (context, onRetry) => ElevatedButton(
                onPressed: onRetry,
                child: const Text('Retry'),
              ),
          separatorBuilder: separatorBuilder,
          shimmerItem: shimmerItem,
          pageSize: pageSize,
          shimmerColor: shimmerColor,
          shimmerHighlightColor: shimmerHighlightColor,
        ),
      ),
    );
  }

  testWidgets('displays backward and forward items using itemBuilder', (
    tester,
  ) async {
    await tester.pumpWidget(buildBiDirectionalPagedList());
    expect(find.text('Item 3'), findsOneWidget);
    expect(find.text('Item 4'), findsOneWidget);
    expect(find.text('Item 5'), findsOneWidget);

    await scrollToRevealBackwardItems(tester);
    expect(find.text('Item 1'), findsOneWidget);
    expect(find.text('Item 2'), findsOneWidget);
  });

  testWidgets('shows emptyState when both lists are empty', (tester) async {
    await tester.pumpWidget(
      buildBiDirectionalPagedList(backwardItems: [], forwardItems: []),
    );
    await tester.pumpAndSettle();
    expect(find.text('No items'), findsWidgets);
  });

  testWidgets(
    'shows a loading indicator instead of the empty state before the first '
    'fetch finished',
    (tester) async {
      await tester.pumpWidget(
        buildBiDirectionalPagedList(backwardItems: [], forwardItems: []),
      );

      expect(find.text('No items'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('No items'), findsOneWidget);
    },
  );

  testWidgets('shows the per-direction empty states', (tester) async {
    await tester.pumpWidget(
      buildBiDirectionalPagedList(
        backwardItems: [],
        forwardItems: [],
        forwardEmptyState: const Text('No forward items'),
        backwardEmptyState: const Text('No backward items'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No forward items'), findsOneWidget);
    expect(find.text('No items'), findsNothing);

    await scrollToRevealBackwardItems(tester);
    expect(find.text('No backward items'), findsOneWidget);
  });

  testWidgets(
    'shows errorBuilder with a working retry when the first page fails',
    (tester) async {
      final forwardController = FakeErrorController(
        initialData: TestPaginationMeta.firstPage,
      );
      await tester.pumpWidget(
        buildBiDirectionalPagedList(
          forwardItems: [],
          forwardController: forwardController,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No items'), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
      expect(forwardController.error.value, isNotNull);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsOneWidget);
    },
  );

  testWidgets('uses firstPageErrorBuilder for a failed first page', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildBiDirectionalPagedList(
        forwardItems: [],
        forwardController: FakeErrorController(
          initialData: TestPaginationMeta.firstPage,
        ),
        firstPageErrorBuilder: (context, onRetry) =>
            const Text('First page failed'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('First page failed'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('applies the padding at the seam only once', (tester) async {
    await tester.pumpWidget(
      buildBiDirectionalPagedList(
        backwardItems: const [2],
        forwardItems: const [3],
        padding: const EdgeInsets.all(20),
      ),
    );
    await tester.pumpAndSettle();

    final forwardRect = tester.getRect(
      find.text('Item 3', skipOffstage: false),
    );
    final backwardTile = tester.getRect(
      find.ancestor(
        of: find.text('Item 2', skipOffstage: false),
        matching: find.byType(ListTile, skipOffstage: false),
      ),
    );
    final forwardTile = tester.getRect(
      find.ancestor(
        of: find.text('Item 3', skipOffstage: false),
        matching: find.byType(ListTile, skipOffstage: false),
      ),
    );

    expect(forwardRect.top, greaterThan(0));
    expect(forwardTile.top, 20);
    // The backward item ends right at the seam (scroll offset 0) instead of
    // 20 pixels above it.
    expect(backwardTile.bottom, 0);
  });

  testWidgets('places the seam at the given anchor', (tester) async {
    await tester.pumpWidget(
      buildBiDirectionalPagedList(anchor: 0.5),
    );
    await tester.pumpAndSettle();

    final viewport = tester.getRect(find.byType(CustomScrollView));
    final forwardTile = tester.getRect(
      find.ancestor(
        of: find.text('Item 3'),
        matching: find.byType(ListTile),
      ),
    );
    expect(forwardTile.top, viewport.top + viewport.height / 2);
    // The backward items are visible above the anchor without scrolling.
    expect(find.text('Item 2'), findsOneWidget);
  });

  testWidgets('jumpTo(0) brings the anchor back', (tester) async {
    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);
    await tester.pumpWidget(
      buildBiDirectionalPagedList(scrollController: scrollController),
    );
    await tester.pumpAndSettle();

    await scrollToRevealBackwardItems(tester);
    expect(scrollController.offset, lessThan(0));

    scrollController.jumpTo(0);
    await tester.pumpAndSettle();
    expect(
      tester
          .getRect(
            find.ancestor(
              of: find.text('Item 3'),
              matching: find.byType(ListTile),
            ),
          )
          .top,
      0,
    );
  });

  testWidgets('shows retry when fetchNewPage throws a non PagedError', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildBiDirectionalPagedList(
        forwardItems: [],
        forwardController: ThrowingController(
          initialData: TestPaginationMeta.firstPage,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets(
    'shows errorBuilder for forward direction without affecting backward items',
    (tester) async {
      final forwardController = FakeErrorController(
        initialData: TestPaginationMeta.firstPage,
      );
      await tester.pumpWidget(
        buildBiDirectionalPagedList(forwardController: forwardController),
      );
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsOneWidget);

      await scrollToRevealBackwardItems(tester);
      expect(find.text('Item 1'), findsOneWidget);
      expect(find.text('Item 2'), findsOneWidget);
    },
  );

  testWidgets(
    'shows errorBuilder for backward direction without affecting forward items',
    (tester) async {
      final backwardController = FakeErrorController(
        initialData: TestPaginationMeta.firstPage,
      );
      await tester.pumpWidget(
        buildBiDirectionalPagedList(backwardController: backwardController),
      );
      await tester.pumpAndSettle();
      expect(find.text('Item 3'), findsOneWidget);
      expect(find.text('Item 4'), findsOneWidget);
      expect(find.text('Item 5'), findsOneWidget);

      await scrollToRevealBackwardItems(tester);
      expect(find.text('Retry'), findsOneWidget);
    },
  );

  testWidgets('shows separatorBuilder between items', (tester) async {
    await tester.pumpWidget(
      buildBiDirectionalPagedList(
        separatorBuilder: (context, index) => const Divider(),
        backwardItems: const [1],
        forwardItems: const [2],
      ),
    );
    expect(find.byType(Divider), findsWidgets);
  });

  testWidgets(
    'loading indicator shows independently while forward is loading',
    (
      tester,
    ) async {
      final forwardController = LoadingController(
        initialData: TestPaginationMeta.firstPage,
      );

      unawaited(forwardController.refresh());
      await tester.pumpWidget(
        buildBiDirectionalPagedList(forwardController: forwardController),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.byType(CircularProgressIndicator), findsNothing);
    },
  );

  testWidgets(
    'shows shimmer placeholders instead of the circular indicator when '
    'shimmerItem is set',
    (tester) async {
      final forwardController = LoadingController(
        initialData: TestPaginationMeta.firstPage,
      );

      unawaited(forwardController.refresh());
      await tester.pumpWidget(
        buildBiDirectionalPagedList(
          forwardItems: const [],
          forwardController: forwardController,
          shimmerItem: 0,
          pageSize: 3,
        ),
      );

      expect(find.byType(Shimmer), findsNWidgets(3));
      expect(find.text('Item 0'), findsNWidgets(3));
      expect(find.byType(CircularProgressIndicator), findsNothing);

      // Let the pending fetch resolve so no timers remain after the test.
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('applies the given shimmerColor and shimmerHighlightColor', (
    tester,
  ) async {
    final forwardController = LoadingController(
      initialData: TestPaginationMeta.firstPage,
    );

    unawaited(forwardController.refresh());
    await tester.pumpWidget(
      buildBiDirectionalPagedList(
        forwardItems: const [],
        forwardController: forwardController,
        shimmerItem: 0,
        pageSize: 1,
        shimmerColor: Colors.red,
        shimmerHighlightColor: Colors.blue,
      ),
    );

    final shimmer = tester.widget<Shimmer>(find.byType(Shimmer));
    expect(shimmer.gradient.colors, contains(Colors.red));
    expect(shimmer.gradient.colors, contains(Colors.blue));

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'fetches the next page when a list has no more items than '
    'invisibleItemsThreshold',
    (tester) async {
      final forwardController = CountingController(
        initialData: TestPaginationMeta.firstPage,
      );

      await tester.pumpWidget(
        buildBiDirectionalPagedList(
          forwardItems: [0, 1, 2],
          forwardController: forwardController,
        ),
      );
      await tester.pumpAndSettle();
      // Fetches are debounced by defaultDebounceDuration (150 ms).
      await tester.pump(const Duration(milliseconds: 200));

      // The start fetch plus the next page.
      expect(forwardController.fetchCount, 2);
    },
  );

  testWidgets(
    'does not fetch while the start fetch of a short list is in flight',
    (tester) async {
      final forwardController = PendingFirstFetchController(
        initialData: TestPaginationMeta.firstPage,
      );

      await tester.pumpWidget(
        buildBiDirectionalPagedList(
          forwardItems: [0, 1, 2],
          forwardController: forwardController,
        ),
      );
      // One frame for the list to rebuild with the start fetch loading, then
      // past the 150 ms debounce while that fetch is still pending.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(forwardController.fetchCount, 1);

      forwardController.firstFetch.complete(
        const TestPaginationMeta(
          next: 2,
          pageSize: TestPaginationMeta.appPageSize,
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 200));

      // The next page is still fetched once the start fetch is done.
      expect(forwardController.fetchCount, 2);
      expect(forwardController.maxInFlight, 1);
    },
  );

  testWidgets('renders separatorBuilder between shimmer placeholders', (
    tester,
  ) async {
    final forwardController = LoadingController(
      initialData: TestPaginationMeta.firstPage,
    );

    unawaited(forwardController.refresh());
    await tester.pumpWidget(
      buildBiDirectionalPagedList(
        forwardItems: const [],
        forwardController: forwardController,
        shimmerItem: 0,
        pageSize: 3,
        separatorBuilder: (context, index) => const Divider(),
      ),
    );

    // Separators only go between placeholders, not after the last one.
    expect(find.byType(Divider), findsNWidgets(2));

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  });
}
