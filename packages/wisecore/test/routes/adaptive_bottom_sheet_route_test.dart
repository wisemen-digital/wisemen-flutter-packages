import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wisecore/wisecore.dart';

const _sheetKey = Key('sheet');
const _topPadding = 40.0;

final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);
final _android = TargetPlatformVariant.only(TargetPlatform.android);
final _allPlatforms = TargetPlatformVariant.all();
final _allExceptIos = TargetPlatformVariant.all(
  excluding: {TargetPlatform.iOS},
);

class _HomeRoute extends PageRouteInfo<void> {
  const _HomeRoute() : super(name);

  static const String name = 'HomeRoute';
  static final PageInfo page = PageInfo(
    name,
    builder: (data) => const Scaffold(),
  );
}

class _SheetRoute extends PageRouteInfo<void> {
  const _SheetRoute() : super(name);

  static const String name = 'SheetRoute';
  static final PageInfo page = PageInfo(
    name,
    builder: (data) => const _SheetPage(),
  );
}

class _SheetPage extends StatelessWidget {
  const _SheetPage();

  static late MediaQueryData mediaQuery;

  @override
  Widget build(BuildContext context) {
    mediaQuery = MediaQuery.of(context);
    return const ColoredBox(
      key: _sheetKey,
      color: Colors.white,
      child: SizedBox(height: 300, width: double.infinity),
    );
  }
}

class _TestRouter extends RootStackRouter {
  _TestRouter({this.swipeToDismiss});

  final bool Function()? swipeToDismiss;

  @override
  late final List<AutoRoute> routes = [
    AutoRoute(page: _HomeRoute.page, path: '/', initial: true),
    AdaptiveBottomSheetRoute<dynamic>(
      page: _SheetRoute.page,
      path: '/sheet',
      swipeToDismiss: swipeToDismiss,
    ),
  ];
}

