import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shimmer/shimmer.dart';
import 'package:wisewidgetslibrary/wisewidgetslibrary.dart';

import '../models/paged_error_test.dart';
import '../models/pagination_meta_test.dart';

typedef FetchPage = Future<TestPaginationMeta> Function();

Future<TestPaginationMeta> lastPage() => Future.value(
  const TestPaginationMeta(
    next: null,
    pageSize: TestPaginationMeta.appPageSize,
  ),
);

Future<TestPaginationMeta> failingPage() async {
  throw TestPagedError(
    message: 'An error occurred',
    title: 'Error',
    lastTimeFetched: DateTime.now(),
  );
}

Future<TestPaginationMeta> throwingPage() async => throw StateError('boom');

Future<TestPaginationMeta> slowLastPage() async {
  await Future<void>.delayed(const Duration(seconds: 1));
  return const TestPaginationMeta(
    next: null,
    pageSize: TestPaginationMeta.appPageSize,
  );
}

class TestBiDirectionalController extends BiDirectionalScrollController<int> {
  TestBiDirectionalController({
    FetchPage backward = lastPage,
    FetchPage forward = lastPage,
  }) : _fetchBackward = backward,
       _fetchForward = forward,
       super(
         backwardInitialData: TestPaginationMeta.firstPage,
         forwardInitialData: TestPaginationMeta.firstPage,
       );

  final FetchPage _fetchBackward;
  final FetchPage _fetchForward;

  @override
  Future<TestPaginationMeta> fetchBackwardPage() => _fetchBackward();

  @override
  Future<TestPaginationMeta> fetchForwardPage() => _fetchForward();

  @override
  Future<void> logError(Object error, StackTrace stackTrace) => Future.value();
}

/// Counts fetches; the first returns a next page, the rest are the last.
class CountingFetch {
  int fetchCount = 0;

  Future<TestPaginationMeta> call() {
    fetchCount++;
    return Future.value(
      TestPaginationMeta(
        next: fetchCount == 1 ? 2 : null,
        pageSize: TestPaginationMeta.appPageSize,
      ),
    );
  }
}

/// The first fetch waits for [firstFetch]; tracks concurrent fetches.
class PendingFirstFetch {
  final Completer<TestPaginationMeta> firstFetch = Completer();
  int fetchCount = 0;
  int inFlight = 0;
  int maxInFlight = 0;

  Future<TestPaginationMeta> call() async {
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
}

/// Items below 3 come before the anchor, so the default items show 1 and 2
/// above the seam and 3, 4 and 5 below it.
bool fromThree(int item) => item >= 3;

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
    List<int> items = const [1, 2, 3, 4, 5],
    bool Function(int item) anchorWhere = fromThree,
    BiDirectionalScrollController<int>? controller,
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
          items: items,
          anchorWhere: anchorWhere,
          controller: controller ?? TestBiDirectionalController(),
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

  testWidgets('shows emptyState when there are no items', (tester) async {
    await tester.pumpWidget(
      buildBiDirectionalPagedList(items: []),
    );
    await tester.pumpAndSettle();
    expect(find.text('No items'), findsWidgets);
  });

