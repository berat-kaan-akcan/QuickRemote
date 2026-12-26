import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quick_remote_shared/quick_remote_shared.dart';
import '../../../services/websocket_service.dart';
import '../../../services/presentation_timer_controller.dart';
import '../../../widgets/presentation_timer.dart';
import '../widgets/shared_buttons.dart';
import '../../../models/draw_tool.dart';
import '../../../models/overlay_style.dart';
import '../widgets/tool_popover.dart';
import '../widgets/touchpad_gesture_area.dart';
import '../widgets/draw_tool_bar.dart';
import '../utils/show_info.dart';
import '../../../l10n/app_language.dart';
import '../../../widgets/ui/ui.dart';

class TouchpadView extends StatefulWidget {
  final WebSocketService ws;
  final PresentationTimerController timer;

  /// The ink (BGR) the user last sent to the pen and the highlighter, kept
  /// by the remote while the tabs change.
  final Map<DrawTool, int> inks;
  final void Function(DrawTool tool, int bgr) onInk;

  /// The pen's width and the laser's style last sent, kept by [ws].
  final OverlayStyle overlayStyle;

  const TouchpadView({
    super.key,
    required this.ws,
    required this.timer,
    required this.inks,
    required this.onInk,
    required this.overlayStyle,
  });

  @override
  State<TouchpadView> createState() => _TouchpadViewState();
}

class _TouchpadViewState extends State<TouchpadView> {
  final double _sensitivity = 8.0;
  DrawTool _drawTool = DrawTool.laser;

  /// The tool whose colors (or note) show above the bar; null: none.
  DrawTool? _popoverFor;

  /// What the laser is (from a PC whose overlay draws it).
  LaserStyle _laserStyle = LaserStyle.laser;

  void _send(String command) {
    HapticFeedback.mediumImpact();
    widget.ws.sendCommand(command);
  }

  /// Sends the laser's color and size, one of them changed; the popover
  /// stays open for the other.
  void _sendLaserStyle({int? color, int? size}) {
    final style = widget.overlayStyle;
    setState(() {
      style.laserBgr = color ?? style.laserBgr;
      style.laserSize = size ?? style.laserSize;
    });
    _send(RemoteCommands.laserStyle(style.laserBgr, style.laserSize));
  }

