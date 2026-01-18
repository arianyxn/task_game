import 'package:flutter/material.dart';

// Modern Dark Minimalist Color Palette
class GameColors {
  // Primary Colors
  static const Color black = Color(0xFF000000);
  static const Color white = Color(0xFFFFFFFF);
  static const Color gray900 = Color(0xFF121212);
  static const Color gray800 = Color(0xFF1E1E1E);
  static const Color gray700 = Color(0xFF2D2D2D);
  static const Color gray600 = Color(0xFF424242);
  static const Color gray500 = Color(0xFF616161);
  static const Color gray400 = Color(0xFF757575);
  static const Color gray300 = Color(0xFF9E9E9E);
  static const Color gray200 = Color(0xFFE0E0E0);
  
  // Metallic Accents
  static const Color chrome = Color(0xFFA8A9AD);
  static const Color steel = Color(0xFFB0B0B0);
  static const Color titanium = Color(0xFF878681);
  static const Color carbon = Color(0xFF333333);
  
  // Status Colors
  static const Color success = Color(0xFF00D4AA);
  static const Color warning = Color(0xFFFFB800);
  static const Color error = Color(0xFFFF3B30);
  static const Color info = Color(0xFF007AFF);
  
  // Transparent Layers
  static const Color overlayDark = Color(0x80000000);
  static const Color overlayLight = Color(0x40FFFFFF);
  static const Color glass = Color(0x20FFFFFF);
}

// Modern Typography
class GameTypography {
  // Headings
  static const TextStyle h1 = TextStyle(
    fontFamily: 'SF Pro Display',
    fontSize: 48,
    fontWeight: FontWeight.w700,
    color: GameColors.white,
    letterSpacing: -1.5,
  );
  
  static const TextStyle h2 = TextStyle(
    fontFamily: 'SF Pro Display',
    fontSize: 36,
    fontWeight: FontWeight.w600,
    color: GameColors.white,
    letterSpacing: -0.5,
  );
  
  static const TextStyle h3 = TextStyle(
    fontFamily: 'SF Pro Display',
    fontSize: 24,
    fontWeight: FontWeight.w500,
    color: GameColors.white,
    letterSpacing: 0,
  );
  
  // Body
  static const TextStyle bodyLarge = TextStyle(
    fontFamily: 'SF Pro Text',
    fontSize: 17,
    fontWeight: FontWeight.w400,
    color: GameColors.white,
    letterSpacing: 0.5,
  );
  
  static const TextStyle body = TextStyle(
    fontFamily: 'SF Pro Text',
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: GameColors.gray200,
    letterSpacing: 0.25,
  );
  
  static const TextStyle caption = TextStyle(
    fontFamily: 'SF Pro Text',
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: GameColors.gray400,
    letterSpacing: 0.4,
  );
  
  // Monospace for scores
  static const TextStyle monospace = TextStyle(
    fontFamily: 'SF Mono',
    fontSize: 24,
    fontWeight: FontWeight.w500,
    color: GameColors.white,
    letterSpacing: 2,
  );
  
  // Special
  static const TextStyle label = TextStyle(
    fontFamily: 'SF Pro Display',
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: GameColors.gray400,
    letterSpacing: 1.5,
  );
}

// Game Configuration
class GameConfig {
  // Player
  static const double playerSize = 60.0;
  static const double playerSpeed = 500.0;
  static const int playerMaxHealth = 100;
  
  // Shuriken
  static const double shurikenSize = 20.0;
  static const double shurikenSpeed = 1200.0;
  static const double fireRate = 0.15;
  static const int maxShurikens = 20;
  
  // Enemies
  static const int maxEnemies = 15;
  static const double spawnInterval = 2.0;
  static const double difficultyIncrease = 0.05;
  
  // Physics
  static const double gravity = 0.0;
  static const double friction = 0.97;
  
  // Visual
  static const double borderWidth = 1.0;
  static const double cornerRadius = 12.0;
  static const double blurRadius = 20.0;
}

