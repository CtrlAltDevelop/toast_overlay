# Changelog

## 1.7.0 - 2026-12-30

Everything new is opt-in.

- **Queue.** `overflow: ToastOverflow.queue` makes new toasts wait instead of
  pushing the oldest out, with `queuedCount` and `clearQueue`.
- **De-duplication key.** `ToastConfig.dedupeKey` replaces the matching toast
  in place and restarts its countdown.
- **Await a dismissal** with `closed(id)`.
- **Countdown control.** `pause`, `resume`, `pauseAll`, `resumeAll` and
  `restartCountdown`.
- **Selective dismissal.** `dismissWhere`.
- **`toastCount`**, a listenable number of toasts on screen.
- **`ToastNavigatorObserver`** dismisses toasts on a page change.
- **Card options** on `ToastConfig` and `ToastDefaults`: `showCloseButton`,
  `titleMaxLines`, `subtitleMaxLines`, `horizontalMargin`,
  `dismissOnTapOutside` and `persistForScreenReaders`.
- **Screen reader text.** `ToastConfig.announcement`.
- **Fixed:** with the system's "remove animations" setting on, the countdown ran
  20 times too fast.
- **Fixed:** bottom and centre toasts were hidden behind the on-screen keyboard.
- **Fixed:** in right-to-left layouts the close button covered the status icon.
- **Fixed:** `updateToast` moving a toast to another position kept the old
  content.
- **Fixed:** `dismissAll` and `dismissGroup` left collapsed toasts to reappear.
- **Fixed:** with `groupSimilar`, two `track` calls with the same loading text
  shared one card.
- **Fixed:** animating between themes threw when one had an uncapped
  `maxWidth`.
- **Fixed:** restoring history twice duplicated it.
- **Fixed:** a refused clipboard write was an unhandled error.
- **Fixed:** the overlay entry was removed but never disposed.
- **Performance.** The fallback theme is derived once per `ThemeData` rather
  than on every card build.

## 1.6.1

No change to the package's API or behaviour.

- Search engines: canonical URL, clearer title, description and introduction on the published web page.
- CI: updated the GitHub Actions versions used by the workflows.

## 1.6.0

- **Dismiss reasons.** `onDismissed` reports a `ToastDismissReason`.
- **Sideways swipe** (`swipeHorizontally`) and a **center anchor**
  (`ToastPosition.center`). The new enum value means an exhaustive `switch`
  over `ToastPosition` needs a new case.
- **Custom content.** `leading` and `contentBuilder`.
- **Countdown pauses.** `pauseWhenBackgrounded` and `pauseOnLongPress`.
- **Haptics and keyboard.** Per-status `haptics` and `dismissOnEscape`.
- **Controller defaults** with `ToastDefaults`. `showToast` and `track`
  parameters are now nullable so that an omitted one takes the default;
  subclasses overriding them must update their signatures.
- **Fixed:** the `track` result toast now auto-dismisses; `updateToast` now
  applies a changed `duration`, and a reference id it adds stops the countdown.
- **Fixed:** toasts appear again after the host `Overlay` is recreated.
- **Fixed:** a toast shown while history is restoring no longer overwrites the
  stored history.
- **Fixed:** updated content is announced to screen readers.
- **Performance.** The countdown repaints only its ring and time bar, dragging
  no longer rebuilds the card, and a burst of toasts saves history once.

## 1.5.0

- **Six anchor points.** `ToastPosition` gains `topLeft`, `topRight`,
  `bottomLeft` and `bottomRight`; `top` and `bottom` remain the centred anchors.
- **Time bar.** `ToastConfig.showTimeBar` draws a bar that drains with the
  auto-dismiss countdown.
- **Grouping.** `groupSimilar` on the controller folds identical toasts into one
  card with a `×N` count and a restarted countdown (`ToastConfig.count`).
- **Swappable animations.** `ToastConfig.animation` with `slideFade` (default),
  `fade`, `scale`, `none`, or a custom `ToastAnimation`.
- **Persisted, filterable history.** `ToastHistoryRecord`, `ToastHistory.filter`,
  and `ToastHistoryStore` with `restore()`/`flush()`. `entries` is unchanged.
- **Performance.** In-place updates rebuild only the affected card, and toast
  slots are pooled.
- **Multiple actions.** `ToastConfig.actions` shows several action buttons on one
  toast.
- **Group dismiss.** Tag toasts with a `group` and dismiss them all at once with
  `ToastController.dismissGroup` / `Toast.dismissGroup`.
- **Collapsible stack.** `collapseAfter` collapses toasts beyond the limit into a
  `+N more` chip; tapping it expands the stack.
- **Theme presets.** `ToastTheme.preset(ToastThemePreset.material | ios | minimal,
  brightness)` returns a ready-made light or dark theme; register it as a
  `ThemeData` extension. `ToastTheme.light`/`dark` are the Material preset.

