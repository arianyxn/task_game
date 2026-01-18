import 'package:flutter/material.dart';
import 'dart:math' as math;

// Звездное поле
class StarfieldWidget extends StatefulWidget {
  final int starCount;
  const StarfieldWidget({super.key, this.starCount = 50});
  
  @override
  State<StarfieldWidget> createState() => _StarfieldWidgetState();
}

class _StarfieldWidgetState extends State<StarfieldWidget> 
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late List<Star> stars;
  
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 20),
      vsync: this,
    )..repeat();
    
    stars = List.generate(
      widget.starCount,
      (index) => Star(
        x: math.Random().nextDouble(),
        y: math.Random().nextDouble(),
        size: math.Random().nextDouble() * 3 + 1,
        speed: math.Random().nextDouble() * 0.5 + 0.2,
      ),
    );
  }
  
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          painter: _StarfieldPainter(
            stars: stars,
            animation: _controller.value,
          ),
          child: Container(),
        );
      },
    );
  }
}

class Star {
  final double x;
  final double y;
  final double size;
  final double speed;
  Star({
    required this.x,
    required this.y,
    required this.size,
    required this.speed,
  });
}

class _StarfieldPainter extends CustomPainter {
  final List<Star> stars;
  final double animation;
  _StarfieldPainter({required this.stars, required this.animation});
  
  @override
  void paint(Canvas canvas, Size size) {
    for (var star in stars) {
      final yPos = ((star.y + animation * star.speed) % 1.0) * size.height;
      final opacity = (math.sin(animation * math.pi * 2 + star.x * 10) + 1) / 2;
      final paint = Paint()
        ..color = Colors.white.withOpacity(opacity * 0.5)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(
        Offset(star.x * size.width, yPos),
        star.size,
        paint,
      );
    }
  }
  
  @override
  bool shouldRepaint(_StarfieldPainter oldDelegate) => true;
}

// Попап комбо
class ComboPopupWidget extends StatefulWidget {
  final int combo;
  final Offset position;
  const ComboPopupWidget({
    super.key,
    required this.combo,
    required this.position,
  });

  @override
  State<ComboPopupWidget> createState() => _ComboPopupWidgetState();
}

class _ComboPopupWidgetState extends State<ComboPopupWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.5, end: 1.5)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.5, end: 1.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 70,
      ),
    ]).animate(_controller);

    _fadeAnimation = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.5, 1.0),
      ),
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: widget.position.dx - 50,
      top: widget.position.dy - 50,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Opacity(
            opacity: _fadeAnimation.value,
            child: Transform.scale(
              scale: _scaleAnimation.value,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.orange.shade700,
                      Colors.red.shade700,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.orange.withOpacity(0.5),
                      blurRadius: 20,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.whatshot,
                      color: Colors.white,
                      size: 24,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'COMBO ×${widget.combo}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}