# toast_overlay

<p align="center">
  <a href="https://ctrlaltdev.me/toast_overlay/">
    <img src="https://img.shields.io/badge/%E2%96%B6_LIVE_DEMO-Try_it_in_your_browser-0175C2?style=for-the-badge&logo=flutter&logoColor=white&labelColor=0F172A" alt="Live demo: try it in your browser" height="44">
  </a>
</p>

[![pub package](https://img.shields.io/pub/v/toast_overlay.svg)](https://pub.dev/packages/toast_overlay)
[![pub points](https://img.shields.io/pub/points/toast_overlay)](https://pub.dev/packages/toast_overlay/score)
[![pub likes](https://img.shields.io/pub/likes/toast_overlay)](https://pub.dev/packages/toast_overlay/score)
[![CI](https://github.com/CtrlAltDevelop/toast_overlay/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/CtrlAltDevelop/toast_overlay/actions/workflows/ci.yml?query=branch%3Amain)
[![license: BSD-3-Clause](https://img.shields.io/badge/license-BSD--3--Clause-blue.svg)](https://github.com/CtrlAltDevelop/toast_overlay/blob/main/LICENSE)
[![live demo](https://img.shields.io/badge/demo-live-brightgreen)](https://ctrlaltdev.me/toast_overlay/)
[![Dart](https://img.shields.io/badge/Dart-%5E3.12-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Flutter](https://img.shields.io/badge/Flutter-%E2%89%A53.44-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![last commit](https://img.shields.io/github/last-commit/CtrlAltDevelop/toast_overlay/main)](https://github.com/CtrlAltDevelop/toast_overlay/commits/main)

An animated, themeable overlay toast for Flutter — with an auto-dismiss
countdown ring, and an optional support **reference id** the user can copy.

Unlike a `SnackBar`, it renders into the root `Overlay`, so it shows above
dialogs and bottom sheets and survives route changes. It has **no dependency on
your app's theme, assets or localisations** — you inject those.

| Three stacked at the top | One anchored to the bottom | A reference id, with a subtitle above it |
| --- | --- | --- |
| ![Three stacked toasts](screenshots/stacked.png) | ![A toast anchored to the bottom](screenshots/bottom.png) | ![An error toast with a subtitle and a reference id](screenshots/subtitle_and_reference.png) |

## Install

```bash
flutter pub add toast_overlay
```

Or add it to `pubspec.yaml` yourself — it is a runtime dependency:

```yaml
dependencies:
  toast_overlay: ">=1.2.0 <2.0.0"
  material_ui: ">=1.0.0 <2.0.0"
```

then:

```bash
flutter pub get
```

### Requires `package:material_ui`

Since 1.0.0 this package builds on [`material_ui`][material_ui], the standalone
Material library, rather than `package:flutter/material.dart`. The two declare
separate types, so your app has to be on `material_ui` as well — otherwise
`ToastTheme` cannot be registered in your `ThemeData`.

If your app still imports `package:flutter/material.dart`, migrate it with
Flutter's own fix:

```bash
dart fix --apply --code=migrate_design_widgets
```

Staying on `package:flutter/material.dart` for now? Use `toast_overlay: ^0.3.0`.

It needs Flutter 3.44.0 or newer (Dart 3.12.0), which is `material_ui`'s own
floor.

[material_ui]: https://pub.dev/packages/material_ui

## Use

Initialise once with your root navigator key:

```dart
final navigatorKey = GlobalKey<NavigatorState>();

MaterialApp(navigatorKey: navigatorKey, /* … */);

Toast.init(navigatorKey: navigatorKey);
```

Then, from anywhere:

```dart
Toast.show(
  status: ToastStatus.success,
  title: 'Order placed',
  subtitle: 'Your position is now open.',
);
```

| Parameter | Default | Meaning |
| --- | --- | --- |
| `status` | — | `error`, `success`, `info`, `warning` |
| `title` | — | Falls back to the status default when empty |
| `subtitle` | null | Secondary line, up to 3 lines |
| `referenceId` | null | Shown with a copy button; **disables auto-dismiss** |
| `action` | null | A `ToastAction` button under the text — `Undo`, `Retry` |
| `onTap` | null | Called when the card body is tapped; dismisses after |
| `position` | `top` | `top`, `bottom`, `topLeft`, `topRight`, `bottomLeft`, `bottomRight` or `center` |
| `offset` | `kToolbarHeight` | Distance from the anchored edge |
| `duration` | 3s | `null` keeps it up until dismissed |
| `dismissible` | true | Whether a swipe towards the edge dismisses |
| `pauseOnHover` | true | Whether a hovering pointer pauses the countdown |
| `showTimeBar` | false | A thin bar along the top that drains with the countdown |
| `animation` | `ToastAnimation.slideFade` | `slideFade`, `fade`, `scale`, `none`, or your own subclass |

`Toast.show` returns the toast's id, which `Toast.dismissToast` takes to remove
that one toast with its exit animation:

```dart
final id = Toast.show(status: ToastStatus.info, title: 'Uploading…', duration: null);
await upload();
Toast.dismissToast(id);
```

`Toast.dismissAll()` animates every toast out; `Toast.dismiss()` cuts them
immediately, without the exit animation.

## More options

```dart
Toast.init(
  navigatorKey: navigatorKey,
  // Used by show and track for anything a call leaves out.
  defaults: const ToastDefaults(position: ToastPosition.bottom),
  haptics: const {ToastStatus.error: ToastHaptic.heavy}, // per status
  dismissOnEscape: true, // Escape dismisses the newest toast
);

Toast.show(
  status: ToastStatus.info,
  title: 'New message',
  position: ToastPosition.center, // middle of the screen; offset is ignored
  onDismissed: (reason) => log(reason.name), // ToastDismissReason
  swipeHorizontally: true, // corners swipe to their side, others either way
  leading: const CircleAvatar(), // replaces the status icon
  contentBuilder: (context) => const MyContent(), // replaces text and actions
  pauseWhenBackgrounded: true, // hold the countdown while the app is hidden
  pauseOnLongPress: true, // hold the countdown while long-pressed
);
```

`title` is still announced and recorded in history when `contentBuilder` is
used.

## Controlling toasts

`Toast.instance.show` takes a `ToastConfig`, which carries every option:

```dart
final id = Toast.instance.show(
  const ToastConfig(
    status: ToastStatus.info,
    title: 'Syncing…',
    offset: kToolbarHeight,
    dedupeKey: 'sync',           // the next 'sync' toast replaces this one
    showCloseButton: false,      // swipe still dismisses
    dismissOnTapOutside: true,
    titleMaxLines: 3,
    subtitleMaxLines: 5,
    horizontalMargin: 12,
    announcement: 'Sync started', // what a screen reader says
    persistForScreenReaders: true, // no timeout under assistive navigation
  ),
);
```

All of these except `dedupeKey` and `announcement` can also be set once in
`ToastDefaults`.

```dart
Toast.pause(id);             // hold the countdown
Toast.resume(id);
Toast.restartCountdown(id);  // start it again from full
Toast.pauseAll();
Toast.resumeAll();
Toast.dismissWhere((t) => t.status == ToastStatus.error);
final reason = await Toast.closed(id); // null if already gone

ValueListenableBuilder<int>(
  valueListenable: Toast.toastCount,
  builder: (context, count, _) => Text('$count on screen'),
);
```

### Queueing

With `overflow: ToastOverflow.queue`, a toast that finds `maxStack` toasts up
waits its turn instead of pushing the oldest out. A toast that never
auto-dismisses holds its place until it is closed.

```dart
Toast.init(navigatorKey: navigatorKey, overflow: ToastOverflow.queue);
Toast.queuedCount;
Toast.clearQueue();
```

### Leaving a page

```dart
MaterialApp(
  navigatorObservers: [
    ToastNavigatorObserver(where: (toast) => toast.group == 'page'),
  ],
);
```

Without `where`, every toast is dismissed. Only page routes count, so dialogs
and bottom sheets leave toasts up.

## Actions and taps

Give a toast a button, and the toast dismisses itself once it is pressed:

```dart
Toast.show(
  status: ToastStatus.info,
  title: 'Order cancelled',
  action: ToastAction(
    label: 'Undo',                 // supply it already localised
    onPressed: restoreOrder,
    dismissOnPressed: true,        // false keeps the toast up
  ),
);
```

`onTap` makes the whole card tappable — for a toast that opens the thing it is
about. The close and copy buttons keep working; they win the gesture arena.

## Dismissing

Beyond the close button, a toast is dismissed by a swipe towards its anchored
edge — up for a top toast, down for a bottom one. A drag past 40% of the card's
height, or a flick, sends it away; anything less springs back. Dragging the
other way does nothing, so it never fights a scroll underneath. Set
`dismissible: false` to pin a toast to the close button alone.

On desktop and web a pointer resting on the card pauses the countdown and
resumes it on the way out, so a toast does not vanish mid-sentence. A touch
pointer never hovers, so `pauseOnHover` costs nothing on mobile.

## Stacking

By default each toast replaces the one on screen. Raise `maxStack` and they
stack against their edge instead — the oldest drops off once the limit is hit:

```dart
Toast.init(
  navigatorKey: navigatorKey,
  maxStack: 3,      // 1 (the default) replaces instead of stacking
  stackSpacing: 8,  // gap between two cards
);
```

Top-anchored and bottom-anchored toasts stack separately, each against its own
edge, and only the card nearest the edge keeps its `offset`.

### Grouping similar toasts

With `groupSimilar: true`, a toast identical to one on screen (same status,
title, subtitle, reference id and position) folds into it: the card shows
`Saved  ×3` and its countdown restarts, instead of stacking duplicates.

```dart
Toast.init(navigatorKey: navigatorKey, maxStack: 3, groupSimilar: true);
```

### Animations

Each toast picks how it enters and leaves with `animation:`. Subclass
`ToastAnimation` and implement `build` for your own.

```dart
Toast.show(status: ToastStatus.info, title: 'Hi', animation: ToastAnimation.scale);
```

## Tracking a future

`track` turns a pending operation into one toast that resolves in place:

```dart
await Toast.track(
  api.save(order),
  loading: 'Saving…',
  success: 'Saved',
  error: (e) => 'Could not save: $e',
);
```

It stays up while the future runs, becomes a success toast when it completes,
or an error toast if it throws — and rethrows, so your own error handling still
runs.

## Reference ids

When something fails you often want to hand the user something to quote to
support. Pass
a `referenceId` and the toast renders `Ref: <id>` with a copy button — and
**stops auto-dismissing**, because a toast that vanishes while you are copying
it is useless. It sits under the `subtitle` when you pass both, and works on
any status, not only `error`.

```dart
Toast.show(
  status: ToastStatus.error,
  title: 'Withdrawal failed',
  referenceId: response.traceId,
);
```

![An error toast with a reference id](screenshots/reference_id.png)

## Theming

Ready-made looks: `ToastTheme.preset(ToastThemePreset.ios, Brightness.dark)`
(also `material`, `minimal`), registered via `ThemeData(extensions: [...])`.

Register a `ToastTheme` extension and the toast follows your light and dark
themes:

```dart
MaterialApp(
  theme: ThemeData(extensions: const [ToastTheme(
    surface: Color(0xFFF7F8FA),
    borderColor: Color(0xFFE5E7EB),
    titleColor: Color(0xFF0A0C12),
    subtitleColor: Color(0xFF6B7280),
    closeIconColor: Color(0xFF9CA3AF),
    statusColors: {
      ToastStatus.success: ToastStatusColors(
        background: Color(0xFFD1FADF),
        foreground: Color(0xFF12B76A),
      ),
      // …
    },
  )]),
);
```

**If you register nothing, it still works** — the palette is derived from the
ambient `ColorScheme`.

### Corners

`cardRadius` and `iconRadius` are `BorderRadius`, so corners can differ — 12 and
6 all round by default:

```dart
ToastTheme(
  // …
  cardRadius: BorderRadius.circular(20),
  iconRadius: const BorderRadius.only(
    topLeft: Radius.circular(16),
    bottomRight: Radius.circular(16),
  ),
);
```

Pass `cardShape` or `iconShape` instead when you want a shape of your own; they
override the radii.

### Type

`fontFamily` swaps the typeface on every line. For finer control, `titleStyle`,
`subtitleStyle` and `referenceStyle` are used exactly as given — a weight,
colour or family you set there is never overwritten:

```dart
ToastTheme(
  // …
  fontFamily: 'Inter',
  titleStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
  subtitleStyle: TextStyle(fontSize: 13, height: 1.3),
  referenceStyle: TextStyle(fontSize: 12, letterSpacing: 0.4),
);
```

### Everything else

`ToastTheme` also carries `shadows`, `icons`, `maxWidth`, the action button's
`actionColor` and `actionStyle`, and a `glowBuilder` for painting a decorative
backdrop behind the card:

```dart
glowBuilder: (context, status) => DecoratedBox(
  decoration: BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      stops: const [0.08, 0.85],
      colors: [tint.withValues(alpha: 0), tint.withValues(alpha: 0.09)],
    ),
  ),
),
```

Return whatever you like — an `Image.asset` works too, but a gradient costs no
decode, no texture upload and no image cache, which is worth having on a layer
that is purely decorative. The glows in the screenshots above ship with the
example, not the package — see `example/lib/example_toast_theme.dart`.

## Localisation

The package ships English defaults and takes the rest from you, so it never
needs to own your ARB files:

```dart
Toast.init(
  navigatorKey: navigatorKey,
  strings: ToastStrings(
    error: l10n.toastTypeError,
    success: l10n.toastTypeSuccess,
    info: l10n.toastTypeInfo,
    warning: l10n.toastTypeWarning,
    referencePrefix: l10n.refPrefix,
    closeLabel: l10n.dismissNotification,
    copyReferenceLabel: l10n.copyReferenceId,
  ),
);
```

The two labels are the accessibility labels on the close and copy buttons. The
close button keeps a 48×48 tap target — it is laid out over the card, so the
room costs the toast no height.

## Without the global facade

`Toast` is a convenience wrapper. Inject a `ToastController` instead if you
prefer explicit dependencies — it is what the widget tests use:

```dart
final controller = ToastController(
  overlayResolver: () => navigatorKey.currentState?.overlay,
  strings: const ToastStrings(),
  logger: debugPrintToast,
);

controller.show(const ToastConfig(
  status: ToastStatus.info,
  title: 'Hello',
));
```

`overlayResolver` returning null makes `show` a safe no-op, which is what you
want before the first route is mounted. The toast is still recorded in history,
so nothing is silently lost.

## History and logging

The controller keeps the last 20 toasts for a debug screen, and can forward each
one to your own logger:

```dart
Toast.init(navigatorKey: navigatorKey, logger: myLogger.info);

for (final entry in Toast.history.entries) {
  print(entry); // 14:03:21.881 [error] Withdrawal failed — Please contact support.
}
```

Records are structured too, and can be filtered and persisted. Provide a
`ToastHistoryStore` (a two-method interface over whatever storage you use) and
call `restore()` at start-up:

```dart
final history = ToastHistory(capacity: 100, store: MyPrefsStore());
await history.restore();
Toast.init(navigatorKey: navigatorKey, history: history);

final failures = history.filter(
  statuses: {ToastStatus.error},
  query: 'upload',
  since: DateTime.now().subtract(const Duration(days: 1)),
);
```

## Performance

Updating a toast in place (`updateToast`, `track`, progress) redraws only that
card, not the whole stack, and the per-toast notifiers are pooled and reused.

## Accessibility

- The title and subtitle are one live region, so a screen reader reads them as
  a unit. On platforms that support announcements the toast is also announced
  when it appears — assertively for an error, politely otherwise — because a
  toast in an overlay is otherwise easy to miss before it auto-dismisses.
- The close and copy buttons are laid out small but keep a 48dp tap target, and
  carry the labels from `ToastStrings`.
- The swipe is excluded from semantics: the close button is the accessible way
  out, and a drag handler would merge the card into one unusable node.

## Behaviour notes

- Showing a toast replaces any toast already on screen, unless `maxStack` is
  above 1.
- The card is capped at `ToastTheme.maxWidth` (520 by default) and centred, so
  it does not stretch across a desktop window. `double.infinity` restores the
  full-width card.
- The countdown ring is only drawn while a toast is auto-dismissing.
- Bottom and centre toasts move above the on-screen keyboard.
- The system's "remove animations" setting does not shorten the countdown.
- The card is wrapped in a `RepaintBoundary` and passed as the `child` of its
  `AnimatedBuilder`, so the animation does not rebuild the content.
- The toast respects `SafeArea` on the edge it is anchored to.

## License

BSD-3-Clause