  testWidgets(
    'shows a loading indicator instead of the empty state before the first '
    'fetch finished',
    (tester) async {
      await tester.pumpWidget(
        buildBiDirectionalPagedList(items: []),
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
        items: [],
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
      final controller = TestBiDirectionalController(forward: failingPage);
      await tester.pumpWidget(
        buildBiDirectionalPagedList(
          items: [1, 2],
          controller: controller,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No items'), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
      expect(controller.forward.error.value, isNotNull);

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
        items: [1, 2],
        controller: TestBiDirectionalController(forward: failingPage),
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
        items: const [2, 3],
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

  testWidgets('shows retry when a fetch throws a non PagedError', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildBiDirectionalPagedList(
        items: [1, 2],
        controller: TestBiDirectionalController(forward: throwingPage),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets(
    'shows errorBuilder for forward direction without affecting backward items',
    (tester) async {
      await tester.pumpWidget(
        buildBiDirectionalPagedList(
          items: [1, 2],
          controller: TestBiDirectionalController(forward: failingPage),
        ),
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
      await tester.pumpWidget(
        buildBiDirectionalPagedList(
          items: [3, 4, 5],
          controller: TestBiDirectionalController(backward: failingPage),
        ),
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
        items: const [2, 3],
      ),
    );
    // The only separator sits at the seam, just above the viewport.
    expect(find.byType(Divider, skipOffstage: false), findsOneWidget);
  });

  testWidgets(
    'loading indicator shows independently while forward is loading',
    (
      tester,
    ) async {
      final controller = TestBiDirectionalController(forward: slowLastPage);

      unawaited(controller.forward.refresh());
      await tester.pumpWidget(
        buildBiDirectionalPagedList(controller: controller),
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
      final controller = TestBiDirectionalController(forward: slowLastPage);

      unawaited(controller.forward.refresh());
      await tester.pumpWidget(
        buildBiDirectionalPagedList(
          items: const [1, 2],
          controller: controller,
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
    final controller = TestBiDirectionalController(forward: slowLastPage);

    unawaited(controller.forward.refresh());
    await tester.pumpWidget(
      buildBiDirectionalPagedList(
        items: const [1, 2],
        controller: controller,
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
      final forwardFetch = CountingFetch();

      await tester.pumpWidget(
        buildBiDirectionalPagedList(
          items: [3, 4, 5],
          controller: TestBiDirectionalController(forward: forwardFetch.call),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 200));

      // The start fetch plus the next page.
      expect(forwardFetch.fetchCount, 2);
    },
  );

  testWidgets(
    'does not fetch while the start fetch of a short list is in flight',
    (tester) async {
      final forwardFetch = PendingFirstFetch();

      await tester.pumpWidget(
        buildBiDirectionalPagedList(
          items: [3, 4, 5],
          controller: TestBiDirectionalController(forward: forwardFetch.call),
        ),
      );
      // One frame for the list to rebuild with the start fetch loading, then
      // past the 150 ms debounce while that fetch is still pending.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(forwardFetch.fetchCount, 1);

      forwardFetch.firstFetch.complete(
        const TestPaginationMeta(
          next: 2,
          pageSize: TestPaginationMeta.appPageSize,
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 200));

      // The next page is still fetched once the start fetch is done.
      expect(forwardFetch.fetchCount, 2);
      expect(forwardFetch.maxInFlight, 1);
    },
  );

  testWidgets('renders separatorBuilder between shimmer placeholders', (
    tester,
  ) async {
    final controller = TestBiDirectionalController(forward: slowLastPage);

    unawaited(controller.forward.refresh());
    await tester.pumpWidget(
      buildBiDirectionalPagedList(
        items: const [1, 2],
        controller: controller,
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

  testWidgets('places the first item matching anchorWhere at the seam', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildBiDirectionalPagedList(anchorWhere: (item) => item >= 4),
    );
    await tester.pumpAndSettle();

    final anchorTile = tester.getRect(
      find.ancestor(of: find.text('Item 4'), matching: find.byType(ListTile)),
    );
    expect(anchorTile.top, 0);
    expect(find.text('Item 3'), findsNothing);

    await scrollToRevealBackwardItems(tester);
    expect(find.text('Item 3'), findsOneWidget);
  });

  testWidgets('shows every item above the seam when none matches', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildBiDirectionalPagedList(
        items: const [1, 2],
        forwardEmptyState: const Text('No forward items'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No forward items'), findsOneWidget);
    expect(find.text('Item 1'), findsNothing);

    await scrollToRevealBackwardItems(tester);
    expect(find.text('Item 1'), findsOneWidget);
    expect(find.text('Item 2'), findsOneWidget);
    // Display order is kept: 1 above 2.
    expect(
      tester.getRect(find.text('Item 1')).top,
      lessThan(tester.getRect(find.text('Item 2')).top),
    );
  });

  testWidgets('passes the position in items to itemBuilder and '
      'separatorBuilder', (tester) async {
    await tester.pumpWidget(
      buildBiDirectionalPagedList(
        anchor: 0.5,
        itemBuilder: (context, item, index) =>
            SizedBox(height: 40, child: Text('Item $item at $index')),
        separatorBuilder: (context, index) =>
            SizedBox(height: 10, child: Text('Separator $index')),
      ),
    );
    await tester.pumpAndSettle();

    for (var index = 0; index < 5; index++) {
      expect(find.text('Item ${index + 1} at $index'), findsOneWidget);
    }

    double top(String text) => tester.getRect(find.text(text)).top;
    // Each separator sits right below the item at its index, including the
    // one at the seam between items 2 and 3.
    for (final index in [0, 1, 2, 3]) {
      expect(find.text('Separator $index'), findsOneWidget);
      expect(top('Separator $index'), top('Item ${index + 1} at $index') + 40);
    }
    expect(find.text('Separator 4'), findsNothing);
  });

  testWidgets('keeps the anchor at the seam below the seam separator', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildBiDirectionalPagedList(
        anchor: 0.5,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemBuilder: (context, item, index) =>
            SizedBox(height: 40, child: Text('Item $item')),
        separatorBuilder: (context, index) =>
            SizedBox(height: 10, child: Text('Separator $index')),
      ),
    );
    await tester.pumpAndSettle();

    final viewport = tester.getRect(find.byType(CustomScrollView));
    final seam = viewport.top + viewport.height / 2;
    final separator = tester.getRect(find.text('Separator 1'));
    expect(tester.getRect(find.text('Item 3')).top, seam);
    expect(separator.bottom, seam);
    expect(separator.left, viewport.left + 16);
  });

  for (final (side, items) in [
    ('backward', const [3, 4]),
    ('forward', const [1, 2]),
  ]) {
    testWidgets('builds separators only between items when the $side side '
        'is empty', (tester) async {
      await tester.pumpWidget(
        buildBiDirectionalPagedList(
          items: items,
          separatorBuilder: (context, index) => Text('Separator $index'),
        ),
      );
      await tester.pumpAndSettle();
      await scrollToRevealBackwardItems(tester);

      expect(find.text('Separator 0'), findsOneWidget);
      expect(find.textContaining('Separator', skipOffstage: false), findsOne);
    });
  }
  testWidgets('fetches each direction from the controller', (tester) async {
    final backwardFetch = CountingFetch();
    final forwardFetch = CountingFetch();

    await tester.pumpWidget(
      buildBiDirectionalPagedList(
        items: [],
        anchor: 0.5,
        controller: TestBiDirectionalController(
          backward: backwardFetch.call,
          forward: forwardFetch.call,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(backwardFetch.fetchCount, greaterThan(0));
    expect(forwardFetch.fetchCount, greaterThan(0));
  });

  testWidgets('shows the backward loader above the backward items', (
    tester,
  ) async {
    final controller = TestBiDirectionalController(backward: slowLastPage);

    unawaited(controller.backward.refresh());
    await tester.pumpWidget(
      buildBiDirectionalPagedList(controller: controller),
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 2000));
    await tester.pump();

    final loader = tester.getRect(find.byType(CircularProgressIndicator));
    expect(
      loader.bottom,
      lessThanOrEqualTo(tester.getRect(find.text('Item 1')).top),
    );

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  });
}
