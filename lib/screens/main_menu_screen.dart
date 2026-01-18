import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'game_screen.dart';
import '../constants.dart';

class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({super.key});

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> 
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _slideAnimation;
  int selectedMode = 0;
  
  final List<GameMode> modes = [
    GameMode(
      title: 'CLASSIC',
      description: 'Standard elimination protocol',
      icon: Icons.circle,
      accent: GameColors.gray300,
    ),
    GameMode(
      title: 'SURVIVAL',
      description: 'Endurance test sequence',
      icon: Icons.timer,
      accent: GameColors.titanium,
    ),
    GameMode(
      title: 'ELITE',
      description: 'High-value target elimination',
      icon: Icons.security,
      accent: GameColors.steel,
    ),
  ];

  @override
  void initState() {
    super.initState();
    
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
      ),
    );
    
    _slideAnimation = Tween<double>(begin: 50.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.3, 1.0, curve: Curves.easeOut),
      ),
    );
    
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    
    return Scaffold(
      body: Stack(
        children: [
          // Background
          Container(
            decoration: BoxDecoration(
              gradient: GameGradients.background,
            ),
          ),
          
          // Grid
          CustomPaint(
            painter: _MenuGridPainter(),
            size: size,
          ),
          
          // Content
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const SizedBox(height: 40),
                  
                  // Title
                  AnimatedBuilder(
                    animation: _animationController,
                    builder: (context, child) {
                      return Opacity(
                        opacity: _fadeAnimation.value,
                        child: Column(
                          children: [
                            Text(
                              GameStrings.gameTitle,
                              style: GameTypography.h1.copyWith(
                                fontSize: 64,
                                letterSpacing: 10,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              GameStrings.gameSubtitle,
                              style: GameTypography.caption.copyWith(
                                letterSpacing: 5,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  
                  const SizedBox(height: 60),
                  
                  // Mode Selector
                  AnimatedBuilder(
                    animation: _animationController,
                    builder: (context, child) {
                      return Transform.translate(
                        offset: Offset(0, _slideAnimation.value),
                        child: SizedBox(
                          height: 300,
                          child: PageView.builder(
                            controller: PageController(viewportFraction: 0.85),
                            itemCount: modes.length,
                            onPageChanged: (index) {
                              setState(() => selectedMode = index);
                            },
                            itemBuilder: (context, index) {
                              final mode = modes[index];
                              final isSelected = index == selectedMode;
                              
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 20,
                                ),
                                child: GestureDetector(
                                  onTap: () => setState(() => selectedMode = index),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 300),
                                    decoration: BoxDecoration(
                                      color: GameColors.gray800,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isSelected 
                                            ? mode.accent 
                                            : GameColors.gray600,
                                        width: isSelected ? 2 : 1,
                                      ),
                                      boxShadow: isSelected 
                                          ? GameShadows.medium
                                          : GameShadows.subtle,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(30),
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            mode.icon,
                                            size: 60,
                                            color: mode.accent,
                                          ),
                                          const SizedBox(height: 24),
                                          Text(
                                            mode.title,
                                            style: GameTypography.h3.copyWith(
                                              color: mode.accent,
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            mode.description,
                                            style: GameTypography.body,
                                            textAlign: TextAlign.center,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Mode Indicators
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(modes.length, (index) {
                      final isSelected = index == selectedMode;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: isSelected ? 24 : 8,
                        height: 2,
                        decoration: BoxDecoration(
                          color: isSelected 
                              ? modes[index].accent 
                              : GameColors.gray600,
                        ),
                      );
                    }),
                  ),
                  
                  const Spacer(),
                  
                  // Play Button
                  AnimatedBuilder(
                    animation: _animationController,
                    builder: (context, child) {
                      return Transform.translate(
                        offset: Offset(0, _slideAnimation.value),
                        child: GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => GameScreen(
                                  mode: selectedMode,
                                ),
                              ),
                            );
                          },
                          child: Container(
                            width: 200,
                            height: 60,
                            decoration: BoxDecoration(
                              color: GameColors.gray800,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: modes[selectedMode].accent,
                                width: 2,
                              ),
                              boxShadow: GameShadows.medium,
                            ),
                            child: Center(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.play_arrow,
                                    color: modes[selectedMode].accent,
                                    size: 24,
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    GameStrings.play,
                                    style: GameTypography.h3.copyWith(
                                      color: modes[selectedMode].accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Bottom Buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildMenuButton(
                        Icons.leaderboard,
                        'STATS',
                        () {},
                      ),
                      const SizedBox(width: 20),
                      _buildMenuButton(
                        Icons.settings,
                        GameStrings.settings,
                        () {
                          // Navigator.push(
                          //   context,
                          //   MaterialPageRoute(
                          //     builder: (context) => const SettingsScreen(),
                          //   ),
                          // );
                        },
                      ),
                      const SizedBox(width: 20),
                      _buildMenuButton(
                        Icons.info,
                        'ABOUT',
                        _showAbout,
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildMenuButton(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: GameColors.gray800,
              shape: BoxShape.circle,
              border: Border.all(
                color: GameColors.gray600,
              ),
            ),
            child: Icon(
              icon,
              color: GameColors.gray300,
              size: 24,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: GameTypography.caption,
          ),
        ],
      ),
    );
  }
  
  void _showAbout() {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: 300,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: GameColors.gray800,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: GameColors.gray600,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: GameGradients.player,
                ),
                child: const Icon(
                  Icons.security,
                  color: GameColors.black,
                  size: 40,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'KAGE PROTOCOL',
                style: GameTypography.h3,
              ),
              const SizedBox(height: 12),
              Text(
                'A minimalist shinobi simulation. '
                'Execute precise eliminations with tactical awareness.',
                style: GameTypography.body,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Text(
                'v1.0.0',
                style: GameTypography.caption,
              ),
              const SizedBox(height: 24),
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: GameColors.gray700,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'ACKNOWLEDGE',
                    style: GameTypography.body,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF2D2D2D).withOpacity(0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.3;
    
    // Grid
    for (double x = 0; x < size.width; x += 40) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        paint,
      );
    }
    
    for (double y = 0; y < size.height; y += 40) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        paint,
      );
    }
    
    // Center lines
    final centerPaint = Paint()
      ..color = Colors.white.withOpacity(0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    
    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.height),
      centerPaint,
    );
    
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      centerPaint,
    );
  }
  
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class GameMode {
  final String title;
  final String description;
  final IconData icon;
  final Color accent;

  GameMode({
    required this.title,
    required this.description,
    required this.icon,
    required this.accent,
  });
}