// Game Strings
class GameStrings {
  static const String gameTitle = 'KAGE';
  static const String gameSubtitle = 'SHINOBI';
  
  static const String play = 'PLAY';
  static const String continue_ = 'CONTINUE';
  static const String restart = 'RESTART';
  static const String menu = 'MENU';
  static const String settings = 'SETTINGS';
  static const String exit = 'EXIT';
  
  static const String gameOver = 'MISSION TERMINATED';
  static const String victory = 'TARGET ELIMINATED';
  static const String paused = 'PAUSED';
  
  static const String score = 'SCORE';
  static const String highScore = 'RECORD';
  static const String combo = 'COMBO';
  static const String kills = 'ELIMINATIONS';
  static const String time = 'TIME';
  
  static const String classic = 'CLASSIC';
  static const String endless = 'SURVIVAL';
  static const String boss = 'ELITE';
  
  static const String howToPlay = '''
• TOUCH AND DRAG TO MOVE
• TAP TO THROW SHURIKEN
• AVOID ENEMY CONTACT
• CHAIN ELIMINATIONS
• COLLECT UPGRADES''';
}

// Gradients
class GameGradients {
  static LinearGradient get background => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          GameColors.black,
          GameColors.gray900,
        ],
      );
  
  static LinearGradient get glass => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          GameColors.glass,
          GameColors.overlayDark.withOpacity(0.1),
        ],
      );
  
  static LinearGradient get player => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          GameColors.white,
          GameColors.gray300,
        ],
      );
  
  static LinearGradient get shuriken => const LinearGradient(
        colors: [
          GameColors.white,
          GameColors.chrome,
        ],
      );
  
  static LinearGradient get enemyNormal => const LinearGradient(
        colors: [
          GameColors.gray600,
          GameColors.gray700,
        ],
      );
  
  static LinearGradient get enemyElite => const LinearGradient(
        colors: [
          GameColors.titanium,
          GameColors.steel,
        ],
  );
}

// Shadows
class GameShadows {
  static List<BoxShadow> get subtle => [
        BoxShadow(
          color: GameColors.black.withOpacity(0.5),
          blurRadius: 4,
          offset: const Offset(0, 2),
        ),
      ];
  
  static List<BoxShadow> get medium => [
        BoxShadow(
          color: GameColors.black.withOpacity(0.3),
          blurRadius: 8,
          offset: const Offset(0, 4),
        ),
        BoxShadow(
          color: GameColors.black.withOpacity(0.2),
          blurRadius: 16,
          offset: const Offset(0, 8),
        ),
      ];
  
  static List<BoxShadow> get intense => [
        BoxShadow(
          color: GameColors.black.withOpacity(0.4),
          blurRadius: 12,
          offset: const Offset(0, 6),
        ),
        BoxShadow(
          color: GameColors.black.withOpacity(0.3),
          blurRadius: 24,
          offset: const Offset(0, 12),
        ),
      ];
  
  static List<BoxShadow> get glow => [
        BoxShadow(
          color: GameColors.white,
          blurRadius: 2,
          spreadRadius: 0,
          offset: Offset.zero,
        ),
        BoxShadow(
          color: GameColors.white.withOpacity(0.5),
          blurRadius: 8,
          spreadRadius: 0,
          offset: Offset.zero,
        ),
      ];
}

// Animations
class GameAnimations {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration medium = Duration(milliseconds: 300);
  static const Duration slow = Duration(milliseconds: 500);
  
  static const Curve swift = Curves.fastOutSlowIn;
  static const Curve bounce = Curves.elasticOut;
}

// Utils
class GameUtils {
  static String formatNumber(int number) {
    if (number < 1000) return number.toString();
    final double thousands = number / 1000;
    return '${thousands.toStringAsFixed(thousands.truncateToDouble() == thousands ? 0 : 1)}K';
  }
  
  static String formatTime(int seconds) {
    final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$minutes:$secs';
  }
  
  static Color getHealthColor(double percent) {
    if (percent > 0.7) return GameColors.success;
    if (percent > 0.3) return GameColors.warning;
    return GameColors.error;
  }
}