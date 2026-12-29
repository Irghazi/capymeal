/// Single source of truth for all bundled CapyMeal visual, video, and audio assets.
abstract final class AssetPaths {
  static const String logo = 'assets/logo/capymeal_logo.jpg';
  static const String splashVideo = 'assets/splash/splashcapymeal.mp4';

  // AudioPlayers AssetSource expects paths relative to the assets/ directory.
  static const String sfxClick = 'audio/sfx_click.mp3';
  static const String sfxChatReply = 'audio/sfx_chat_reply.mp3';
}