void main() {
  final sheet = find.byKey(_sheetKey);

  Future<_TestRouter> pumpRouter(
    WidgetTester tester, {
    bool Function()? swipeToDismiss,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 800)
      ..padding = const FakeViewPadding(top: _topPadding);
    addTearDown(tester.view.reset);

    final router = _TestRouter(swipeToDismiss: swipeToDismiss);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router.config()));
    await tester.pumpAndSettle();
    return router;
  }

  Future<void> openSheet(WidgetTester tester, _TestRouter router) async {
    unawaited(router.push(const _SheetRoute()));
    await tester.pumpAndSettle();
    expect(sheet, findsOneWidget);
  }

  Future<void> dragSheetDown(WidgetTester tester) async {
    await tester.fling(sheet, const Offset(0, 400), 2000);
    await tester.pumpAndSettle();
  }

  ModalRoute<dynamic> sheetRoute(WidgetTester tester) =>
      ModalRoute.of(tester.element(sheet))!;

  group('AdaptiveBottomSheetRoute', () {
    testWidgets('opens a Cupertino sheet on iOS', variant: _ios, (
      tester,
    ) async {
      final router = await pumpRouter(tester);
      await openSheet(tester, router);

      expect(sheetRoute(tester), isA<CupertinoSheetRoute<dynamic>>());
    });

    testWidgets(
      'opens a modal bottom sheet on other platforms',
      variant: _allExceptIos,
      (tester) async {
        final router = await pumpRouter(tester);
        await openSheet(tester, router);

        final route = sheetRoute(tester);
        expect(route, isA<ModalBottomSheetRoute<dynamic>>());
        route as ModalBottomSheetRoute<dynamic>;
        expect(route.isScrollControlled, isTrue);
        expect(route.useSafeArea, isTrue);
      },
    );

    testWidgets(
      'removes the top padding inside the sheet',
      variant: _allPlatforms,
      (tester) async {
        final router = await pumpRouter(tester);
        await openSheet(tester, router);

        expect(_SheetPage.mediaQuery.padding.top, 0);
      },
    );

    testWidgets(
      'passes keyboard changes on to an open sheet',
      variant: _allPlatforms,
      (tester) async {
        final router = await pumpRouter(tester);
        await openSheet(tester, router);

        tester.view.viewInsets = const FakeViewPadding(bottom: 250);
        await tester.pumpAndSettle();

        expect(_SheetPage.mediaQuery.viewInsets.bottom, 250);
      },
    );

    testWidgets('returns the pop result', variant: _allPlatforms, (
      tester,
    ) async {
      final router = await pumpRouter(tester);
      final result = router.push<String>(const _SheetRoute());
      await tester.pumpAndSettle();

      await router.maybePop('done');
      await tester.pumpAndSettle();

      expect(await result, 'done');
      expect(sheet, findsNothing);
    });

    group('swipeToDismiss', () {
      testWidgets('is enabled by default', variant: _allPlatforms, (
        tester,
      ) async {
        final router = await pumpRouter(tester);
        await openSheet(tester, router);

        await dragSheetDown(tester);

        expect(sheet, findsNothing);
        expect(router.current.name, _HomeRoute.name);
      });

      testWidgets(
        'keeps the sheet open on drag when false',
        variant: _allPlatforms,
        (tester) async {
          final router = await pumpRouter(tester, swipeToDismiss: () => false);
          await openSheet(tester, router);

          await dragSheetDown(tester);

          expect(sheet, findsOneWidget);
          expect(router.current.name, _SheetRoute.name);
        },
      );

      testWidgets(
        'still allows popping when false',
        variant: _allPlatforms,
        (tester) async {
          final router = await pumpRouter(tester, swipeToDismiss: () => false);
          await openSheet(tester, router);

          await router.maybePop();
          await tester.pumpAndSettle();

          expect(sheet, findsNothing);
        },
      );

      for (final canDismiss in [true, false]) {
        testWidgets(
          'controls dismissing by barrier tap when $canDismiss',
          variant: _android,
          (tester) async {
            final router = await pumpRouter(
              tester,
              swipeToDismiss: () => canDismiss,
            );
            await openSheet(tester, router);

            await tester.tapAt(const Offset(200, 100));
            await tester.pumpAndSettle();

            expect(sheet, canDismiss ? findsNothing : findsOneWidget);
          },
        );
      }

      testWidgets(
        'is evaluated each time the sheet opens',
        variant: _allPlatforms,
        (tester) async {
          var calls = 0;
          var canDismiss = false;
          final router = await pumpRouter(
            tester,
            swipeToDismiss: () {
              calls++;
              return canDismiss;
            },
          );
          expect(calls, 0);

          await openSheet(tester, router);
          expect(calls, 1);
          await dragSheetDown(tester);
          expect(sheet, findsOneWidget);
          await router.maybePop();
          await tester.pumpAndSettle();

          canDismiss = true;
          await openSheet(tester, router);
          expect(calls, 2);
          await dragSheetDown(tester);
          expect(sheet, findsNothing);
        },
      );
    });

    test('forwards the route configuration', () {
      final guard = AutoRouteGuard.simple((resolver, _) => resolver.next());
      final child = AutoRoute(page: _HomeRoute.page, path: 'child');
      final route = AdaptiveBottomSheetRoute<dynamic>(
        page: _SheetRoute.page,
        path: '/sheet',
        guards: [guard],
        children: [child],
        meta: const {'key': 'value'},
        fullMatch: true,
        usesPathAsKey: true,
        keepHistory: false,
        maintainState: false,
        fullscreenDialog: true,
        allowSnapshotting: false,
      );

      expect(route.name, _SheetRoute.name);
      expect(route.path, '/sheet');
      expect(route.guards, [guard]);
      expect(route.children, [child]);
      expect(route.meta, {'key': 'value'});
      expect(route.fullMatch, isTrue);
      expect(route.usesPathAsKey, isTrue);
      expect(route.keepHistory, isFalse);
      expect(route.maintainState, isFalse);
      expect(route.fullscreenDialog, isTrue);
      expect(route.allowSnapshotting, isFalse);
    });
  });
}
