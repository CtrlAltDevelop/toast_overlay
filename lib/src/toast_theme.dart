import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import 'toast_enums.dart';

/// The ready-made looks [ToastTheme.preset] knows.
enum ToastThemePreset { material, ios, minimal }

/// The colours for one [ToastStatus]: the icon tile background and the icon.
@immutable
class ToastStatusColors {
  const ToastStatusColors({required this.background, required this.foreground});

  final Color background;
  final Color foreground;

  ToastStatusColors lerpTo(ToastStatusColors other, double t) =>
      ToastStatusColors(
        background: Color.lerp(background, other.background, t) ?? background,
        foreground: Color.lerp(foreground, other.foreground, t) ?? foreground,
      );
}

/// Everything the toast needs to paint itself.
///
/// Register it as a [ThemeExtension] so the toast follows your app's light and
/// dark themes:
///
/// ```dart
/// MaterialApp(
///   theme: ThemeData(extensions: const [ToastTheme.light]),
///   darkTheme: ThemeData(extensions: const [ToastTheme.dark]),
/// );
/// ```
///
/// When no extension is registered the toast falls back to [ToastTheme.of],
/// which derives a usable palette from the ambient [ColorScheme].
@immutable
class ToastTheme extends ThemeExtension<ToastTheme> {
  const ToastTheme({
    required this.surface,
    required this.borderColor,
    required this.titleColor,
    required this.subtitleColor,
    required this.closeIconColor,
    required this.statusColors,
    this.titleStyle,
    this.subtitleStyle,
    this.referenceStyle,
    this.actionStyle,
    this.actionColor,
    this.fontFamily,
    this.maxWidth = 520,
    this.shadows = const [],
    this.cardRadius = const BorderRadius.all(Radius.circular(12)),
    this.iconRadius = const BorderRadius.all(Radius.circular(6)),
    this.cardShape,
    this.iconShape,
    this.icons = const ToastIcons(),
    this.glowBuilder,
  });

  /// A ready-made theme, in the light or dark variant.
  ///
  /// ```dart
  /// ThemeData(extensions: [ToastTheme.preset(ToastThemePreset.ios)])
  /// ```
  factory ToastTheme.preset(
    ToastThemePreset preset, [
    Brightness brightness = Brightness.light,
  ]) => switch (preset) {
    ToastThemePreset.material => brightness == Brightness.dark ? dark : light,
    ToastThemePreset.ios => _ios(brightness == Brightness.dark),
    ToastThemePreset.minimal => _minimal(brightness == Brightness.dark),
  };

  /// The Material preset, light.
  static const ToastTheme light = ToastTheme(
    surface: Color(0xFFF7F2FA),
    borderColor: Color(0xFFCAC4D0),
    titleColor: Color(0xFF1D1B20),
    subtitleColor: Color(0xFF49454F),
    closeIconColor: Color(0xFF49454F),
    statusColors: {
      ToastStatus.error: ToastStatusColors(
        background: Color(0xFFF9DEDC),
        foreground: Color(0xFFB3261E),
      ),
      ToastStatus.success: ToastStatusColors(
        background: Color(0xFFD6F0DA),
        foreground: Color(0xFF1B6B2F),
      ),
      ToastStatus.info: ToastStatusColors(
        background: Color(0xFFE8DEF8),
        foreground: Color(0xFF6750A4),
      ),
      ToastStatus.warning: ToastStatusColors(
        background: Color(0xFFFFE9C2),
        foreground: Color(0xFF8A5100),
      ),
    },
    shadows: [
      BoxShadow(color: Color(0x1A000000), blurRadius: 16, offset: Offset(0, 4)),
    ],
  );

  /// The Material preset, dark.
  static const ToastTheme dark = ToastTheme(
    surface: Color(0xFF2B2930),
    borderColor: Color(0xFF49454F),
    titleColor: Color(0xFFE6E0E9),
    subtitleColor: Color(0xFFCAC4D0),
    closeIconColor: Color(0xFFCAC4D0),
    statusColors: {
      ToastStatus.error: ToastStatusColors(
        background: Color(0xFF8C1D18),
        foreground: Color(0xFFF2B8B5),
      ),
      ToastStatus.success: ToastStatusColors(
        background: Color(0xFF0F3D1B),
        foreground: Color(0xFF8FD99B),
      ),
      ToastStatus.info: ToastStatusColors(
        background: Color(0xFF4F378B),
        foreground: Color(0xFFD0BCFF),
      ),
      ToastStatus.warning: ToastStatusColors(
        background: Color(0xFF5C3A00),
        foreground: Color(0xFFFFC857),
      ),
    },
    shadows: [
      BoxShadow(color: Color(0x66000000), blurRadius: 16, offset: Offset(0, 4)),
    ],
  );

