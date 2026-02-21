import 'package:audioplayers/audioplayers.dart';

class Sfx {
  static final AudioPlayer _player = AudioPlayer()
    ..setReleaseMode(ReleaseMode.stop);

  static Future<void> play(
      String asset, {
        double volume = 0.25,
      }) async {
    try {
      await _player.stop();
      await _player.play(
        AssetSource(asset),
        volume: volume,
      );
    } catch (_) {}
  }

  // Shortcuts
  static void send() => play('sfx/send.wav', volume: 0.22);
  static void receive() => play('sfx/receive.wav', volume: 0.22);
  static void success() => play('sfx/success.wav', volume: 0.28);
  static void error() => play('sfx/error.wav', volume: 0.30);
  static void pop() => play('sfx/pop.wav', volume: 0.30);
  static void report() => play('sfx/pop.wav', volume: 0.30);
  static void beeps() => play('sfx/pop.wav', volume: 0.30);
}
