import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quick_remote_shared/quick_remote_shared.dart';
import '../../../models/draw_tool.dart';
import '../../../models/overlay_style.dart';
import '../../../l10n/app_language.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/ui/ui.dart';
import 'touchpad_surface.dart';

/// The six inks of the pen and highlighter: the swatch and the BGR value
/// the PC takes.
List<(String, Color, int)> inkSwatches(BuildContext context) => [
      (context.l10n.colorRed, AppColors.inkRed, 255),
      (context.l10n.colorBlue, AppColors.inkBlue, 16711680),
      (context.l10n.colorGreen, AppColors.inkGreen, 65280),
      (context.l10n.colorYellow, AppColors.inkYellow, 65535),
      (context.l10n.colorWhite, AppColors.inkWhite, 16777215),
      (context.l10n.colorPurple, AppColors.inkPurple, 8388736),
    ];

/// The laser dot's colors on QuickRemote's overlay: its own orange (BGR of
/// AppColors.laser), then the inks that read on a slide.
List<(String, Color, int)> laserSwatches(BuildContext context) => [
      (context.l10n.colorOrange, AppColors.laser, OverlayStyle.usualLaserBgr),
      (context.l10n.colorRed, AppColors.inkRed, 255),
      (context.l10n.colorGreen, AppColors.inkGreen, 65280),
      (context.l10n.colorBlue, AppColors.inkBlue, 16711680),
      (context.l10n.colorPurple, AppColors.inkPurple, 8388736),
    ];

/// A small panel above the tool bar with a notch pointing down at the tool
/// at [anchor] (0 the left edge, 1 the right).
class ToolPopover extends StatelessWidget {
  const ToolPopover({super.key, required this.anchor, required this.child});

  final double anchor;
  final Widget child;

  static const _notch = 8.0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: _notch),
      child: CustomPaint(
        painter: _NotchPainter(anchor: anchor, fill: p.surfaceRaised, edge: p.border),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, AppSpace.sm, 14, AppSpace.sm),
          decoration: BoxDecoration(
            color: p.surfaceRaised,
            borderRadius: AppRadius.all(AppRadius.lg),
            border: Border.all(color: p.border),
            boxShadow: AppShadows.raised(p),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _NotchPainter extends CustomPainter {
  _NotchPainter({required this.anchor, required this.fill, required this.edge});

  final double anchor;
  final Color fill;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    const n = ToolPopover._notch;
    final x = (size.width * anchor).clamp(AppRadius.lg + n, size.width - AppRadius.lg - n);
    final path = Path()
      ..moveTo(x - n, size.height - 1)
      ..lineTo(x, size.height + n)
      ..lineTo(x + n, size.height - 1);
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_NotchPainter old) => old.anchor != anchor || old.fill != fill || old.edge != edge;
}

/// The pen's or highlighter's six inks; [selected] is the one last sent.
class InkPicker extends StatelessWidget {
  const InkPicker({
    super.key,
    required this.tool,
    required this.selected,
    required this.onPicked,
    required this.onClose,
    this.width,
    this.onWidth,
  });

  final DrawTool tool;
  final int? selected;

  /// The pen's width level and its picker, where the PC draws it (caps
  /// `penWidth`); null: no width row.
  final int? width;
  final ValueChanged<int>? onWidth;

  /// Gets the BGR value.
  final ValueChanged<int> onPicked;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final swatches = inkSwatches(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(tool.icon, color: tool.colorIn(p), size: 18),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Text(
                tool == DrawTool.pen ? context.l10n.penColorTitle : context.l10n.highlighterColorTitle,
                style: AppType.titleSmall.copyWith(color: p.textPrimary, fontSize: 14),
              ),
            ),
            AppIconButton(icon: Icons.close_rounded, tooltip: context.l10n.close, size: 32, iconSize: 20, onPressed: onClose),
          ],
        ),
        const SizedBox(height: AppSpace.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final (name, color, bgr) in swatches)
              Pressable(
                semanticLabel: name,
                selected: bgr == selected,
                pressedScale: 0.88,
                borderRadius: AppRadius.all(AppRadius.pill),
                onTap: () {
                  HapticFeedback.lightImpact();
                  onPicked(bgr);
                },
                child: Column(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: bgr == selected ? p.textPrimary : p.textPrimary.withValues(alpha: 0), width: 2.5),
                      ),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(color: p.surfaceRaised, width: 3),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.xxs),
                    ExcludeSemantics(
                      child: Text(name, style: AppType.bodySmall.copyWith(color: p.textSecondary, fontSize: 10.5)),
                    ),
                  ],
                ),
              ),
          ],
        ),
        if (onWidth != null) ...[
          const SizedBox(height: AppSpace.xs),
          PenWidthRow(selected: width ?? RemoteCommands.penWidthDefault, onPicked: onWidth!),
        ],
      ],
    );
  }
}

