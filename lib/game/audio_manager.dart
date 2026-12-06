import 'package:flutter/services.dart';

class AudioManager {
  static bool muted = true;

  static void hit(double speed) {
    if (muted) return;
    HapticFeedback.lightImpact();
  }

  static void wall() {
    if (muted) return;
    HapticFeedback.selectionClick();
  }

  static void goal() {
    if (muted) return;
    HapticFeedback.heavyImpact();
  }

  static void victory() {
    if (muted) return;
    HapticFeedback.heavyImpact();
  }

  static void toggleMute() {
    muted = !muted;
  }
}
