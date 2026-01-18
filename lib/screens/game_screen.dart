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
  Timer? _waveTimer;
  Timer? _waveStartTimer;
  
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
  bool _showWaveStart = false;
  bool _hasWon = false;
  
  // Survival Mode - ТОЛЬКО 3 ВОЛНЫ
  int wave = 1;
  int totalWaves = 3;
  int enemiesInWave = 5;
  int enemiesKilledInWave = 0;
  int enemiesSpawnedInWave = 0;
  bool isBetweenWaves = false;
  int waveBonus = 0;
  double waveSpawnTimer = 0;
  final double waveSpawnInterval = 1.0;
  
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
    
    _loadHighScore();
    
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted && showTutorial) {
        setState(() => showTutorial = false);
      }
    });
    
    _isInitialized = true;
  }
  
  void _loadHighScore() {
    highScore = 0;
  }
  
  void _saveHighScore() {
    if (score > highScore) {
      highScore = score;
    }
  }
  
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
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
        if (widget.mode == 1) {
          _onEnemyEscaped();
        }
      }
    }
    
    // SURVIVAL MODE - спавн врагов
    if (widget.mode == 1 && !isBetweenWaves && !_showWaveStart) {
      waveSpawnTimer += dt;
      
      if (waveSpawnTimer >= waveSpawnInterval && 
          enemiesSpawnedInWave < enemiesInWave &&
          enemies.length < 8) {
        
        waveSpawnTimer = 0;
        _spawnEnemyForWave();
        enemiesSpawnedInWave++;
        
        if (enemiesSpawnedInWave >= enemiesInWave) {
          Future.delayed(const Duration(seconds: 1), () {
            _checkWaveCompletion();
          });
        }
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
    if (widget.mode != 1 && gameTime % 10 < dt) {
      difficulty += 0.05;
    }
    
    if (mounted) setState(() {});
  }
  
  void _checkWaveCompletion() {
    if (widget.mode == 1 && 
        !isBetweenWaves && 
        !_showWaveStart && 
        enemiesSpawnedInWave >= enemiesInWave && 
        enemies.isEmpty) {
      
      if (wave >= totalWaves) {
        _victory();
      } else {
        _completeWave();
      }
      
    } else if (widget.mode == 1 && 
               !isBetweenWaves && 
               !_showWaveStart && 
               enemiesSpawnedInWave >= enemiesInWave) {
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) _checkWaveCompletion();
      });
    }
  }
  
  void _checkCollisions() {
    // Shuriken vs Enemy
    for (int i = shurikens.length - 1; i >= 0; i--) {
      final shuriken = shurikens[i];
      
      for (int j = enemies.length - 1; j >= 0; j--) {
        final enemy = enemies[j];
        
        final distance = (shuriken.position - enemy.position).distance;
        final collisionDistance = 15.0;
        
        if (distance < collisionDistance) {
          final damage = shuriken.isCritical ? 25.0 : 15.0;
          enemy.takeDamage(damage);
          
          _createHitEffect(enemy.position, shuriken.isCritical);
          
          if (enemy.isDead) {
            _onEnemyKilled(enemy, shuriken.isCritical);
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
  
  void _onEnemyKilled(Enemy enemy, bool wasCritical) {
    eliminations++;
    
    if (widget.mode == 1) {
      enemiesKilledInWave++;
    }
    
    int basePoints;
    switch (enemy.type) {
      case 0: basePoints = 100; break;
      case 1: basePoints = 150; break;
      case 2: basePoints = 250; break;
      case 3: basePoints = 500; break;
      default: basePoints = 100;
    }
    
    double comboMultiplier = 1.0 + (combo * 0.1);
    double criticalMultiplier = wasCritical ? 1.5 : 1.0;
    double waveMultiplier = widget.mode == 1 ? (1.0 + (wave - 1) * 0.2) : 1.0;
    
    int pointsEarned = (basePoints * comboMultiplier * criticalMultiplier * waveMultiplier).round();
    
    setState(() {
      score += pointsEarned;
    });
    
    combo++;
    if (combo > maxCombo) {
      setState(() {
        maxCombo = combo;
      });
    }
    
    _createPointsEffect(enemy.position, pointsEarned);
    
    _comboTimer?.cancel();
    _comboTimer = Timer(const Duration(seconds: 3), _breakCombo);
    
    if (math.Random().nextDouble() < 0.15) {
      _spawnUpgrade(enemy.position);
    }
    
    if (score > highScore) {
      setState(() {
        highScore = score;
      });
      _saveHighScore();
    }
    
    if (widget.mode == 2 && enemy.type == 3) {
      _victory();
    }
  }
  
  void _onEnemyEscaped() {
    if (widget.mode == 1) {
      setState(() {
        player.health -= 10;
      });
      if (player.health <= 0) {
        player.health = 0;
        _gameOver();
      }
    }
  }
  
  void _completeWave() {
    setState(() {
      isBetweenWaves = true;
      waveBonus = wave * 200;
      score += waveBonus;
    });
    
    enemies.clear();
    
    _waveTimer?.cancel();
    _waveTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          isBetweenWaves = false;
          waveBonus = 0;
          wave++;
          
          switch (wave) {
            case 2:
              enemiesInWave = 8;
              difficulty = 1.3;
              break;
            case 3:
              enemiesInWave = 12;
              difficulty = 1.6;
              break;
          }
          
          enemiesKilledInWave = 0;
          enemiesSpawnedInWave = 0;
          waveSpawnTimer = 0;
          
          player.health = math.min(player.health + 20, player.maxHealth);
        });
        _startNextWave();
      }
    });
  }
  
  void _showWaveStartAnimation() {
    setState(() {
      _showWaveStart = true;
    });
    
    _waveStartTimer?.cancel();
    _waveStartTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _showWaveStart = false;
        });
      }
    });
  }
  
  void _startNextWave() {
    _showWaveStartAnimation();
    
    Future.delayed(const Duration(milliseconds: 500), () {
      if (!mounted || isGameOver || isPaused) return;
      
      waveSpawnTimer = 0;
      enemiesSpawnedInWave = 0;
      enemiesKilledInWave = 0;
    });
  }
  
  void _spawnEnemyForWave() {
    if (!mounted || isGameOver || isPaused) return;
    
    final size = MediaQuery.of(context).size;
    final random = math.Random();
    
    int type;
    
    double scoutProb = 0.7;
    double hunterProb = 0.2;
    double titanProb = 0.1;
    
    switch (wave) {
      case 1:
        scoutProb = 0.8;
        hunterProb = 0.2;
        titanProb = 0.0;
        break;
      case 2:
        scoutProb = 0.6;
        hunterProb = 0.3;
        titanProb = 0.1;
        break;
      case 3:
        scoutProb = 0.4;
        hunterProb = 0.4;
        titanProb = 0.2;
        break;
    }
    
    final roll = random.nextDouble();
    
    if (roll < titanProb) {
      type = 2;
    } else if (roll < titanProb + hunterProb) {
      type = 1;
    } else {
      type = 0;
    }
    
    final enemy = Enemy(
      position: Offset(
        random.nextDouble() * (size.width - 100) + 50,
        -50 - random.nextDouble() * 50,
      ),
      type: type,
    );
    
    if (mounted) {
      setState(() => enemies.add(enemy));
    }
  }
  
  void _createPointsEffect(Offset position, int points) {
    final velocity = Offset(
      0,
      -100 + math.Random().nextDouble() * 40 - 20,
    );
    
    final particle = Particle(
      position: position,
      velocity: velocity,
      color: _getPointsColor(points),
      size: 20.0,
      maxLife: 1.5,
    );
    
    particles.add(particle);
  }
  
  Color _getPointsColor(int points) {
    if (points >= 500) return GameColors.warning;
    if (points >= 300) return GameColors.info;
    if (points >= 150) return GameColors.success;
    return GameColors.gray300;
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
  
  void _breakCombo() {
    setState(() {
      combo = 0;
    });
    _comboTimer?.cancel();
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
    if (isGameOver || (widget.mode != 1 && enemies.length >= 15)) return;
    
    final size = MediaQuery.of(context).size;
    final random = math.Random();
    
    int type;
    
    switch (widget.mode) {
      case 0:
        final roll = random.nextDouble();
        if (roll < 0.1 * difficulty) type = 2;
        else if (roll < 0.3 * difficulty) type = 1;
        else type = 0;
        break;
        
      case 1:
        return;
        
      case 2:
        if (enemies.isEmpty) {
          type = 3;
        } else {
          final roll = random.nextDouble();
          if (roll < 0.15) type = 2;
          else if (roll < 0.4) type = 1;
          else type = 0;
        }
        break;
        
      default:
        type = 0;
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
      case 0:
        player.health = math.min(player.health + 30, player.maxHealth);
        break;
      case 1:
        player.maxHealth += 10;
        player.health = math.min(player.health + 10, player.maxHealth);
        break;
      case 2:
        hasMultiShot = true;
        upgradeTimer = 15.0;
        break;
      case 3:
        hasCritical = true;
        upgradeTimer = 15.0;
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
        color: GameColors.success,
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
  
  void _gameOver() {
    setState(() {
      isGameOver = true;
      _hasWon = false;
    });
    
    _gameLoop.stop();
    _spawnTimer?.cancel();
    _comboTimer?.cancel();
    _waveTimer?.cancel();
    _waveStartTimer?.cancel();
    
    _saveHighScore();
    
    HapticFeedback.heavyImpact();
  }
  
  void _victory() {
    setState(() {
      isGameOver = true;
      _hasWon = true;
      
      if (widget.mode == 1) {
        score += wave * 500;
      } else if (widget.mode == 2) {
        score += 1000;
      } else {
        score += (gameTime * 10).toInt();
      }
    });
    
    _gameLoop.stop();
    _spawnTimer?.cancel();
    _comboTimer?.cancel();
    _waveTimer?.cancel();
    _waveStartTimer?.cancel();
    
    _saveHighScore();
    
    HapticFeedback.heavyImpact();
  }
  
  void _startSpawning() {
    _spawnTimer?.cancel();
    _waveTimer?.cancel();
    _waveStartTimer?.cancel();
    
    switch (widget.mode) {
      case 0:
        _spawnTimer = Timer.periodic(
          Duration(milliseconds: (2000 / difficulty).round().clamp(800, 2000)),
          (_) {
            if (!isGameOver && !isPaused && mounted) {
              _spawnEnemy();
            }
          },
        );
        break;
        
      case 1:
        enemies.clear();
        enemiesKilledInWave = 0;
        enemiesSpawnedInWave = 0;
        waveSpawnTimer = 0;
        isBetweenWaves = false;
        _startNextWave();
        break;
        
      case 2:
        _spawnTimer = Timer.periodic(
          Duration(milliseconds: (1500 / difficulty).round().clamp(600, 1500)),
          (_) {
            if (!isGameOver && !isPaused && mounted) {
              _spawnEnemy();
            }
          },
        );
        break;
    }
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
    
    _gameLoop.stop();
    _spawnTimer?.cancel();
    _comboTimer?.cancel();
    _waveTimer?.cancel();
    _waveStartTimer?.cancel();
    
    setState(() {
      player = Player(
        position: Offset(size.width / 2, size.height * 0.8),
        health: 100,
        maxHealth: 100,
      );
      
      score = 0;
      combo = 0;
      maxCombo = 0;
      eliminations = 0;
      gameTime = 0;
      difficulty = 1.0;
      isPaused = false;
      isGameOver = false;
      _hasWon = false;
      
      wave = 1;
      enemiesInWave = 5;
      enemiesKilledInWave = 0;
      enemiesSpawnedInWave = 0;
      waveSpawnTimer = 0;
      isBetweenWaves = false;
      waveBonus = 0;
      _showWaveStart = false;
      
      shurikens.clear();
      enemies.clear();
      upgrades.clear();
      particles.clear();
      
      hasMultiShot = false;
      hasCritical = false;
      upgradeTimer = 0;
      
      touchPosition = null;
      lastFire = 0;
    });
    
    Future.delayed(Duration.zero, () {
      _gameLoop.repeat();
      _startSpawning();
    });
  }
  
  void _togglePause() {
    setState(() => isPaused = !isPaused);
    
    if (isPaused) {
      _gameLoop.stop();
      _spawnTimer?.cancel();
      _waveTimer?.cancel();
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
    _waveTimer?.cancel();
    _waveStartTimer?.cancel();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return _buildLoadingScreen();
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
            // Анимированный фон
            _buildAnimatedBackground(size),
            
            // Сетка
            _buildGrid(size),
            
            // Звездное поле
            _buildStarfield(),
            
            // Игровые объекты
            Transform.translate(
              offset: shakeOffset,
              child: Stack(
                children: [
                  ..._buildParticles(),
                  ..._buildUpgrades(),
                  ..._buildEnemies(),
                  ..._buildShurikens(),
                  ..._buildPlayerTrail(),
                  _buildPlayer(),
                ],
              ),
            ),
            
            // Анимация начала волны
            _buildWaveStartAnimation(),
            
            // Интерфейс
            Positioned.fill(
              child: SafeArea(
                child: Column(
                  children: [
                    _buildTopBar(),
                    const Spacer(),
                    _buildBottomBar(),
                  ],
                ),
              ),
            ),
            
            // Меню и всплывающие окна
            if (showTutorial) _buildTutorial(),
            if (isPaused) _buildPauseMenu(),
            if (isGameOver) _buildGameOverMenu(),
          ],
        ),
      ),
    );
  }
  
  Widget _buildLoadingScreen() {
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
                  color: GameColors.gray300,
                  width: 2,
                ),
              ),
              child: Center(
                child: SizedBox(
                  width: 30,
                  height: 30,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: GameColors.gray300,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'INITIALIZING PROTOCOL',
              style: GameTypography.caption.copyWith(
                color: GameColors.gray400,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildAnimatedBackground(Size size) {
    return Container(
      decoration: BoxDecoration(
        gradient: GameGradients.background,
      ),
      child: CustomPaint(
        painter: _AnimatedGridPainter(
          time: DateTime.now().millisecondsSinceEpoch / 1000,
        ),
        size: size,
      ),
    );
  }
  
  Widget _buildGrid(Size size) {
    return CustomPaint(
      painter: _GridPainter(),
      size: size,
    );
  }
  
  Widget _buildStarfield() {
    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
          child: CustomPaint(
            painter: _StarfieldPainter(
              time: DateTime.now().millisecondsSinceEpoch / 1000,
            ),
          ),
        ),
      ),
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
            gradient: RadialGradient(
              colors: [
                GameColors.gray300.withOpacity(opacity),
                GameColors.gray300.withOpacity(opacity * 0.5),
              ],
            ),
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
                gradient: RadialGradient(
                  colors: [
                    particle.color,
                    particle.color.withOpacity(0.5),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: particle.color.withOpacity(0.3),
                    blurRadius: 8,
                    spreadRadius: 2,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }).toList();
  }
  
  List<Widget> _buildUpgrades() {
    return upgrades.map((upgrade) {
      final pulse = 1.0 + upgrade.pulse * 0.2;
      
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
              gradient: RadialGradient(
                colors: [
                  GameColors.success,
                  GameColors.success.withOpacity(0.7),
                ],
              ),
              border: Border.all(
                color: GameColors.gray200,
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
      final colorData = Enemy.data[enemy.type]!;
      final color = colorData['color'] as Color;
      
      return Positioned(
        left: enemy.position.dx - enemy.size / 2,
        top: enemy.position.dy - enemy.size / 2,
        child: Transform.rotate(
          angle: enemy.rotation,
          child: Column(
            children: [
              // Индикатор здоровья
              if (healthPercent < 1)
                Container(
                  width: enemy.size,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: GameColors.gray800,
                    borderRadius: BorderRadius.circular(2),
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
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              
              // Враг
              Container(
                width: enemy.size,
                height: enemy.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      color,
                      color.withOpacity(0.8),
                    ],
                  ),
                  border: Border.all(
                    color: GameColors.gray200.withOpacity(0.3),
                    width: 1.5,
                  ),
                  boxShadow: GameShadows.medium,
                ),
                child: Center(
                  child: Text(
                    enemy.designation,
                    style: GameTypography.body.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: enemy.size * 0.25,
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
      final trailWidgets = shuriken.trail.asMap().entries.map((entry) {
        final index = entry.key;
        final position = entry.value;
        final trailSize = 4.0 * (index / shuriken.trail.length);
        final opacity = 0.5 * (index / shuriken.trail.length);
        
        return Positioned(
          left: position.dx - trailSize / 2,
          top: position.dy - trailSize / 2,
          child: Opacity(
            opacity: opacity,
            child: Container(
              width: trailSize,
              height: trailSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    GameColors.white.withOpacity(opacity),
                    GameColors.gray300.withOpacity(opacity * 0.5),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList();
      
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
                color: GameColors.gray200.withOpacity(0.3),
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
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        GameColors.black,
                        GameColors.gray900,
                      ],
                    ),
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
            // Внешняя аура
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    GameColors.gray300.withOpacity(0.2),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            
            // Основной круг
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: GameGradients.player,
                border: Border.all(
                  color: GameColors.gray200,
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: GameColors.white.withOpacity(0.3),
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
                  BoxShadow(
                    color: GameColors.gray900.withOpacity(0.5),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Center(
                child: Icon(
                  Icons.security,
                  color: GameColors.black,
                  size: 30,
                  shadows: [
                    Shadow(
                      color: GameColors.white.withOpacity(0.5),
                      blurRadius: 10,
                    ),
                  ],
                ),
              ),
            ),
            
            // Эффект даша
            if (player.isDashing)
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: GameColors.gray200.withOpacity(0.3),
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // SCORE
                Text(
                  'SCORE',
                  style: GameTypography.label,
                ),
                const SizedBox(height: 4),
                Text(
                  GameUtils.formatNumber(score),
                  style: GameTypography.monospace.copyWith(
                    fontSize: 28,
                    shadows: [
                      Shadow(
                        color: GameColors.black.withOpacity(0.5),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 20),
                
                // HEALTH
                Row(
                  children: [
                    Text(
                      'VIT',
                      style: GameTypography.label,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: GameColors.gray800,
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: player.health / player.maxHealth,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  GameColors.success,
                                  GameColors.warning,
                                  GameColors.error,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${player.health.toInt()}',
                      style: GameTypography.body.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                
                // WAVE PROGRESS
                if (widget.mode == 1 && !isBetweenWaves && !_showWaveStart)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 16),
                      Text(
                        'WAVE $wave/$totalWaves',
                        style: GameTypography.label,
                      ),
                      const SizedBox(height: 4),
                      Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: GameColors.gray800,
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: enemiesKilledInWave / enemiesInWave,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: wave == 3 
                                    ? [GameColors.error, GameColors.warning]
                                    : [GameColors.info, GameColors.success],
                              ),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$enemiesKilledInWave/$enemiesInWave',
                        style: GameTypography.caption.copyWith(
                          color: wave == 3 ? GameColors.error : GameColors.gray400,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // RECORD
              Text(
                'RECORD',
                style: GameTypography.label,
              ),
              const SizedBox(height: 4),
              Text(
                GameUtils.formatNumber(highScore),
                style: GameTypography.monospace.copyWith(
                  fontSize: 22,
                  color: GameColors.gray300,
                ),
              ),
              
              const SizedBox(height: 20),
              
              // COMBO
              if (combo > 0)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        GameColors.warning.withOpacity(0.8),
                        GameColors.error.withOpacity(0.8),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: GameColors.warning.withOpacity(0.3),
                        blurRadius: 10,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.whatshot,
                        color: GameColors.white,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'COMBO ×$combo',
                        style: GameTypography.body.copyWith(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              
              const SizedBox(height: 20),
              
              // TIME
              Text(
                GameUtils.formatTime(gameTime.toInt()),
                style: GameTypography.monospace.copyWith(
                  fontSize: 16,
                  color: GameColors.gray300,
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
          // PAUSE BUTTON
          GestureDetector(
            onTap: _togglePause,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: GameColors.gray800,
                borderRadius: BorderRadius.circular(GameConfig.cornerRadius),
                border: Border.all(
                  color: GameColors.gray600,
                ),
                boxShadow: GameShadows.subtle,
              ),
              child: Icon(
                isPaused ? Icons.play_arrow : Icons.pause,
                color: GameColors.gray300,
                size: 24,
              ),
            ),
          ),
          
          const Spacer(),
          
          // STATS
          Row(
            children: [
              _buildStatItem(
                Icons.person,
                eliminations.toString(),
                GameColors.gray300,
              ),
              const SizedBox(width: 16),
              _buildStatItem(
                Icons.timeline,
                '×$maxCombo',
                GameColors.warning,
              ),
              const SizedBox(width: 16),
              if (widget.mode == 1)
                _buildStatItem(
                  Icons.waves,
                  'W$wave/$totalWaves',
                  wave == 3 ? GameColors.error : GameColors.info,
                )
              else
                _buildStatItem(
                  Icons.speed,
                  difficulty.toStringAsFixed(1),
                  GameColors.success,
                ),
            ],
          ),
        ],
      ),
    );
  }
  
  Widget _buildStatItem(IconData icon, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: GameColors.gray800,
        borderRadius: BorderRadius.circular(GameConfig.cornerRadius),
        border: Border.all(
          color: GameColors.gray600,
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: color,
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: GameTypography.body.copyWith(
              color: GameColors.white,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildWaveStartAnimation() {
    if (!_showWaveStart) return const SizedBox.shrink();
    
    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
          color: GameColors.overlayDark,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedOpacity(
                  opacity: _showWaveStart ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 500),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 20),
                    decoration: BoxDecoration(
                      color: GameColors.gray800,
                      borderRadius: BorderRadius.circular(GameConfig.cornerRadius),
                      border: Border.all(
                        color: wave == 3 ? GameColors.error : GameColors.gray600,
                        width: 2,
                      ),
                      boxShadow: GameShadows.medium,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'WAVE',
                          style: GameTypography.label.copyWith(
                            fontSize: 28,
                            letterSpacing: 3,
                            color: GameColors.gray300,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$wave/$totalWaves',
                          style: GameTypography.monospace.copyWith(
                            fontSize: 48,
                            color: wave == 3 ? GameColors.error : GameColors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          wave == 3 ? 'FINAL WAVE' : 'PREPARE',
                          style: GameTypography.body.copyWith(
                            fontSize: 18,
                            color: wave == 3 ? GameColors.error : GameColors.gray400,
                            fontWeight: wave == 3 ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Enemies: $enemiesInWave',
                          style: GameTypography.caption.copyWith(
                            fontSize: 16,
                            color: GameColors.gray400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 40),
                SizedBox(
                  width: 200,
                  child: LinearProgressIndicator(
                    backgroundColor: GameColors.gray800,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      wave == 3 ? GameColors.error : GameColors.gray300,
                    ),
                    minHeight: 2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildTutorial() {
    String modeDescription = '';
    switch (widget.mode) {
      case 0: modeDescription = 'CLASSIC: Survive as long as possible'; break;
      case 1: modeDescription = 'SURVIVAL: Complete 3 waves of enemies'; break;
      case 2: modeDescription = 'ELITE: Defeat the boss and survive'; break;
    }
    
    return Positioned.fill(
      child: Container(
        color: GameColors.overlayDark,
        child: Center(
          child: Container(
            width: 300,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: GameColors.gray800,
              borderRadius: BorderRadius.circular(GameConfig.cornerRadius),
              border: Border.all(
                color: GameColors.gray600,
              ),
              boxShadow: GameShadows.medium,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  modeDescription,
                  style: GameTypography.h3.copyWith(
                    fontSize: 18,
                  ),
                  textAlign: TextAlign.center,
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
                      borderRadius: BorderRadius.circular(GameConfig.cornerRadius),
                      border: Border.all(
                        color: GameColors.gray600,
                      ),
                    ),
                    child: Text(
                      GameStrings.continue_,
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
              borderRadius: BorderRadius.circular(GameConfig.cornerRadius),
              border: Border.all(
                color: GameColors.gray600,
              ),
              boxShadow: GameShadows.medium,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.mode == 1 ? 'WAVE $wave/$totalWaves' : 'PAUSED',
                  style: GameTypography.h2.copyWith(
                    fontSize: 24,
                  ),
                ),
                const SizedBox(height: 30),
                _buildMenuButton(Icons.play_arrow, 'CONTINUE', _togglePause),
                const SizedBox(height: 12),
                _buildMenuButton(Icons.restart_alt, 'RESTART', _restart),
                const SizedBox(height: 12),
                _buildMenuButton(Icons.exit_to_app, 'EXIT', _exit),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildGameOverMenu() {
    String gameOverTitle = _hasWon ? 'VICTORY' : 'MISSION TERMINATED';
    String subtitle = _hasWon ? 'Protocol Complete' : 'Reboot Required';
    Color accentColor = _hasWon ? GameColors.success : GameColors.error;
    
    return Positioned.fill(
      child: Container(
        color: GameColors.overlayDark,
        child: Center(
          child: Container(
            width: 300,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: GameColors.gray800,
              borderRadius: BorderRadius.circular(GameConfig.cornerRadius),
              border: Border.all(
                color: accentColor,
                width: 2,
              ),
              boxShadow: GameShadows.medium,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  gameOverTitle,
                  style: GameTypography.h1.copyWith(
                    fontSize: 28,
                    color: accentColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  style: GameTypography.body.copyWith(
                    color: GameColors.gray400,
                  ),
                ),
                const SizedBox(height: 24),
                
                _buildGameOverStat('SCORE', GameUtils.formatNumber(score)),
                const SizedBox(height: 8),
                _buildGameOverStat('RECORD', GameUtils.formatNumber(highScore)),
                const SizedBox(height: 8),
                _buildGameOverStat('ELIMINATIONS', eliminations.toString()),
                const SizedBox(height: 8),
                _buildGameOverStat('MAX COMBO', '×$maxCombo'),
                if (widget.mode == 1)
                  Column(
                    children: [
                      const SizedBox(height: 8),
                      _buildGameOverStat('WAVES', '$wave/$totalWaves'),
                    ],
                  ),
                const SizedBox(height: 8),
                _buildGameOverStat('TIME', GameUtils.formatTime(gameTime.toInt())),
                
                const SizedBox(height: 30),
                
                _buildGameOverButton(Icons.restart_alt, 'RESTART', _restart, accentColor),
                const SizedBox(height: 12),
                _buildGameOverButton(Icons.share, 'SHARE', () {}, GameColors.info),
                const SizedBox(height: 12),
                _buildGameOverButton(Icons.exit_to_app, 'MENU', _exit, GameColors.gray300),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildGameOverStat(String label, String value) {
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
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
  
  Widget _buildGameOverButton(IconData icon, String label, VoidCallback onTap, Color color) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
        decoration: BoxDecoration(
          color: GameColors.gray800,
          borderRadius: BorderRadius.circular(GameConfig.cornerRadius),
          border: Border.all(
            color: GameColors.gray600,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 12),
            Text(
              label,
              style: GameTypography.body.copyWith(
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildMenuButton(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
        decoration: BoxDecoration(
          color: GameColors.gray700,
          borderRadius: BorderRadius.circular(GameConfig.cornerRadius),
          border: Border.all(
            color: GameColors.gray600,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: GameColors.gray300, size: 20),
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
      ..color = GameColors.gray700.withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;
    
    // Вертикальные линии
    for (double x = 0; x < size.width; x += 50) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        paint,
      );
    }
    
    // Горизонтальные линии
    for (double y = 0; y < size.height; y += 50) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        paint,
      );
    }
    
    // Центральные линии
    final centerPaint = Paint()
      ..color = GameColors.gray300.withOpacity(0.2)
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
    
    // Граница
    final borderPaint = Paint()
      ..color = GameColors.gray600.withOpacity(0.3)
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

class _AnimatedGridPainter extends CustomPainter {
  final double time;
  _AnimatedGridPainter({required this.time});
  
  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = GameColors.gray700.withOpacity(0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;
    
    final pulse = (math.sin(time * 2) * 0.5 + 0.5) * 0.2;
    
    for (int i = 0; i < 10; i++) {
      final path = Path()
        ..moveTo(size.width * i / 10, 0)
        ..lineTo(size.width * i / 10, size.height);
      
      canvas.drawPath(path, gridPaint);
      
      final dotPaint = Paint()
        ..color = GameColors.gray300.withOpacity(0.3 + pulse)
        ..style = PaintingStyle.fill;
      
      canvas.drawCircle(
        Offset(size.width * i / 10, size.height * (0.5 + math.sin(time + i * 0.5) * 0.2)),
        1,
        dotPaint,
      );
    }
  }
  
  @override
  bool shouldRepaint(covariant _AnimatedGridPainter oldDelegate) => true;
}

class _StarfieldPainter extends CustomPainter {
  final double time;
  _StarfieldPainter({required this.time});
  
  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(42);
    
    for (int i = 0; i < 100; i++) {
      final x = random.nextDouble() * size.width;
      final y = (random.nextDouble() + time * 0.1) % 1.0 * size.height;
      final radius = random.nextDouble() * 2 + 0.5;
      final opacity = (math.sin(time * 2 + i) * 0.5 + 0.5) * 0.3;
      
      final starPaint = Paint()
        ..color = GameColors.gray200.withOpacity(opacity)
        ..style = PaintingStyle.fill;
      
      canvas.drawCircle(Offset(x, y), radius, starPaint);
      
      // Эффект свечения для некоторых звезд
      if (random.nextDouble() < 0.3) {
        final glowPaint = Paint()
          ..color = GameColors.white.withOpacity(opacity * 0.2)
          ..style = PaintingStyle.fill
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
        
        canvas.drawCircle(Offset(x, y), radius * 2, glowPaint);
      }
    }
  }
  
  @override
  bool shouldRepaint(covariant _StarfieldPainter oldDelegate) => true;
}