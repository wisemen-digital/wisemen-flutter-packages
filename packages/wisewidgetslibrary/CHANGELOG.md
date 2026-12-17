## 2.2.0

* Removed the `easy_infinite_pagination` dependency: the paged lists build their own slivers
* Paged lists fetch the next page when a list has no more items than `invisibleItemsThreshold`, and keep fetching after each page while the list is still that short
* Fetches are no longer debounced by 150 ms. `InfiniteScrollController` shares a fetch that is still in flight instead
* `PagedList` and `SliverPagedList` no longer build a separator between the last item and the loader

Added `BiDirectionalScrollController`: one controller for a list that pages in two directions from an anchor. Implement `fetchBackwardPage()` and `fetchForwardPage()`; each direction's cursor, loading and error state is under `backward` and `forward`, and `refresh()` and `reset()` act on both

`BiDirectionalPagedList`
* Takes one `items` list in display order and a `BiDirectionalScrollController`. The first item matching `anchorWhere` is placed at the seam; the items before it are shown above it
* `separatorBuilder` now also builds the separator between the anchor and the item before it, and no longer builds one at the outer ends of the list
* `forwardEmptyState` and `backwardEmptyState` are now shown when a direction has no items (they were ignored before)
* A failed first page now shows `errorBuilder` with a working retry instead of the empty state. Added `firstPageErrorBuilder` to show something else for a failed first page
* No longer flashes the empty state before the first fetch has finished
* Each direction now rebuilds on its own when its controller, loading or error state changes, instead of the whole list rebuilding when either direction starts or stops loading
* `padding` is no longer applied twice at the seam between the backward and forward items
* Shimmer placeholders in the backward direction now fade in from the loaded items outward, and there is no separator after the last placeholder any more
* Added `anchor` and `scrollCacheExtent`, passed to the underlying `CustomScrollView`
* Removed `shrinkWrap`: it never worked, since Flutter asserts that a `CustomScrollView` with a center sliver does not shrink wrap

`InfiniteScrollController`
* `refresh()` now keeps the cursor it fetched (it was thrown away, so the next fetch loaded the first page again), and stores and logs errors like `onFetchData()` instead of throwing them
* Added `reset({initialData})`, which goes back to the first page without fetching and discards the result of a fetch that is still in flight
* Added `hasCompletedFirstFetch`
* Calls to `onFetchData()` while a fetch is in flight now share that fetch
* Exceptions that are not a `PagedError` are now stored as an `UnknownPagedError` (new), so the list shows its error state instead of silently stopping
* `isLoading` and `error` are now `final` and disposed in `dispose()`

Breaking:
* `BiDirectionalPagedList` takes `items`, `anchorWhere` and `controller` instead of `backwardItems`, `forwardItems`, `backwardController` and `forwardController`. The index passed to `itemBuilder` and `separatorBuilder` is now the position in `items`.
* `BiDirectionalPagedList.shrinkWrap` is removed. Passing it only ever triggered Flutter's assert, so no working code used it.
* `InfiniteScrollController.refresh()` no longer throws when the fetch fails: read `error` instead.
* `InfiniteScrollController.isLoading` and `error` are `final`, so they can no longer be replaced.

## 2.1.8

* Updated majors of transitive dependencies (cached network image wasm issue fixes)

## 2.1.7

* Added a close button to `FullScreenImage`

## 2.1.6

* Added `BiDirectionalPagedList<T>` that pages both backward and forward from an anchor point, each direction driven by its own `InfiniteScrollController` (e.g. a calendar list that opens on today and pages into the past or future)

## 2.1.5

* Added Swift Package Manager support

## 2.1.4

* Added `onPageChanged` to the `imageCarousel` so it's caller can respond

## 2.1.3

* Added scrollDirection to the PagedList constructor

## 2.1.2

* Added invisibleItemsThreshold to the PagedList constructor

## 2.1.1

- Dependency update

## 2.1.0

* `PagedError` type
* `PaginationMeta` type
* `InfiniteScrollController` controller for paginated lists
* `PagedList<T>` and `SliverPagedList<T>` that consume `InfiniteScrollController`

## 2.0.4

* Added `PlatformButton2` (with the intention of removing current `PlatformButton`)

## 2.0.3

* Added `PlatformSliverRefreshControl`

## 2.0.2

* Dependency update

## 2.0.1

* Bugfix in `FullscreenImageCarousel`

## 2.0.0

* Updated PlatformDropdown
* Added documentation
* Removed all generation
* Removed unused widgets
* Removed localizations
* [Maintenance] Changed folder structure

## 1.0.26

* [BUGFIX] Make platform date picker work on iOS when 12hr clock is selected

## 1.0.25

* [BUGFIX] Pushed overlooked file from 1.0.24

## 1.0.24

* Improved UX for `FullscreenImageCarousel`. Made scrolling more smooth.
* Added clipBehavior parameter to `AnimatedClipRect`

## 1.0.23

* Fixed issue where imageCarousel would cause an `double can't be assigned to int` error for `FullscreenImageCarousel`

## 1.0.22

* Added close button to `FullscreenImageCarousel`
* Added page indicator to `FullscreenImageCarousel`
* Made it possible to add custom widgets to `FullscreenImageCarousel` overlay

## 1.0.21

* Updated basic child to accept and us initialPage if provided for `FullscreenImageCarousel`

## 1.0.20

* Fixed issue where not all parameters could be parsed to `FullscreenImageCarousel`
* Added two extra constructors for extra functionality options `FullscreenImageCarousel`

## 1.0.19

* Updated `FullscreenImageCarousel` to have swipe to dismiss functionality

## 1.0.18

* Changed `PlatformButton` to use `Material` instead of cupertinoButton. Button now has highlight instead of opacity.

## 1.0.17

* Changed `ValidatedTextFormField` to use `_defaultContextMenuBuilder` instead of null as default

## 1.0.16

* Added Arabic translations
* Changed `showPlatformDatePicker` to make use of the new iOS date picker style.

## 1.0.15

* Added a `PlatformSearchBar` and created a `SearchAppBarScaffold` for use when needing a large AppBar with search.

## 1.0.14

* passed all possible parameters from `ValidatedTextFormField`

## 1.0.13

* fixed keyboardType in `ValidatedTextFormField`

## 1.0.12

* fixed password toggle misaligned when error message is shown beneath `ValidatedTextFormField`
* set TextCapitalization to none when `isEmail` or `isPassword` in `ValidatedTextFormField`

## 1.0.11

* fixed labels not showing on Android in the `ValidatedTextFormField`
* fixed TextCapitalization bug in the `ValidatedTextFormField`

## 1.0.10

* added maxLines to 1 in constructor for `ValidatedTextFormField`

## 1.0.9

* added `minLines` and `maxLines` to `ValidatedTextFormField`

## 1.0.8

* updated packages

## 1.0.7

* updated `ValidatedTextFormField` to show correct label placement depending on Platform
* added `LabeledTextField` to show correct label placement depending on Platform

## 1.0.6

* added font size option to bottom nav bar

## 1.0.5

* updated packages

## 1.0.4

* added `cursorColor` and `iconSize` to `ValidatedTextFormField` 
* fixed bug where dialog was not popped when using the `showPlatformConfirmAlertDialog`

## 1.0.3

* Moved repo and updated packages

## 1.0.2

* Changed naming and formatting

## 1.0.0

* Initial version
