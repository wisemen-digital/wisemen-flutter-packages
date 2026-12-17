import 'package:auto_route/auto_route.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Route that presents its page as a bottom sheet in the style of the platform:
/// a [CupertinoSheetRoute] on iOS, a [ModalBottomSheetRoute] everywhere else.
class AdaptiveBottomSheetRoute<R> extends CustomRoute<R> {
  /// Constructor for [AdaptiveBottomSheetRoute]
  ///
  /// [swipeToDismiss] decides whether the user can dismiss the sheet by dragging
  /// it down or, outside iOS, by tapping the barrier. It is called each time the
  /// sheet opens and defaults to true. Popping the route always works.
  AdaptiveBottomSheetRoute({
    required super.page,
    super.fullscreenDialog,
    super.maintainState,
    super.fullMatch,
    super.guards,
    super.usesPathAsKey,
    super.children,
    super.meta,
    super.title,
    super.path,
    super.keepHistory,
    super.initial,
    super.allowSnapshotting,
    super.restorationId,
    bool Function()? swipeToDismiss,
  }) : super(
         customRouteBuilder:
             <T>(BuildContext context, Widget child, AutoRoutePage<T> page) {
               final canDismiss = swipeToDismiss?.call() ?? true;

               if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
                 return CupertinoSheetRoute<T>(
                   settings: page,
                   scrollableBuilder: (_, _) => child,
                   enableDrag: canDismiss,
                 );
               }

               return ModalBottomSheetRoute<T>(
                 settings: page,
                 builder: (_) => child,
                 useSafeArea: true,
                 isScrollControlled: true,
                 isDismissible: canDismiss,
                 enableDrag: canDismiss,
               );
             },
       );
}
