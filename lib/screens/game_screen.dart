import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;
import 'dart:async';
import '../models/game_objects.dart';
import '../constants.dart';

class GameScreen extends StatefulWidget {
  final int mode;
  const GameScreen({super.key, required this.mode});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with SingleTickerProviderStateMixin {
  // Core
  late Player player;
  late AnimationController _gameLoop;
  Timer? _spawnTimer;
  Timer? _comboTimer;
  
  // State
  int score = 0;
  int highScore = 0;
  int combo = 0;
  int maxCombo = 0;
  int eliminations = 0;
  double gameTime = 0;
  double difficulty = 1.0;
  bool isPaused = false;
  bool isGameOver = false;
  bool showTutorial = true;
  
  // Collections
  final List<Shuriken> shurikens = [];
  final List<Enemy> enemies = [];
  final List<Upgrade> upgrades = [];
  final List<Particle> particles = [];
  
  // Effects
  final ScreenEffect screenShake = ScreenEffect();
  final ScreenEffect hitStop = ScreenEffect();
  
  // Input
  Offset? touchPosition;
  double lastFire = 0;
  
  // Upgrades
  bool hasMultiShot = false;
  bool hasCritical = false;
  double upgradeTimer = 0;

  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    
    _gameLoop = AnimationController(
      duration: const Duration(milliseconds: 16),
      vsync: this,
    )..addListener(_update);
    
    // Инициализируем после первого построения
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _initialize();
      }
    });
  }

  void _initialize() {
    if (_isInitialized) return;
    
    final size = MediaQuery.of(context).size;
    
    player = Player(
      position: Offset(size.width / 2, size.height * 0.8),
    );
    
    _gameLoop.repeat();
    _startSpawning();
    
    // Hide tutorial
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted && showTutorial) {
        setState(() => showTutorial = false);
      }
    });
    
    _isInitialized = true;
  }
  
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Если еще не инициализировано, инициализируем здесь
    if (!_isInitialized && mounted) {
      _initialize();
    }
  }
  
  void _update() {
    if (isPaused || isGameOver || !_isInitialized) return;
    
    final dt = 1 / 60;
    gameTime += dt;
    
    // Update player
    player.update(dt, touchPosition);
    
    // Update shurikens
    for (int i = shurikens.length - 1; i >= 0; i--) {
      shurikens[i].update(dt);
      if (!shurikens[i].isActive || !_isInBounds(shurikens[i].position)) {
        shurikens.removeAt(i);
      }
    }
    
    // Update enemies
    for (int i = enemies.length - 1; i >= 0; i--) {
      enemies[i].update(dt, difficulty);
      if (!_isInBounds(enemies[i].position, 100)) {
        enemies.removeAt(i);
        _breakCombo();
      }
    }
    
    // Update upgrades
    for (int i = upgrades.length - 1; i >= 0; i--) {
      upgrades[i].update(dt);
      if (!_isInBounds(upgrades[i].position, 100)) {
        upgrades.removeAt(i);
      }
    }
    
    // Update particles
    for (int i = particles.length - 1; i >= 0; i--) {
      particles[i].update(dt);
      if (!particles[i].isActive) {
        particles.removeAt(i);
      }
    }
    
    // Update effects
    screenShake.update(dt);
    hitStop.update(dt);
    
    // Check collisions
    _checkCollisions();
    
    // Update upgrade timer
    if (hasMultiShot || hasCritical) {
      upgradeTimer -= dt;
      if (upgradeTimer <= 0) {
        _clearUpgrades();
      }
    }
    
    // Update difficulty
    if (gameTime % 10 < dt) {
      difficulty += 0.05;
    }
    
    if (mounted) setState(() {});
  }
  
  void _checkCollisions() {
    // Shuriken vs Enemy
    for (int i = shurikens.length - 1; i >= 0; i--) {
      final shuriken = shurikens[i];
      
      for (int j = enemies.length - 1; j >= 0; j--) {
        final enemy = enemies[j];
        
        final distance = (shuriken.position - enemy.position).distance;
        final collisionDistance = 10.0 + enemy.size / 2;
        
        if (distance < collisionDistance) {
          final damage = shuriken.isCritical ? 2.0 : 1.0;
          enemy.takeDamage(damage);
          
          _createHitEffect(enemy.position, shuriken.isCritical);
          
          if (enemy.isDead) {
            _onEnemyKilled(enemy);
            enemies.removeAt(j);
          }
          
          shurikens.removeAt(i);
          break;
        }
      }
    }
    
    // Player vs Enemy
    for (int i = enemies.length - 1; i >= 0; i--) {
      final enemy = enemies[i];
      
      final distance = (player.position - enemy.position).distance;
      final collisionDistance = 30.0 + enemy.size / 2;
      
      if (distance < collisionDistance) {
        player.health -= enemy.type == 3 ? 30 : 15;
        enemies.removeAt(i);
        
        _createHitEffect(player.position, false);
        screenShake.trigger(5.0);
        _breakCombo();
        
        if (player.health <= 0) {
          player.health = 0;
          _gameOver();
        }
      }
    }
    
    // Player vs Upgrade
    for (int i = upgrades.length - 1; i >= 0; i--) {
      final upgrade = upgrades[i];
      
      final distance = (player.position - upgrade.position).distance;
      final collisionDistance = 30.0 + upgrade.size / 2;
      
      if (distance < collisionDistance) {
        _collectUpgrade(upgrade);
        upgrades.removeAt(i);
      }
    }
  }
  
  void _createHitEffect(Offset position, bool isCritical) {
    final count = isCritical ? 12 : 6;
    final speed = isCritical ? 300.0 : 150.0;
    final color = isCritical ? GameColors.error : GameColors.warning;
    
    for (int i = 0; i < count; i++) {
      final angle = math.Random().nextDouble() * math.pi * 2;
      final velocity = Offset(
        math.cos(angle) * speed,
        math.sin(angle) * speed,
      );
      
      particles.add(Particle(
        position: position,
        velocity: velocity,
        color: color,
        size: math.Random().nextDouble() * 6 + 3,
        maxLife: math.Random().nextDouble() * 0.4 + 0.2,
        rotationSpeed: math.Random().nextDouble() * 0.2 - 0.1,
      ));
    }
    
    if (isCritical) {
      screenShake.trigger(8.0);
      hitStop.trigger(0.1, time: 0.05);
    }
    
    HapticFeedback.mediumImpact();
  }
  
  void _onEnemyKilled(Enemy enemy) {
    eliminations++;
    
    // Score calculation
    int baseScore = (enemy.maxHealth * 10).toInt();
    int comboBonus = combo * 25;
    score += baseScore + comboBonus;
    
    combo++;
    if (combo > maxCombo) maxCombo = combo;
    
    // Combo timer
    _comboTimer?.cancel();
    _comboTimer = Timer(const Duration(seconds: 3), _breakCombo);
    
    // Upgrade chance
    if (math.Random().nextDouble() < 0.15) {
      _spawnUpgrade(enemy.position);
    }
    
    // Update high score
    if (score > highScore) {
      highScore = score;
    }
    
    // Victory check for boss mode
    if (widget.mode == 2 && enemy.type == 3) {
      _victory();
    }
  }
  
  void _throwShuriken(Offset target) {
    if (isGameOver || gameTime - lastFire < 0.15) return;
    
    lastFire = gameTime;
    
    final directions = hasMultiShot 
        ? [-0.15, 0.0, 0.15]
        : [0.0];
    
    for (final angleOffset in directions) {
      final direction = target - player.position;
      final distance = direction.distance;
      if (distance == 0) return;
      final normalized = direction / distance;
      final angle = math.atan2(normalized.dy, normalized.dx) + angleOffset;
      final velocity = Offset(
        math.cos(angle) * 1200.0,
        math.sin(angle) * 1200.0,
      );
      
      final isCritical = hasCritical && math.Random().nextDouble() < 0.2;
      
      shurikens.add(Shuriken(
        position: player.position,
        velocity: velocity,
        isCritical: isCritical,
      ));
    }
    
    _createThrowEffect();
    HapticFeedback.lightImpact();
  }
  
  void _createThrowEffect() {
    for (int i = 0; i < 3; i++) {
      final angle = math.Random().nextDouble() * math.pi * 2;
      final speed = math.Random().nextDouble() * 80 + 40;
      final velocity = Offset(
        math.cos(angle) * speed,
        math.sin(angle) * speed,
      );
      
      particles.add(Particle(
        position: player.position,
        velocity: velocity,
        color: GameColors.white,
        size: math.Random().nextDouble() * 3 + 2,
        maxLife: math.Random().nextDouble() * 0.2 + 0.1,
      ));
    }
  }
  
  void _spawnEnemy() {
    if (isGameOver || enemies.length >= 15) return;
    
    final size = MediaQuery.of(context).size;
    final random = math.Random();
    
    int type;
    if (widget.mode == 2 && enemies.isEmpty) {
      type = 3; // Boss in elite mode
    } else {
      final roll = random.nextDouble();
      if (roll < 0.1 * difficulty) type = 2;
      else if (roll < 0.3 * difficulty) type = 1;
      else type = 0;
    }
    
    final enemy = Enemy(
      position: Offset(
        random.nextDouble() * (size.width - 100) + 50,
        -50,
      ),
      type: type,
    );
    
    setState(() => enemies.add(enemy));
  }
  
  void _spawnUpgrade(Offset position) {
    final random = math.Random();
    final type = random.nextInt(4);
    
    final upgrade = Upgrade(
      position: position,
      type: type,
    );
    
    setState(() => upgrades.add(upgrade));
  }
  
  void _collectUpgrade(Upgrade upgrade) {
    switch (upgrade.type) {
      case 0: // Health
        player.health = math.min(player.health + 25, player.maxHealth);
        break;
      case 1: // Speed
        // Speed boost handled in update
        break;
      case 2: // Multi-shot
        hasMultiShot = true;
        upgradeTimer = 10.0;
        break;
      case 3: // Critical
        hasCritical = true;
        upgradeTimer = 10.0;
        break;
    }
    
    _createCollectEffect(upgrade);
    HapticFeedback.lightImpact();
  }
  
  void _createCollectEffect(Upgrade upgrade) {
    for (int i = 0; i < 8; i++) {
      final angle = math.Random().nextDouble() * math.pi * 2;
      final speed = math.Random().nextDouble() * 120 + 60;
      final velocity = Offset(
        math.cos(angle) * speed,
        math.sin(angle) * speed,
      );
      
      particles.add(Particle(
        position: upgrade.position,
        velocity: velocity,
        color: Color(0xFF00D4AA),
        size: math.Random().nextDouble() * 4 + 2,
        maxLife: math.Random().nextDouble() * 0.3 + 0.2,
      ));
    }
  }
  
  void _clearUpgrades() {
    hasMultiShot = false;
    hasCritical = false;
    upgradeTimer = 0;
  }
  
  void _breakCombo() {
    combo = 0;
    _comboTimer?.cancel();
  }
  
  void _gameOver() {
    isGameOver = true;
    _gameLoop.stop();
    _spawnTimer?.cancel();
    _comboTimer?.cancel();
    HapticFeedback.heavyImpact();
  }
  
  void _victory() {
    isGameOver = true;
    _gameLoop.stop();
    _spawnTimer?.cancel();
    _comboTimer?.cancel();
  }
  
  void _startSpawning() {
    _spawnTimer?.cancel();
    _spawnTimer = Timer.periodic(
      const Duration(milliseconds: 2000),
      (_) => _spawnEnemy(),
    );
  }
  
  bool _isInBounds(Offset position, [double margin = 0]) {
    final size = MediaQuery.of(context).size;
    return position.dx > -margin &&
           position.dx < size.width + margin &&
           position.dy > -margin &&
           position.dy < size.height + margin;
  }
  
  void _restart() {
    final size = MediaQuery.of(context).size;
    
    setState(() {
      player = Player(
        position: Offset(size.width / 2, size.height * 0.8),
      );
      
      score = 0;
      combo = 0;
      maxCombo = 0;
      eliminations = 0;
      gameTime = 0;
      difficulty = 1.0;
      isPaused = false;
      isGameOver = false;
      
      shurikens.clear();
      enemies.clear();
      upgrades.clear();
      particles.clear();
      
      _clearUpgrades();
    });
    
    _gameLoop.repeat();
    _startSpawning();
  }
  
  void _togglePause() {
    setState(() => isPaused = !isPaused);
    
    if (isPaused) {
      _gameLoop.stop();
      _spawnTimer?.cancel();
    } else {
      _gameLoop.repeat();
      _startSpawning();
    }
  }
  
  void _exit() {
    Navigator.pop(context);
  }
  
  @override
  void dispose() {
    _gameLoop.dispose();
    _spawnTimer?.cancel();
    _comboTimer?.cancel();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      // Показываем загрузочный экран пока не инициализировано
      return Scaffold(
        backgroundColor: GameColors.black,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: GameColors.white,
                    width: 2,
                  ),
                ),
                child: const Center(
                  child: SizedBox(
                    width: 30,
                    height: 30,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'INITIALIZING...',
                style: GameTypography.caption,
              ),
            ],
          ),
        ),
      );
    }
    
    final size = MediaQuery.of(context).size;
    final shakeOffset = screenShake.offset;
    
    return Scaffold(
      body: GestureDetector(
        onPanStart: (details) {
          setState(() => touchPosition = details.localPosition);
        },
        onPanUpdate: (details) {
          setState(() => touchPosition = details.localPosition);
        },
        onPanEnd: (_) {
          setState(() => touchPosition = null);
        },
        onTapDown: (details) {
          _throwShuriken(details.localPosition);
        },
        child: Stack(
          children: [
            // Background
            Container(
              decoration: BoxDecoration(
                gradient: GameGradients.background,
              ),
            ),
            
            // Grid
            _buildGrid(size),
            
            // Game Objects
            Transform.translate(
              offset: shakeOffset,
              child: Stack(
                children: [
                  // Player trail
                  ..._buildPlayerTrail(),
                  
                  // Particles
                  ..._buildParticles(),
                  
                  // Upgrades
                  ..._buildUpgrades(),
                  
                  // Enemies
                  ..._buildEnemies(),
                  
                  // Shurikens
                  ..._buildShurikens(),
                  
                  // Player
                  _buildPlayer(),
                ],
              ),
            ),
            
            // UI Overlay
            Positioned.fill(
              child: SafeArea(
                child: Column(
                  children: [
                    // Top Bar
                    _buildTopBar(),
                    
                    const Spacer(),
                    
                    // Bottom Bar
                    _buildBottomBar(),
                  ],
                ),
              ),
            ),
            
            // Tutorial
            if (showTutorial) _buildTutorial(),
            
            // Pause Overlay
            if (isPaused) _buildPauseMenu(),
            
            // Game Over Overlay
            if (isGameOver) _buildGameOverMenu(),
          ],
        ),
      ),
    );
  }
  
  Widget _buildGrid(Size size) {
    return CustomPaint(
      painter: _GridPainter(),
      size: size,
    );
  }
  
  List<Widget> _buildPlayerTrail() {
    return player.trail.asMap().entries.map((entry) {
      final index = entry.key;
      final position = entry.value;
      final opacity = index / player.trail.length * 0.3;
      
      return Positioned(
        left: position.dx - 10,
        top: position.dy - 10,
        child: Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: GameColors.white.withOpacity(opacity),
          ),
        ),
      );
    }).toList();
  }
  
  List<Widget> _buildParticles() {
    return particles.map((particle) {
      return Positioned(
        left: particle.position.dx - particle.size / 2,
        top: particle.position.dy - particle.size / 2,
        child: Opacity(
          opacity: particle.life / particle.maxLife,
          child: Transform.rotate(
            angle: particle.rotation,
            child: Container(
              width: particle.size,
              height: particle.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: particle.color,
              ),
            ),
          ),
        ),
      );
    }).toList();
  }
  
  List<Widget> _buildUpgrades() {
    return upgrades.map((upgrade) {
      final pulse = 1.0 + upgrade.pulse * 0.1;
      
      return Positioned(
        left: upgrade.position.dx - upgrade.size * pulse / 2,
        top: upgrade.position.dy - upgrade.size * pulse / 2,
        child: Transform.rotate(
          angle: upgrade.rotation,
          child: Container(
            width: upgrade.size * pulse,
            height: upgrade.size * pulse,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: GameColors.white,
                width: 2,
              ),
              boxShadow: GameShadows.glow,
            ),
            child: Center(
              child: Icon(
                upgrade.icon,
                color: GameColors.white,
                size: upgrade.size * 0.5,
              ),
            ),
          ),
        ),
      );
    }).toList();
  }
  
  List<Widget> _buildEnemies() {
    return enemies.map((enemy) {
      final healthPercent = enemy.health / enemy.maxHealth;
      
      return Positioned(
        left: enemy.position.dx - enemy.size / 2,
        top: enemy.position.dy - enemy.size / 2,
        child: Transform.rotate(
          angle: enemy.rotation,
          child: Column(
            children: [
              // Health bar
              if (healthPercent < 1)
                Container(
                  width: enemy.size,
                  height: 3,
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: GameColors.gray800,
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: healthPercent,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            GameColors.success,
                            GameColors.warning,
                            GameColors.error,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(1.5),
                      ),
                    ),
                  ),
                ),
              
              // Enemy
              Container(
                width: enemy.size,
                height: enemy.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: enemy.type >= 2 
                      ? GameGradients.enemyElite
                      : GameGradients.enemyNormal,
                  border: Border.all(
                    color: GameColors.white.withOpacity(0.2),
                    width: 1.0,
                  ),
                  boxShadow: GameShadows.medium,
                ),
                child: Center(
                  child: Text(
                    enemy.designation,
                    style: GameTypography.caption.copyWith(
                      fontWeight: FontWeight.w600,
                      color: GameColors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();
  }
  
  List<Widget> _buildShurikens() {
    return shurikens.map((shuriken) {
      // Trail
      final trailWidgets = shuriken.trail.asMap().entries.map((entry) {
        final index = entry.key;
        final position = entry.value;
        final size = 4.0 * (index / shuriken.trail.length);
        final opacity = 0.5 * (index / shuriken.trail.length);
        
        return Positioned(
          left: position.dx - size / 2,
          top: position.dy - size / 2,
          child: Opacity(
            opacity: opacity,
            child: Container(
              width: size,
              height: size,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
              ),
            ),
          ),
        );
      }).toList();
      
      // Shuriken
      final shurikenWidget = Positioned(
        left: shuriken.position.dx - 10,
        top: shuriken.position.dy - 10,
        child: Transform.rotate(
          angle: shuriken.rotation,
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: GameGradients.shuriken,
              border: Border.all(
                color: GameColors.white.withOpacity(0.3),
                width: 1,
              ),
              boxShadow: shuriken.isCritical 
                  ? GameShadows.glow
                  : GameShadows.subtle,
            ),
            child: Center(
              child: Transform.rotate(
                angle: math.pi / 4,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: GameColors.black,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      
      return Stack(children: [...trailWidgets, shurikenWidget]);
    }).toList();
  }
  
  Widget _buildPlayer() {
    return Positioned(
      left: player.position.dx - 30,
      top: player.position.dy - 30,
      child: Transform.rotate(
        angle: player.rotation,
        child: Stack(
          children: [
            // Outer ring
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: GameColors.white,
                  width: 2,
                ),
                boxShadow: GameShadows.glow,
              ),
            ),
            
            // Inner circle
            Container(
              width: 42,
              height: 42,
              margin: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: GameGradients.player,
              ),
              child: Center(
                child: Icon(
                  Icons.person,
                  color: GameColors.black,
                  size: 24,
                ),
              ),
            ),
            
            // Dash effect
            if (player.isDashing)
              Container(
                width: 90,
                height: 90,
                margin: const EdgeInsets.all(-15),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: GameColors.white.withOpacity(0.5),
                    width: 1,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left column
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Score
                Text(
                  GameStrings.score,
                  style: GameTypography.label,
                ),
                const SizedBox(height: 4),
                Text(
                  score.toString(),
                  style: GameTypography.monospace,
                ),
                
                const SizedBox(height: 20),
                
                // Health
                Row(
                  children: [
                    Text(
                      'VIT',
                      style: GameTypography.label,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        height: 3,
                        decoration: BoxDecoration(
                          color: GameColors.gray800,
                          borderRadius: BorderRadius.circular(1.5),
                        ),
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: player.health / player.maxHealth,
                          child: Container(
                            decoration: BoxDecoration(
                              color: GameUtils.getHealthColor(
                                player.health / player.maxHealth,
                              ),
                              borderRadius: BorderRadius.circular(1.5),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${player.health.toInt()}',
                      style: GameTypography.caption,
                    ),
                  ],
                ),
              ],
            ),
          ),
          
          // Right column
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // High score
              Text(
                GameStrings.highScore,
                style: GameTypography.label,
              ),
              const SizedBox(height: 4),
              Text(
                highScore.toString(),
                style: GameTypography.monospace.copyWith(
                  fontSize: 18,
                  color: GameColors.gray300,
                ),
              ),
              
              const SizedBox(height: 20),
              
              // Combo
              if (combo > 0)
                Column(
                  children: [
                    Text(
                      GameStrings.combo,
                      style: GameTypography.label,
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: GameColors.gray800,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: GameColors.white.withOpacity(0.1),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '×',
                            style: GameTypography.h3.copyWith(
                              color: GameColors.warning,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            combo.toString(),
                            style: GameTypography.h3.copyWith(
                              color: GameColors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              
              // Time
              const SizedBox(height: 20),
              Text(
                GameUtils.formatTime(gameTime.toInt()),
                style: GameTypography.body.copyWith(
                  fontFamily: 'SF Mono',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  Widget _buildBottomBar() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          // Pause button
          GestureDetector(
            onTap: _togglePause,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: GameColors.gray800,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: GameColors.white.withOpacity(0.1),
                ),
                boxShadow: GameShadows.subtle,
              ),
              child: Icon(
                isPaused ? Icons.play_arrow : Icons.pause,
                color: GameColors.white,
                size: 24,
              ),
            ),
          ),
          
          const Spacer(),
          
          // Stats
          Row(
            children: [
              _buildStatItem(Icons.person, eliminations.toString()),
              const SizedBox(width: 16),
              _buildStatItem(Icons.timeline, maxCombo.toString()),
              const SizedBox(width: 16),
              _buildStatItem(Icons.speed, difficulty.toStringAsFixed(1)),
            ],
          ),
        ],
      ),
    );
  }
  
  Widget _buildStatItem(IconData icon, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: GameColors.gray800,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: GameColors.white.withOpacity(0.1),
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: GameColors.gray400,
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: GameTypography.body,
          ),
        ],
      ),
    );
  }
  
  Widget _buildTutorial() {
    return Positioned.fill(
      child: Container(
        color: GameColors.overlayDark,
        child: Center(
          child: Container(
            width: 300,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: GameColors.gray800,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: GameColors.white.withOpacity(0.1),
              ),
              boxShadow: GameShadows.medium,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'PROTOCOL',
                  style: GameTypography.h3,
                ),
                const SizedBox(height: 20),
                Text(
                  GameStrings.howToPlay,
                  style: GameTypography.body,
                ),
                const SizedBox(height: 24),
                GestureDetector(
                  onTap: () => setState(() => showTutorial = false),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: GameColors.gray700,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: GameColors.white.withOpacity(0.1),
                      ),
                    ),
                    child: Text(
                      'ACKNOWLEDGE',
                      style: GameTypography.body.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildPauseMenu() {
    return Positioned.fill(
      child: Container(
        color: GameColors.overlayDark,
        child: Center(
          child: Container(
            width: 280,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: GameColors.gray800,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: GameColors.white.withOpacity(0.1),
              ),
              boxShadow: GameShadows.medium,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  GameStrings.paused,
                  style: GameTypography.h3,
                ),
                const SizedBox(height: 30),
                _buildMenuButton(Icons.play_arrow, GameStrings.continue_, _togglePause),
                const SizedBox(height: 12),
                _buildMenuButton(Icons.restart_alt, GameStrings.restart, _restart),
                const SizedBox(height: 12),
                _buildMenuButton(Icons.exit_to_app, GameStrings.exit, _exit),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildGameOverMenu() {
    return Positioned.fill(
      child: Container(
        color: GameColors.overlayDark,
        child: Center(
          child: Container(
            width: 300,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: GameColors.gray800,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: GameColors.white.withOpacity(0.1),
              ),
              boxShadow: GameShadows.medium,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  GameStrings.gameOver,
                  style: GameTypography.h3.copyWith(
                    color: GameColors.error,
                  ),
                ),
                const SizedBox(height: 24),
                
                // Stats
                _buildStatRow(GameStrings.score, score.toString()),
                const SizedBox(height: 8),
                _buildStatRow(GameStrings.highScore, highScore.toString()),
                const SizedBox(height: 8),
                _buildStatRow(GameStrings.kills, eliminations.toString()),
                const SizedBox(height: 8),
                _buildStatRow(GameStrings.combo, '×$maxCombo'),
                const SizedBox(height: 8),
                _buildStatRow(GameStrings.time, GameUtils.formatTime(gameTime.toInt())),
                
                const SizedBox(height: 30),
                
                // Buttons
                _buildMenuButton(Icons.restart_alt, GameStrings.restart, _restart),
                const SizedBox(height: 12),
                _buildMenuButton(Icons.share, 'SHARE', () {}),
                const SizedBox(height: 12),
                _buildMenuButton(Icons.exit_to_app, GameStrings.menu, _exit),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildStatRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GameTypography.caption,
        ),
        Text(
          value,
          style: GameTypography.body.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
  
  Widget _buildMenuButton(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
        decoration: BoxDecoration(
          color: GameColors.gray700,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: GameColors.white.withOpacity(0.1),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: GameColors.white, size: 20),
            const SizedBox(width: 12),
            Text(
              label,
              style: GameTypography.body,
            ),
          ],
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF2D2D2D).withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;
    
    // Vertical lines
    for (double x = 0; x < size.width; x += 50) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        paint,
      );
    }
    
    // Horizontal lines
    for (double y = 0; y < size.height; y += 50) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        paint,
      );
    }
    
    // Center cross
    final centerPaint = Paint()
      ..color = Colors.white.withOpacity(0.2)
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
    
    // Border
    final borderPaint = Paint()
      ..color = Colors.white.withOpacity(0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      borderPaint,
    );
  }
  
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}