/// The pen's width levels, thin to thick, each a dot of its size.
class PenWidthRow extends StatelessWidget {
  const PenWidthRow({super.key, required this.selected, required this.onPicked});

  final int selected;
  final ValueChanged<int> onPicked;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        SizedBox(
          width: 64,
          child: Text(
            context.l10n.penWidthTitle,
            style: AppType.bodySmall.copyWith(color: p.textSecondary, fontSize: 12),
          ),
        ),
        for (var level = 1; level <= RemoteCommands.penWidthLevels; level++)
          Expanded(
            child: Pressable(
              semanticLabel: context.l10n.penWidthLevel(level),
              selected: level == selected,
              pressedScale: 0.88,
              borderRadius: AppRadius.all(AppRadius.pill),
              onTap: () {
                HapticFeedback.lightImpact();
                onPicked(level);
              },
              child: SizedBox(
                height: 40,
                child: Center(
                  child: Container(
                    width: 4.0 + level * 3.5,
                    height: 4.0 + level * 3.5,
                    decoration: BoxDecoration(
                      color: level == selected ? p.textPrimary : p.textSecondary.withValues(alpha: 0.6),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Why the pen and highlighter take no color in this program.
class NoColorNote extends StatelessWidget {
  const NoColorNote({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, color: p.info, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(
                text: context.l10n.colorUnavailableTitle,
                style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w700),
              ),
              TextSpan(text: ' ${context.l10n.colorUnavailableBody}'),
            ]),
            style: AppType.bodySmall.copyWith(color: p.textSecondary, fontSize: 12.5),
          ),
        ),
      ],
    );
  }
}

/// What the laser is, from a PC whose overlay draws it: the dot, the
/// spotlight (the screen darkened but for a circle under the finger) or a
/// magnifier (Windows PCs only).
enum LaserStyle {
  laser(RemoteCommands.modeLaser, Icons.highlight_rounded),
  spotlight(RemoteCommands.modeSpotlight, Icons.flashlight_on_rounded),
  zoom(RemoteCommands.modeZoom, Icons.zoom_in_rounded);

  const LaserStyle(this.command, this.icon);

  /// What a touch sends.
  final String command;
  final IconData icon;

  String label(BuildContext context) => switch (this) {
    LaserStyle.laser => context.l10n.toolLaser,
    LaserStyle.spotlight => context.l10n.toolSpotlight,
    LaserStyle.zoom => context.l10n.toolZoom,
  };
}

/// Picks the [LaserStyle]; [zoom]: the PC has a magnifier.
class LaserStylePicker extends StatelessWidget {
  const LaserStylePicker({
    super.key,
    required this.style,
    required this.zoom,
    required this.onPicked,
    required this.onClose,
    this.spotlight = true,
    this.overlayStyle,
    this.onColor,
    this.onSize,
    this.onTrail,
  });

  final LaserStyle style;
  final bool zoom;

  /// The dot's color and size and their pickers, where the PC draws the
  /// laser (caps `laserStyle`); null: none.
  final OverlayStyle? overlayStyle;
  final ValueChanged<int>? onColor;
  final ValueChanged<int>? onSize;

  /// The dot's trail, where the PC draws one (caps `laserTrail`).
  final ValueChanged<bool>? onTrail;