## 1.4.1

- Licensed under BSD-3-Clause. Requires a newer Dart SDK and Flutter; dependencies upgraded. No change to the public API.

## 1.4.0

- **`track(future)`.** `ToastController.track` / `Toast.track` shows a
  `loading` toast that stays up while a future runs, then turns the same toast
  into `success` — or into an error toast if it throws, rethrowing so callers
  still see the failure.
- **`progress` on `show` and `showToast`.** `Toast.show(progress: 0.4)` now
  works without building a `ToastConfig` by hand.
- **Fewer rebuilds.** `updateToast` with a config equal to the current one no
  longer rebuilds the stack, and the stack groups toasts by edge in one pass
  instead of one filter per position.
- The README documents the live demo and the AGPL-3.0-only licence the package
  now carries (previously MIT).

## 1.3.0

- **Determinate progress.** `ToastConfig.progress` (0 to 1) draws a thin bar
  along the bottom of the card — `'Uploading…'` at 0.4, pushed towards 1 with
  `updateToast` as the real work reports in. `copyWith(clearProgress: true)`
  removes it.
- **A little more life on entry and swipe.** The entrance animation now eases
  in with a slight overshoot instead of a flat fade, and dragging a card
  towards its edge fades it out over the same distance that would dismiss it,
  instead of staying fully opaque until the threshold.
- **Fixed a leak.** `dismissToast` on a toast that was then pushed off the
  stack by `maxStack`, or replaced by the next `show()` when `maxStack` is 1,
  never ran its exit animation to completion, so its id stayed in an internal
  set forever. Long-lived apps that show and dismiss toasts rapidly would grow
  that set without bound.
- **Update a toast in place.** `updateToast(id, config)` (and
  `Toast.updateToast`) replaces the content of an on-screen toast without
  restarting its entrance animation or auto-dismiss timer — for a toast that
  reports progress, e.g. `'Uploading…'` becoming `'Uploaded'`, instead of
  stacking a second toast.
- Added a `Publish` workflow: tagging a release (`vX.Y.Z` on `main`, matching
  `pubspec.yaml` and with a `CHANGELOG.md` entry) now publishes to pub.dev
  automatically via GitHub Actions' OIDC token, no stored credentials needed.

## 1.2.1

- No change to the published code. CI moved to the shared reusable workflow in
  CtrlAltDevelop/ci-workflows: formatting, `analyze --fatal-infos`, the tests,
  the example, a changelog entry per version, and a pana score with no points
  lost — the same gate across every package here.
- Dependency bounds are explicit ranges rather than carets — a floor that
  resolves on the supported SDK, the next major as the ceiling — so a consumer
  already on an older version in the same major is not forced to move.
- The README carries the pub, pub points, CI and licence badges the other
  packages here carry.

## 1.2.0

- **Actions.** A toast can carry a button — `action: ToastAction(label: 'Undo',
  onPressed: restore)`. It dismisses the toast when pressed unless
  `dismissOnPressed` is false. `ToastTheme.actionColor` and `actionStyle` paint
  it.

- **Tappable cards.** `onTap` makes the whole card a target, for a toast that
  opens the thing it is about. The close and copy buttons still win the gesture
  arena, so they keep working.

- **Swipe to dismiss.** A drag towards the anchored edge — up at the top, down
  at the bottom — throws the toast away past 40% of its height, or on a flick;
  anything less springs back. Dragging the other way does nothing, so it never
  fights a scroll underneath. `dismissible: false` opts out.

- **The countdown pauses under a pointer.** Hovering a card stops the timer and
  leaving resumes it from where it stopped, so a toast does not vanish
  mid-sentence on desktop and web. `pauseOnHover: false` opts out.

- **Dismiss one toast.** `show` now returns the toast's id, and
  `dismissToast(id)` plays that one card's exit animation while the rest stay.
  `dismissAll()` animates every toast out; `dismiss()` still cuts them
  immediately.

- **Announced to screen readers.** The title and subtitle are one live region,
  and on platforms that support announcements the toast announces itself when
  it appears — assertively for an error, politely otherwise. A toast in an
  overlay was otherwise easy to miss before it auto-dismissed.

- **The card no longer stretches across a desktop window.** It is capped at
  `ToastTheme.maxWidth`, 520 by default, and centred.
  `maxWidth: double.infinity` restores the previous full-width card.

- A reference id now renders on any status. It used to be dropped on anything
  but `error`, which was surprising given `referenceId` also disables
  auto-dismiss whatever the status.

- **Lower floor, looser constraints.** The package now asks for Dart 3.12 and
  Flutter 3.44 — `material_ui`'s own minimum — instead of 3.13 / 3.47, and its
  dependencies float over a range rather than one major line: `material_ui`
  `>=1.0.0 <2.0.0`, `flutter_lints` `>=5.0.0 <7.0.0`. The test suite passes
  against the lowest versions the range allows as well as the newest.

