import 'package:flutter/material.dart';
import '../theme/colors.dart';

class TiroLogo extends StatelessWidget {
  final double size;
  final bool showText;
  final bool showTagline;

  const TiroLogo({
    super.key,
    this.size = 120,
    this.showText = true,
    this.showTagline = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          size: Size(size, size),
          painter: _TiroIconPainter(),
        ),
        if (showText) ...[
          const SizedBox(height: 12),
          Text(
            'tiro',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: size * 0.4,
              fontWeight: FontWeight.w900,
              letterSpacing: -1,
            ),
          ),
        ],
        if (showTagline) ...[
          const SizedBox(height: 4),
          Text(
            'CONNECT. HIRE. EARN.',
            style: TextStyle(
              color: AppColors.primary,
              fontSize: size * 0.08,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ],
    );
  }
}

class _TiroIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Background tile (Rounded Square)
    final RRect outerRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: size.width, height: size.height),
      Radius.circular(size.width * 0.25),
    );

    final Paint bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF2A2D34), Color(0xFF0A0B0E)],
      ).createShader(outerRect.outerRect);

    canvas.drawRRect(outerRect, bgPaint);

    // Subtle blue glow
    final Paint glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.primary.withValues(alpha: 0.15),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, glowPaint);

    // Nodes and connections
    final node1 = Offset(size.width * 0.3, size.height * 0.6);
    final node2 = Offset(size.width * 0.7, size.height * 0.35);
    final node3 = Offset(size.width * 0.55, size.height * 0.75);

    final Paint linePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = size.width * 0.04
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(node1, node2, linePaint);
    canvas.drawLine(node2, node3, linePaint);
    // Draw nodes
    final Paint nodePaint = Paint()..style = PaintingStyle.fill;

    // Node 1: Small hollow
    nodePaint.color = const Color.fromARGB(255, 240, 136, 0);
    nodePaint.style = PaintingStyle.stroke;
    nodePaint.strokeWidth = size.width * 0.03;
    canvas.drawCircle(node1, size.width * 0.06, nodePaint);

    // Node 2: Large Candy Blue (The "Star")
    nodePaint.style = PaintingStyle.fill;
    nodePaint.color = const Color.fromARGB(255, 3, 92, 35);
    canvas.drawCircle(node2, size.width * 0.12, nodePaint);
    
    // Node 2 inner glow
    final Paint innerGlow = Paint()
      ..color = Colors.white.withValues(alpha: 0.5)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawCircle(node2, size.width * 0.04, innerGlow);

    // Node 3: Small hollow
    nodePaint.color = const Color.fromARGB(255, 240, 117, 2);
    nodePaint.style = PaintingStyle.stroke;
    nodePaint.strokeWidth = size.width * 0.03;
    canvas.drawCircle(node3, size.width * 0.06, nodePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
