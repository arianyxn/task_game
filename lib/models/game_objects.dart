import 'package:flutter/material.dart';
import 'dart:math' as math;

class Player {
  Offset position;
  double health;
  double maxHealth;
  bool isDashing = false;
  double dashCooldown = 0;
  double rotation = 0;
  double velocity = 0;
  List<Offset> trail = [];
  
  Player({
    required this.position,
    this.health = 100,
    this.maxHealth = 100,
  });
  
  void update(double dt, Offset? target) {
    // Update position
    if (target != null) {
      final direction = target - position;
      final distance = direction.distance;
      if (distance > 5) {
        final moveDistance = math.min(distance, 500.0 * dt);
        position += (direction / distance) * moveDistance;
        
        // Add to trail
        trail.add(position);
        if (trail.length > 10) {
          trail.removeAt(0);
        }
      }
    }
    
    // Update dash
    if (isDashing) {
      dashCooldown -= dt;
      if (dashCooldown <= 0) {
        isDashing = false;
        dashCooldown = 0;
      }
    }
    
    // Update rotation
    if (target != null) {
      rotation = math.atan2(
        target.dy - position.dy,
        target.dx - position.dx,
      );
    }
  }
  
  void dash() {
    if (!isDashing) {
      isDashing = true;
      dashCooldown = 0.5;
    }
  }
}

class Shuriken {
  Offset position;
  Offset velocity;
  double rotation = 0;
  double life = 1.0;
  bool isCritical = false;
  List<Offset> trail = [];
  
  Shuriken({
    required this.position,
    required this.velocity,
    this.isCritical = false,
  });
  
  void update(double dt) {
    position += velocity * dt;
    rotation += 0.3;
    life -= 0.02;
    
    // Add to trail
    trail.add(position);
    if (trail.length > 5) {
      trail.removeAt(0);
    }
  }
  
  bool get isActive => life > 0;
  
  Rect get bounds => Rect.fromCircle(
    center: position,
    radius: 10.0,
  );
}

class Enemy {
  Offset position;
  Offset velocity;
  int type; // 0: Scout, 1: Hunter, 2: Titan, 3: Sentinel
  double health;
  double maxHealth;
  double size;
  String designation;
  double rotation = 0;
  double patternTime = 0;
  
  static final Map<int, Map<String, dynamic>> data = {
    0: {
      'size': 40.0,
      'health': 25.0,
      'speed': 180.0,
      'designation': 'SCT',
      'color': Color(0xFF424242),
    },
    1: {
      'size': 35.0,
      'health': 15.0,
      'speed': 250.0,
      'designation': 'HNT',
      'color': Color(0xFF616161),
    },
    2: {
      'size': 55.0,
      'health': 50.0,
      'speed': 120.0,
      'designation': 'TTN',
      'color': Color(0xFF878681),
    },
    3: {
      'size': 70.0,
      'health': 100.0,
      'speed': 100.0,
      'designation': 'SNT',
      'color': Color(0xFFB0B0B0),
    },
  };
  
  Enemy({
    required this.position,
    required this.type,
  })  : size = data[type]!['size'] ?? 40.0,
        maxHealth = data[type]!['health'] ?? 25.0,
        health = data[type]!['health'] ?? 25.0,
        designation = data[type]!['designation'] ?? 'ENM',
        velocity = Offset(0, data[type]!['speed'] ?? 150.0);
  
  void update(double dt, double difficulty) {
    patternTime += dt;
    
    // Movement patterns
    switch (type) {
      case 0: // Scout - straight
        velocity = Offset(0, data[type]!['speed']);
        break;
      case 1: // Hunter - zigzag
        velocity = Offset(
          math.sin(patternTime * 3) * 100,
          data[type]!['speed'],
        );
        break;
      case 2: // Titan - slow but steady
        velocity = Offset(0, data[type]!['speed'] * 0.8);
        break;
      case 3: // Sentinel - complex pattern
        velocity = Offset(
          math.sin(patternTime * 2) * 150,
          math.cos(patternTime) * 50 + data[type]!['speed'],
        );
        break;
    }
    
    position += velocity * dt * difficulty;
    rotation += 0.01;
  }
  
  void takeDamage(double damage) {
    health -= damage;
  }
  
  bool get isDead => health <= 0;
  
  Rect get bounds => Rect.fromCircle(
    center: position,
    radius: size / 2,
  );
}

class Upgrade {
  Offset position;
  int type; // 0: Health, 1: Speed, 2: Multi, 3: Critical
  String label;
  IconData icon;
  double size = 40.0;
  double rotation = 0;
  double pulse = 0;
  
  static final Map<int, Map<String, dynamic>> data = {
    0: {
      'label': 'VIT',
      'icon': Icons.favorite,
      'color': Color(0xFF00D4AA),
    },
    1: {
      'label': 'SPD',
      'icon': Icons.flash_on,
      'color': Color(0xFF007AFF),
    },
    2: {
      'label': 'MUL',
      'icon': Icons.star,
      'color': Color(0xFFFFB800),
    },
    3: {
      'label': 'CRT',
      'icon': Icons.whatshot,
      'color': Color(0xFFFF3B30),
    },
  };
  
  Upgrade({
    required this.position,
    required this.type,
  })  : label = data[type]!['label'] ?? 'UPG',
        icon = data[type]!['icon'] ?? Icons.star;
  
  void update(double dt) {
    position += const Offset(0, 150.0) * dt;
    rotation += 0.01;
    pulse = (math.sin(DateTime.now().millisecondsSinceEpoch * 0.005) + 1) / 2;
  }
  
  Rect get bounds => Rect.fromCircle(
    center: position,
    radius: size / 2,
  );
}

class Particle {
  Offset position;
  Offset velocity;
  Color color;
  double size;
  double life;
  double maxLife;
  double rotation;
  double rotationSpeed;
  
  Particle({
    required this.position,
    required this.velocity,
    required this.color,
    required this.size,
    required this.maxLife,
    this.rotation = 0,
    this.rotationSpeed = 0,
  }) : life = maxLife;
  
  void update(double dt) {
    position += velocity * dt;
    velocity *= 0.97;
    life -= dt * 2;
    rotation += rotationSpeed * dt;
  }
  
  bool get isActive => life > 0;
}

class ScreenEffect {
  double intensity = 0;
  double duration = 0;
  Offset offset = Offset.zero;
  
  void trigger(double amount, {double time = 0.1}) {
    intensity = amount;
    duration = time;
  }
  
  void update(double dt) {
    if (duration > 0) {
      duration -= dt;
      offset = Offset(
        (math.Random().nextDouble() * 2 - 1) * intensity,
        (math.Random().nextDouble() * 2 - 1) * intensity,
      );
    } else {
      intensity = 0;
      offset = Offset.zero;
    }
  }
  
  bool get isActive => duration > 0;
}