- `ToastConfig.copyWith` covers every field. It only took `duration` and
  `offset` before.

## 1.1.0

- An error toast with both a `subtitle` and a `referenceId` now shows both,
  the `Ref:` line under the subtitle. Previously the reference id replaced the
  subtitle.

- The card is more compact. The dismiss button is now laid out on top of the
  card instead of in the title row, so its 48dp tap target no longer stretches
  the toast; the copy button, the leading icon tile and the paddings shrank to
  match, and the icon tile lost its drop shadow. A toast with a reference id is
  about half its previous height.

  Breaking for anyone building `ToastContent` directly: it no longer draws the
  close button, and its `onDismiss` and `timerAnimation` parameters are gone.
  `ToastCard` is unchanged.

- The example's glow backdrops are drawn with a `LinearGradient` instead of
  one WebP per status, so nothing has to be decoded, uploaded or cached to
  paint them. The four assets are gone; `glowBuilder` still takes any widget,
  images included.

- The README screenshots are all generated by
  `example/test/screenshots_test.dart` now, including the stacked and bottom
  ones, which were hand-taken on a simulator before.

## 1.0.0

Breaking. Read the first item before upgrading.

- **Moved to `package:material_ui`.** Material has been decoupled from the
  Flutter framework into its own package, and the toast now builds on it
  instead of `package:flutter/material.dart`.

  This is breaking because the two libraries declare *separate* types. The
  `ThemeExtension`, `ThemeData` and `ColorScheme` this package uses are
  `material_ui`'s, so an app still importing `package:flutter/material.dart`
  cannot register `ToastTheme` in its `ThemeData` — the types will not match.

  To upgrade, migrate your app the same way:

  ```sh
  dart fix --apply --code=migrate_design_widgets
  ```

  If you cannot migrate yet, stay on 0.3.0. Flutter's
  `MaterialUiCompatibilityBridge` can bridge a mixed tree, but it ships
  already deprecated and is not a long-term answer.

- Requires Dart 3.13 and Flutter 3.47.

- Dropped both previous third-party dependencies.
  - `figma_squircle` is gone. The squircle corners now come from the
    framework's own `RoundedSuperellipseBorder`. The corner curve is very
    slightly different from `SmoothRectangleBorder`; nothing else about the
    shapes changed. Passing your own `cardShape` / `iconShape` still wins,
    including a `SmoothRectangleBorder` if you depend on `figma_squircle`
    yourself.
  - `remixicon` is gone. `ToastIcons` now defaults to Material Icons. Set
    `ToastTheme.icons` to keep the Remix glyphs — `example/` shows this.

- The example's iOS deployment target is now 15.0, the minimum Flutter 3.47
  supports.

## 0.3.0

- Toasts can stack. `Toast.init(maxStack: 3)` (or `ToastController(maxStack:)`)
  keeps several toasts against their edge instead of replacing; the oldest one
  drops off past the limit, and `stackSpacing` sets the gap. The default of 1
  keeps the previous replace-on-show behaviour.
- `ToastTheme.cardRadius` and `ToastTheme.iconRadius` set the corner radii as a
  `BorderRadius`, without having to build a whole `ShapeBorder`. `cardShape` /
  `iconShape` still win when set.
- `ToastTheme.fontFamily` swaps the typeface for every line, and
  `referenceStyle` styles the `Ref: <id>` line on its own.
- `titleStyle` and `subtitleStyle` are now respected in full: a `fontWeight`,
  `color` or `fontFamily` they set is no longer overwritten by the theme's
  defaults.
- README screenshots are generated from the real widgets by
  `example/test/screenshots_test.dart`.

## 0.2.0

- Added `stringsBuilder`, which resolves `ToastStrings` against the toast's own
  `BuildContext` instead of freezing them when the controller is created. A
  controller is usually built before `runApp`, where no localisations exist, so
  fixed strings could never follow a locale change. `strings` still works for
  apps that do not localise.

## 0.1.0

Initial release.

- `Toast.show` / `ToastController` for overlay toasts with `error`, `success`,
  `info` and `warning` statuses, anchored top or bottom.
- Auto-dismiss with a countdown ring around the close button.
- Optional support `referenceId` rendered with a copy button; supplying one
  disables auto-dismiss so the user can copy it.
- `ToastTheme` extension for colours, text styles, shadows, shapes, icons and a
  `glowBuilder` backdrop, with a `ColorScheme`-derived fallback when none is
  registered.
- `ToastStrings` for host-supplied localisation, English by default.
- `ToastHistory` ring buffer and a `logger` callback.
- 48×48 tap targets and semantics labels on both action buttons.