  static ToastTheme _ios(bool isDark) => ToastTheme(
    surface: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7),
    borderColor: const Color(0x00000000),
    titleColor: isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000),
    subtitleColor: isDark ? const Color(0xFFAEAEB2) : const Color(0xFF6C6C70),
    closeIconColor: const Color(0xFF8E8E93),
    cardRadius: const BorderRadius.all(Radius.circular(16)),
    iconRadius: const BorderRadius.all(Radius.circular(8)),
    statusColors: {
      ToastStatus.error: _tint(const Color(0xFFFF3B30)),
      ToastStatus.success: _tint(const Color(0xFF34C759)),
      ToastStatus.info: _tint(const Color(0xFF007AFF)),
      ToastStatus.warning: _tint(const Color(0xFFFF9500)),
    },
    shadows: const [
      BoxShadow(color: Color(0x26000000), blurRadius: 24, offset: Offset(0, 8)),
    ],
  );

  static ToastTheme _minimal(bool isDark) {
    final ink = isDark ? const Color(0xFFF5F5F5) : const Color(0xFF111111);
    return ToastTheme(
      surface: isDark ? const Color(0xFF111111) : const Color(0xFFFFFFFF),
      borderColor: isDark ? const Color(0xFF3A3A3A) : const Color(0xFFD4D4D4),
      titleColor: ink,
      subtitleColor: isDark ? const Color(0xFFA3A3A3) : const Color(0xFF666666),
      closeIconColor: const Color(0xFF8A8A8A),
      cardRadius: const BorderRadius.all(Radius.circular(4)),
      iconRadius: const BorderRadius.all(Radius.circular(2)),
      statusColors: {
        for (final status in ToastStatus.values)
          status: ToastStatusColors(
            background: const Color(0x00000000),
            foreground: ink,
          ),
      },
    );
  }

  /// A soft tile of [colour] behind a solid glyph of it.
  static ToastStatusColors _tint(Color colour) => ToastStatusColors(
    background: colour.withValues(alpha: 0.16),
    foreground: colour,
  );

  /// The toast card background.
  final Color surface;
  final Color borderColor;
  final Color titleColor;
  final Color subtitleColor;
  final Color closeIconColor;

  /// Per-status icon colours. Missing entries fall back to [titleColor].
  final Map<ToastStatus, ToastStatusColors> statusColors;

  /// Text styles. When null the ambient theme's body/caption styles are used.
  ///
  /// Anything they set wins: a [titleStyle] with its own `fontWeight`, `color`
  /// or `fontFamily` is used as given, rather than being overwritten by
  /// [titleColor] and the default semi-bold weight.
  final TextStyle? titleStyle;
  final TextStyle? subtitleStyle;

  /// Style of the `Ref: <id>` line. Falls back to [subtitleStyle].
  final TextStyle? referenceStyle;

  /// Style of the action button's label. Falls back to the title style at the
  /// subtitle's size.
  final TextStyle? actionStyle;

  /// The action button's label and ripple colour. Falls back to [titleColor];
  /// one colour for every status keeps the button legible on all four.
  final Color? actionColor;

  /// Font family for every line of the toast, for hosts that only want to swap
  /// the typeface. A family set on one of the styles above wins over this.
  final String? fontFamily;

  final List<BoxShadow> shadows;

  /// The widest the card is allowed to get, so a toast does not stretch across
  /// a desktop window. [double.infinity] restores the pre-1.2 full-width card.
  final double maxWidth;

  /// Corner radii of the toast card, per corner. Ignored when [cardShape] is
  /// set.
  final BorderRadius cardRadius;

  /// Corner radii of the leading icon tile. Ignored when [iconShape] is set.
  final BorderRadius iconRadius;

  /// Shape of the toast card. Overrides [cardRadius] when set; defaults to a
  /// squircle with a [cardRadius] radius.
  final ShapeBorder? cardShape;

  /// Shape of the leading icon tile. Overrides [iconRadius] when set; defaults
  /// to a squircle with an [iconRadius] radius.
  final ShapeBorder? iconShape;

  final ToastIcons icons;

  /// Optional decorative backdrop painted behind the card contents, built per
  /// status — this is where the host supplies its own glow images.
  final Widget Function(BuildContext context, ToastStatus status)? glowBuilder;

  ShapeBorder get resolvedCardShape =>
      cardShape ??
      RoundedSuperellipseBorder(
        side: BorderSide(width: 1, color: borderColor),
        borderRadius: cardRadius,
      );

  ShapeBorder get resolvedIconShape =>
      iconShape ?? RoundedSuperellipseBorder(borderRadius: iconRadius);

  /// The title style, with this theme's colour, weight and family filled in
  /// wherever [titleStyle] leaves them unset.
  TextStyle resolvedTitleStyle(TextTheme textTheme) {
    final base = titleStyle ?? textTheme.bodyMedium ?? const TextStyle();
    return base.copyWith(
      color: titleStyle?.color ?? titleColor,
      fontWeight: titleStyle?.fontWeight ?? FontWeight.w600,
      fontFamily: titleStyle?.fontFamily ?? fontFamily ?? base.fontFamily,
    );
  }

  /// The subtitle style, filled in the same way from [subtitleStyle].
  TextStyle resolvedSubtitleStyle(TextTheme textTheme) =>
      _detailStyle(subtitleStyle, textTheme);

  /// The reference-id style, falling back to [resolvedSubtitleStyle].
  TextStyle resolvedReferenceStyle(TextTheme textTheme) =>
      _detailStyle(referenceStyle ?? subtitleStyle, textTheme);

  TextStyle _detailStyle(TextStyle? style, TextTheme textTheme) {
    final base = style ?? textTheme.bodySmall ?? const TextStyle();
    return base.copyWith(
      color: style?.color ?? subtitleColor,
      fontFamily: style?.fontFamily ?? fontFamily ?? base.fontFamily,
    );
  }

  /// The action label style, filled in from this theme where [actionStyle]
  /// leaves things unset.
  TextStyle resolvedActionStyle(TextTheme textTheme) {
    final base = actionStyle ?? textTheme.labelLarge ?? const TextStyle();
    return base.copyWith(
      fontWeight: actionStyle?.fontWeight ?? FontWeight.w600,
      fontFamily: actionStyle?.fontFamily ?? fontFamily ?? base.fontFamily,
    );
  }

  ToastStatusColors colorsFor(ToastStatus status) =>
      statusColors[status] ??
      ToastStatusColors(background: surface, foreground: titleColor);

  /// The registered [ToastTheme], or one derived from the ambient
  /// [ColorScheme] when the host has not registered an extension.
  static ToastTheme of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<ToastTheme>() ??
        (_derived[theme] ??= _fromColorScheme(theme));
  }

  /// The derived theme per [ThemeData], so each card does not rebuild it.
  static final Expando<ToastTheme> _derived = Expando();

  static ToastTheme _fromColorScheme(ThemeData theme) {
    final scheme = theme.colorScheme;
    return ToastTheme(
      surface: scheme.surfaceContainerHigh,
      borderColor: scheme.outlineVariant,
      titleColor: scheme.onSurface,
      subtitleColor: scheme.onSurfaceVariant,
      closeIconColor: scheme.onSurfaceVariant,
      statusColors: {
        ToastStatus.error: ToastStatusColors(
          background: scheme.errorContainer,
          foreground: scheme.error,
        ),
        ToastStatus.success: ToastStatusColors(
          background: scheme.tertiaryContainer,
          foreground: scheme.tertiary,
        ),
        ToastStatus.info: ToastStatusColors(
          background: scheme.primaryContainer,
          foreground: scheme.primary,
        ),
        ToastStatus.warning: ToastStatusColors(
          background: scheme.secondaryContainer,
          foreground: scheme.secondary,
        ),
      },
      shadows: const [
        BoxShadow(
          color: Color(0x1A000000),
          blurRadius: 16,
          offset: Offset(0, 4),
        ),
      ],
    );
  }

  @override
  ToastTheme copyWith({
    Color? surface,
    Color? borderColor,
    Color? titleColor,
    Color? subtitleColor,
    Color? closeIconColor,
    Map<ToastStatus, ToastStatusColors>? statusColors,
    TextStyle? titleStyle,
    TextStyle? subtitleStyle,
    TextStyle? referenceStyle,
    TextStyle? actionStyle,
    Color? actionColor,
    String? fontFamily,
    double? maxWidth,
    List<BoxShadow>? shadows,
    BorderRadius? cardRadius,
    BorderRadius? iconRadius,
    ShapeBorder? cardShape,
    ShapeBorder? iconShape,
    ToastIcons? icons,
    Widget Function(BuildContext, ToastStatus)? glowBuilder,
  }) => ToastTheme(
    surface: surface ?? this.surface,
    borderColor: borderColor ?? this.borderColor,
    titleColor: titleColor ?? this.titleColor,
    subtitleColor: subtitleColor ?? this.subtitleColor,
    closeIconColor: closeIconColor ?? this.closeIconColor,
    statusColors: statusColors ?? this.statusColors,
    titleStyle: titleStyle ?? this.titleStyle,
    subtitleStyle: subtitleStyle ?? this.subtitleStyle,
    referenceStyle: referenceStyle ?? this.referenceStyle,
    actionStyle: actionStyle ?? this.actionStyle,
    actionColor: actionColor ?? this.actionColor,
    fontFamily: fontFamily ?? this.fontFamily,
    maxWidth: maxWidth ?? this.maxWidth,
    shadows: shadows ?? this.shadows,
    cardRadius: cardRadius ?? this.cardRadius,
    iconRadius: iconRadius ?? this.iconRadius,
    cardShape: cardShape ?? this.cardShape,
    iconShape: iconShape ?? this.iconShape,
    icons: icons ?? this.icons,
    glowBuilder: glowBuilder ?? this.glowBuilder,
  );

  @override
  ToastTheme lerp(ToastTheme? other, double t) {
    if (other == null) return this;
    return ToastTheme(
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      borderColor: Color.lerp(borderColor, other.borderColor, t) ?? borderColor,
      titleColor: Color.lerp(titleColor, other.titleColor, t) ?? titleColor,
      subtitleColor:
          Color.lerp(subtitleColor, other.subtitleColor, t) ?? subtitleColor,
      closeIconColor:
          Color.lerp(closeIconColor, other.closeIconColor, t) ?? closeIconColor,
      statusColors: {
        for (final status in ToastStatus.values)
          status: colorsFor(status).lerpTo(other.colorsFor(status), t),
      },
      titleStyle: TextStyle.lerp(titleStyle, other.titleStyle, t),
      subtitleStyle: TextStyle.lerp(subtitleStyle, other.subtitleStyle, t),
      referenceStyle: TextStyle.lerp(referenceStyle, other.referenceStyle, t),
      actionStyle: TextStyle.lerp(actionStyle, other.actionStyle, t),
      actionColor: Color.lerp(actionColor, other.actionColor, t),
      fontFamily: t < 0.5 ? fontFamily : other.fontFamily,
      // An uncapped width cannot be interpolated, only switched.
      maxWidth: maxWidth.isFinite && other.maxWidth.isFinite
          ? lerpDouble(maxWidth, other.maxWidth, t)!
          : (t < 0.5 ? maxWidth : other.maxWidth),
      shadows: BoxShadow.lerpList(shadows, other.shadows, t) ?? shadows,
      cardRadius:
          BorderRadius.lerp(cardRadius, other.cardRadius, t) ?? cardRadius,
      iconRadius:
          BorderRadius.lerp(iconRadius, other.iconRadius, t) ?? iconRadius,
      cardShape: t < 0.5 ? cardShape : other.cardShape,
      iconShape: t < 0.5 ? iconShape : other.iconShape,
      icons: t < 0.5 ? icons : other.icons,
      glowBuilder: t < 0.5 ? glowBuilder : other.glowBuilder,
    );
  }
}

/// The icon set used for each status and for the two action buttons.
@immutable
class ToastIcons {
  const ToastIcons({
    this.error = Icons.error,
    this.success = Icons.check_circle,
    this.info = Icons.info,
    this.warning = Icons.warning,
    this.close = Icons.close,
    this.copy = Icons.content_copy,
    this.copied = Icons.check,
  });

  final IconData error;
  final IconData success;
  final IconData info;
  final IconData warning;
  final IconData close;
  final IconData copy;
  final IconData copied;

  IconData forStatus(ToastStatus status) => switch (status) {
    ToastStatus.error => error,
    ToastStatus.success => success,
    ToastStatus.info => info,
    ToastStatus.warning => warning,
  };
}