  /// The PC has the spotlight (from a PC that sends caps, it may not).
  final bool spotlight;
  final ValueChanged<LaserStyle> onPicked;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(DrawTool.laser.icon, color: DrawTool.laser.colorIn(p), size: 18),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Text(
                context.l10n.laserStyleTitle,
                style: AppType.titleSmall.copyWith(color: p.textPrimary, fontSize: 14),
              ),
            ),
            if (overlayStyle != null && onTrail != null) ...[
              _TrailKey(on: overlayStyle!.laserTrail, onChanged: onTrail!),
              const SizedBox(width: AppSpace.xs),
            ],
            AppIconButton(icon: Icons.close_rounded, tooltip: context.l10n.close, size: 32, iconSize: 20, onPressed: onClose),
          ],
        ),
        const SizedBox(height: AppSpace.xs),
        AppSegmented<LaserStyle>(
          height: 40,
          selected: style,
          onChanged: (value) {
            HapticFeedback.lightImpact();
            onPicked(value);
          },
          segments: [
            for (final option in LaserStyle.values)
              if ((option != LaserStyle.zoom || zoom) && (option != LaserStyle.spotlight || spotlight))
                AppSegment(value: option, label: option.label(context), icon: option.icon),
          ],
        ),
        const SizedBox(height: AppSpace.xs),
        Text(
          context.l10n.laserStyleSpotlightNote,
          style: AppType.bodySmall.copyWith(color: p.textSecondary, fontSize: 12),
        ),
        if (overlayStyle != null && onColor != null && onSize != null) ...[
          const SizedBox(height: AppSpace.xs),
          // One row: the colors, then the sizes as dots of their size.
          Row(
            children: [
              for (final (name, color, bgr) in laserSwatches(context))
                Expanded(
                  child: Pressable(
                    semanticLabel: name,
                    selected: bgr == overlayStyle!.laserBgr,
                    pressedScale: 0.88,
                    borderRadius: AppRadius.all(AppRadius.pill),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onColor!(bgr);
                    },
                    child: SizedBox(
                      height: 40,
                      child: Center(
                        child: Container(
                          width: 32,
                          height: 32,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: bgr == overlayStyle!.laserBgr ? p.textPrimary : p.textPrimary.withValues(alpha: 0),
                              width: 2,
                            ),
                          ),
                          child: DecoratedBox(decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                        ),
                      ),
                    ),
                  ),
                ),
              Container(width: 1, height: 24, margin: const EdgeInsets.symmetric(horizontal: AppSpace.xxs), color: p.border),
              for (var size = 1; size <= RemoteCommands.laserSizeLevels; size++)
                Expanded(
                  child: Pressable(
                    semanticLabel: switch (size) {
                      1 => context.l10n.laserSizeSmall,
                      2 => context.l10n.laserSizeMedium,
                      _ => context.l10n.laserSizeLarge,
                    },
                    selected: size == overlayStyle!.laserSize,
                    pressedScale: 0.88,
                    borderRadius: AppRadius.all(AppRadius.pill),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onSize!(size);
                    },
                    child: SizedBox(
                      height: 40,
                      child: Center(
                        child: Container(
                          width: 6.0 + size * 5,
                          height: 6.0 + size * 5,
                          decoration: BoxDecoration(
                            color: size == overlayStyle!.laserSize ? p.textPrimary : p.textSecondary.withValues(alpha: 0.6),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Turns the dot's trail on and off: a check and the word, filled while on.
class _TrailKey extends StatelessWidget {
  const _TrailKey({required this.on, required this.onChanged});

  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = on ? p.textPrimary : p.textSecondary;
    return Pressable(
      semanticLabel: context.l10n.laserTrail,
      selected: on,
      borderRadius: AppRadius.all(AppRadius.pill),
      onTap: () {
        HapticFeedback.lightImpact();
        onChanged(!on);
      },
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: on ? p.surfaceSunken : null,
          borderRadius: AppRadius.all(AppRadius.pill),
          border: Border.all(color: on ? p.textPrimary : p.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(on ? Icons.check_rounded : Icons.gesture_rounded, size: 16, color: color),
            const SizedBox(width: 6),
            Text(context.l10n.laserTrail, style: AppType.labelSmall.copyWith(color: color, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
