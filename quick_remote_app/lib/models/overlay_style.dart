import 'package:quick_remote_shared/quick_remote_shared.dart';

/// The pen's width and the laser's color and size the user last picked
/// (SET_PEN_WIDTH, SET_LASER_STYLE); the PC's usual until then.
class OverlayStyle {
  static const usualLaserBgr = RemoteCommands.laserBgrDefault;

  int penWidth = RemoteCommands.penWidthDefault;
  int laserBgr = usualLaserBgr;
  int laserSize = RemoteCommands.laserSizeDefault;

  /// The dot leaves a short fading trail (SET_LASER_TRAIL).
  bool laserTrail = false;
}
