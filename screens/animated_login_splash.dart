import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/colors.dart';
import '../widgets/tiro_logo.dart';

class AnimatedSplashScreen extends StatefulWidget {
  const AnimatedSplashScreen({super.key});

  @override
  State<AnimatedSplashScreen> createState() => _AnimatedSplashScreenState();
}

class _AnimatedSplashScreenState extends State<AnimatedSplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _particleCtrl;
  late AnimationController _revealCtrl;
  late AnimationController _glowCtrl;
  late AnimationController _fadeCtrl;

  late Animation<double> _particleProgress;
  late Animation<double> _logoReveal;
  late Animation<double> _textReveal;
  late Animation<double> _glowPulse;
  late Animation<double> _screenFade;

  final _random = math.Random(42);
  late List<_Particle> _particles;

  @override
  void initState() {
    super.initState();

    _buildParticles();

    // Drives the continuous background particle/circuit motion — this one
    // is meant to loop forever as ambient decoration.
    _particleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    _particleProgress = CurvedAnimation(
      parent: _particleCtrl,
      curve: Curves.easeInOutCubic,
    );

    // Drives the logo/text/button reveal — this one plays ONCE and holds
    // at its final value, so the button doesn't flash in and out every
    // time the background loop restarts (that was the bug: these used to
    // ride on _particleCtrl, which repeats forever).
    _revealCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    _logoReveal = CurvedAnimation(
      parent: _revealCtrl,
      curve: const Interval(0.2, 0.7, curve: Curves.easeOut),
    );

    _textReveal = CurvedAnimation(
      parent: _revealCtrl,
      curve: const Interval(0.45, 1.0, curve: Curves.easeOut),
    );

    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _glowPulse = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(parent: _glowCtrl, curve: Curves.easeInOut),
    );

    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _screenFade = Tween<double>(begin: 1, end: 0).animate(_fadeCtrl);

    _particleCtrl.repeat();
    _revealCtrl.forward();
    _glowCtrl.repeat(reverse: true);
  }

  void _buildParticles() {
    _particles = List.generate(60, (i) {
      final angle = _random.nextDouble() * 2 * math.pi;
      final distance = 120 + _random.nextDouble() * 280;

      return _Particle(
        startOffset: Offset(
          math.cos(angle) * distance,
          math.sin(angle) * distance,
        ),
        size: 1.5 + _random.nextDouble() * 3,
        color: _particleColor(i),
        delay: _random.nextDouble() * 0.3,
      );
    });
  }

  Color _particleColor(int i) {
    final colors = [
      const Color(0xFF00E5FF),
      const Color(0xFF40C4FF),
      const Color(0xFF00BFA5),
      const Color(0xFF69F0AE),
      Colors.white,
    ];
    return colors[i % colors.length]
        .withValues(alpha: 0.4 + _random.nextDouble() * 0.6);
  }

  @override
  void dispose() {
    _particleCtrl.dispose();
    _revealCtrl.dispose();
    _glowCtrl.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final center = Offset(size.width / 2, size.height / 2 - 30);

    return AnimatedBuilder(
      animation: Listenable.merge([
        _particleCtrl,
        _revealCtrl,
        _glowCtrl,
        _fadeCtrl,
      ]),
      builder: (context, _) {
        return Opacity(
          opacity: _screenFade.value == 0 ? 1 : _screenFade.value,
          child: Scaffold(
            backgroundColor: AppColors.background,
            body: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _CircuitPainter(
                      progress: _particleProgress.value,
                      glowIntensity: _glowPulse.value,
                    ),
                  ),
                ),

                Positioned.fill(
                  child: CustomPaint(
                    painter: _ParticlePainter(
                      particles: _particles,
                      progress: _particleProgress.value,
                      center: center,
                    ),
                  ),
                ),

                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Opacity(
                        opacity: _logoReveal.value,
                        child: Transform.scale(
                          scale: _logoReveal.value,
                          child: Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF00E5FF)
                                      .withValues(alpha: 0.25 * _glowPulse.value),
                                  blurRadius: 60,
                                  spreadRadius: 10,
                                ),
                              ],
                            ),
                            child: TiroLogo(
                              size: 130,
                              showText: false,
                              showTagline: false,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Opacity(
                        opacity: _textReveal.value,
                        child: Column(
                          children: [
                            ShaderMask(
                              shaderCallback: (bounds) =>
                                  const LinearGradient(
                                colors: [
                                  AppColors.success,
                                  AppColors.primary,
                                ],
                              ).createShader(bounds),
                              child: const Text(
                                'tiro',
                                style: TextStyle(
                                  fontSize: 60,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'CONNECT. HIRE. EARN.',
                              style: TextStyle(
                                fontSize: 11,
                                color: const Color(0xFF00E5FF)
                                    .withValues(alpha: 0.8),
                                letterSpacing: 3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                Positioned(
                  bottom: 60,
                  left: 32,
                  right: 32,
                  child: Opacity(
                    opacity: _textReveal.value,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pushReplacementNamed(
                            context, '/landing');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: const Text(
                        'GET STARTED',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Particle {
  final Offset startOffset;
  final double size;
  final Color color;
  final double delay;

  const _Particle({
    required this.startOffset,
    required this.size,
    required this.color,
    required this.delay,
  });
}

class _ParticlePainter extends CustomPainter {
  final List<_Particle> particles;
  final double progress;
  final Offset center;

  const _ParticlePainter({
    required this.particles,
    required this.progress,
    required this.center,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final local = ((progress - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      final eased = Curves.easeInOut.transform(local);

      final pos =
          Offset.lerp(center + p.startOffset, center, eased)!;

      canvas.drawCircle(
        pos,
        p.size * (0.5 + eased),
        Paint()
          ..color = p.color.withValues(alpha: 0.8 * eased)
          ..maskFilter =
              const MaskFilter.blur(BlurStyle.normal, 2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ParticlePainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}

class _CircuitPainter extends CustomPainter {
  final double progress;
  final double glowIntensity;

  const _CircuitPainter({
    required this.progress,
    required this.glowIntensity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center =
        Offset(size.width / 2, size.height / 2 - 30);

    final gridPaint = Paint()
      ..color = const Color(0xFF00E5FF)
          .withValues(alpha: 0.04 * glowIntensity)
      ..strokeWidth = 1;

    const spacing = 70.0;

    for (double x = 0; x <= size.width; x += spacing) {
      canvas.drawLine(
          Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    for (double y = 0; y <= size.height; y += spacing) {
      canvas.drawLine(
          Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final sources = <Offset>[];

    for (double x = 60; x < size.width; x += 120) {
      sources.add(Offset(x, 0));
      sources.add(Offset(x, size.height));
    }

    final paint = Paint()
      ..color = const Color(0xFF00E5FF).withValues(alpha: 0.12)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final glow = Paint()
      ..color = const Color(0xFF00E5FF)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..maskFilter =
          const MaskFilter.blur(BlurStyle.normal, 8);

    for (int i = 0; i < sources.length; i++) {
      final path = Path()
        ..moveTo(sources[i].dx, sources[i].dy)
        ..lineTo(center.dx, center.dy);

      canvas.drawPath(path, paint);

      final metric = path.computeMetrics().first;
      final t = ((progress * 1.5) + i * 0.04) % 1.0;
      final offset = metric.length * t;

      canvas.drawPath(metric.extractPath(0, offset), glow);
    }

    canvas.drawCircle(
      center,
      90,
      Paint()
        ..color = const Color(0xFF00E5FF)
            .withValues(alpha: 0.05 * glowIntensity)
        ..maskFilter =
            const MaskFilter.blur(BlurStyle.normal, 60),
    );
  }

  @override
  bool shouldRepaint(covariant _CircuitPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.glowIntensity != glowIntensity;
  }
}