  @override
  Widget build(BuildContext context) {
    final ws = widget.ws;
    final show = ShowInfo.of(ws);
    final connected = ws.isConnected;
    final swatches = {
      for (final (_, color, bgr) in inkSwatches(context)) bgr: color,
    };
    final inks = show.colorsAvailable
        ? {
            for (final MapEntry(key: tool, value: bgr) in widget.inks.entries)
              if (swatches[bgr] != null) tool: swatches[bgr]!,
          }
        : const <DrawTool, Color>{};
    // Without a show the PC's overlay can still draw the laser and the ink;
    // a PC that sends caps says which tools work, the others are faded.
    final available = show.tools;
    final tools = available.isNotEmpty;
    // The picked tool, or the first that works when it does not.
    final drawTool = available.contains(_drawTool) || !tools ? _drawTool : DrawTool.values.firstWhere(available.contains);
    final popoverFor = tools && (_popoverFor == null || available.contains(_popoverFor)) ? _popoverFor : null;
    // Only the PC's overlay has a spotlight and strokes to take back.
    final overlay = show.spotlight || show.zoom;
    final style =
        (_laserStyle == LaserStyle.spotlight && !show.spotlight) || (_laserStyle == LaserStyle.zoom && !show.zoom)
        ? LaserStyle.laser
        : _laserStyle;
    final laserLabel = style == LaserStyle.laser ? null : style.label(context);
    final laserIcon = style == LaserStyle.laser ? null : style.icon;

    return ContentWidth(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.xxs,
          AppSpace.page,
          AppSpace.sm,
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: ShowToggleButton(
                    compact: true,
                    running: show.endsShow,
                    // START puts a PDF viewer or a browser in full screen.
                    startLabel: show.startsFullScreen ? context.l10n.actionFullScreen : context.l10n.actionStart,
                    startIcon: show.startsFullScreen ? Icons.fullscreen_rounded : Icons.play_arrow_rounded,
                    endIcon: show.exitsFullScreen ? Icons.fullscreen_exit_rounded : Icons.stop_rounded,
                    endLabel: show.exitsFullScreen
                        ? context.l10n.actionExitFullScreen
                        : context.l10n.actionEnd,
                    onTap: !connected
                        ? null
                        : () {
                            HapticFeedback.heavyImpact();
                            _send(show.startOrEnd);
                          },
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                PresentationTimer(controller: widget.timer, tall: true),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            Expanded(
              child: TouchpadGestureArea(
                sensitivity: _sensitivity,
                drawTool: drawTool,
                inks: inks,
                enabled: tools,
                // Without a laser every touch draws.
                tapTool: !tools || available.contains(DrawTool.laser) ? DrawTool.laser : drawTool,
                laserCommand: style.command,
                laserLabel: laserLabel,
                laserIcon: laserIcon,
                onSendCommand: (cmd) => widget.ws.sendCommand(cmd),
                onSendTouchOrLaser: (type, dx, dy) =>
                    widget.ws.sendTouchOrLaser(type, dx, dy),
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            Reveal(
              child: popoverFor == null
                  ? null
                  : ToolPopover(
                      // The laser is the first of five keys, the pen the
                      // second, the highlighter the third.
                      anchor: switch (popoverFor) {
                        DrawTool.laser => 0.1,
                        DrawTool.pen => 0.3,
                        _ => 0.5,
                      },
                      child: popoverFor == DrawTool.laser
                          ? LaserStylePicker(
                              style: style,
                              spotlight: show.spotlight,
                              zoom: show.zoom,
                              overlayStyle: show.laserStyle ? widget.overlayStyle : null,
                              onColor: (bgr) => _sendLaserStyle(color: bgr),
                              onSize: (size) => _sendLaserStyle(size: size),
                              onTrail: show.laserTrail
                                  ? (on) {
                                      _send(RemoteCommands.laserTrail(on));
                                      setState(() => widget.overlayStyle.laserTrail = on);
                                    }
                                  : null,
                              onPicked: (value) => setState(() {
                                _laserStyle = value;
                                _popoverFor = null;
                              }),
                              onClose: () => setState(() => _popoverFor = null),
                            )
                          : show.colorsAvailable
                          ? InkPicker(
                              tool: popoverFor,
                              selected: widget.inks[popoverFor],
                              width: widget.overlayStyle.penWidth,
                              onWidth: popoverFor == DrawTool.pen && show.penWidth
                                  ? (level) {
                                      _send(RemoteCommands.penWidth(level));
                                      setState(() => widget.overlayStyle.penWidth = level);
                                    }
                                  : null,
                              onPicked: (bgr) {
                                // Pen and highlighter keep separate colors.
                                _send(
                                  popoverFor == DrawTool.pen
                                      ? RemoteCommands.penColor(bgr)
                                      : RemoteCommands.highlighterColor(bgr),
                                );
                                widget.onInk(popoverFor, bgr);
                                setState(() => _popoverFor = null);
                              },
                              onClose: () => setState(() => _popoverFor = null),
                            )
                          : const NoColorNote(),
                    ),
            ),
            DrawToolBar(
              activeTool: drawTool,
              inks: inks,
              enabled: tools,
              available: available,
              clearEnabled: show.eraseAll,
              laserHasOptions: overlay,
              laserLabel: laserLabel,
              laserIcon: laserIcon,
              onUndo: show.undo
                  ? () => widget.ws.sendCommand(RemoteCommands.undoInk)
                  : null,
              onToolSelected: (tool) => setState(() {
                _drawTool = tool;
                _popoverFor = null;
              }),
              onClear: () {
                HapticFeedback.mediumImpact();
                _send(RemoteCommands.eraseAll);
              },
              onColorPickerRequested: (tool) => setState(
                () => _popoverFor = _popoverFor == tool ? null : tool,
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            SlideNavRow(
              prevLabel: context.l10n.actionPrev,
              nextLabel: context.l10n.actionNext,
              onPrev: !connected ? null : () => _send(RemoteCommands.prev),
              onNext: !connected ? null : () => _send(RemoteCommands.next),
            ),
          ],
        ),
      ),
    );
  }
}
