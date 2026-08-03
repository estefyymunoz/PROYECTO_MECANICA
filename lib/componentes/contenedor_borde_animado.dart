// ==========================================
// APARTADO: Contenedor con Borde Animado
// DESCRIPCIÓN: Widget de interfaz que dibuja un contenedor con un borde degradado que rota de forma animada.
// ==========================================

import 'dart:math' as math;
import 'package:flutter/material.dart';

class AnimatedBorderContainer extends StatefulWidget {
  final Widget child;
  final double borderWidth;
  final double borderRadius;
  final Duration duration;
  final List<Color> gradientColors;

  const AnimatedBorderContainer({
    super.key,
    required this.child,
    this.borderWidth = 3.0,
    this.borderRadius = 24.0,
    this.duration = const Duration(seconds: 4),
    this.gradientColors = const [
      Color(0xFFFF7A00), // Naranja Deportivo
      Color(0xFF00E5FF), // Cyan Eléctrico
      Color(0xFFFFB700), // Amarillo Calibración
      Color(0xFFFF7A00), // Naranja Deportivo
    ],
  });

  @override
  State<AnimatedBorderContainer> createState() => _AnimatedBorderContainerState();
}

class _AnimatedBorderContainerState extends State<AnimatedBorderContainer>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..repeat();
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
          foregroundPainter: MovingBorderPainter(
            animationValue: _controller.value,
            width: widget.borderWidth,
            borderRadius: widget.borderRadius,
            gradientColors: widget.gradientColors,
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class MovingBorderPainter extends CustomPainter {
  final double animationValue;
  final double width;
  final double borderRadius;
  final List<Color> gradientColors;

  MovingBorderPainter({
    required this.animationValue,
    required this.width,
    required this.borderRadius,
    required this.gradientColors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(borderRadius));
    final path = Path()..addRRect(rrect);

    // Gradiente dinámico de barrido rotatorio
    final shader = SweepGradient(
      colors: gradientColors,
      transform: GradientRotation(animationValue * 2 * math.pi),
    ).createShader(rect);

    // Pintor para el brillo Neón desenfocado (capa inferior)
    final glowPaint = Paint()
      ..shader = shader
      ..strokeWidth = width + 3.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    try {
      glowPaint.maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0);
    } catch (_) {
      // Fallback si la plataforma no soporta el filtro de desenfoque de máscara
    }

    // Pintor del núcleo nítido (capa superior)
    final paint = Paint()
      ..shader = shader
      ..strokeWidth = width
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (final metric in path.computeMetrics()) {
      final double length = metric.length;
      final double dashLength = length * 0.22; // Segmento del 22% del perímetro
      final double start = (animationValue * length) % length;
      final double end = (start + dashLength) % length;

      Path segmentPath;
      if (start < end) {
        segmentPath = metric.extractPath(start, end);
      } else {
        segmentPath = metric.extractPath(start, length);
        segmentPath.addPath(metric.extractPath(0.0, end), Offset.zero);
      }

      // Dibujar brillo exterior y luego la línea interna
      canvas.drawPath(segmentPath, glowPaint);
      canvas.drawPath(segmentPath, paint);
    }
  }

  @override
  bool shouldRepaint(covariant MovingBorderPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
        oldDelegate.width != width ||
        oldDelegate.borderRadius != borderRadius ||
        oldDelegate.gradientColors != gradientColors;
  }
}
