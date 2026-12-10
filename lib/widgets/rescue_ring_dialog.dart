import 'dart:math' as math;

import 'package:flutter/material.dart';

class RescueRingDialog extends StatelessWidget {
  const RescueRingDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      constraints: const BoxConstraints(maxWidth: 350),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: const BorderSide(color: Color(0xFF365978)),
      ),
      clipBehavior: Clip.antiAlias,
      backgroundColor: const Color(0xFF10263C),
      child: SingleChildScrollView(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.85),
              radius: 1.2,
              colors: [Color(0xFF20496A), Color(0xFF10263C)],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CustomPaint(
                  size: Size(220, 100),
                  painter: _RescueRingArt(),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Rettungsring verdient!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Wenn Du einen Tag aussetzt, schützt Dein Rettungsring automatisch Deine Serie.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.4,
                    color: Color(0xFFD1E0EB),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF9CDEFF),
                      foregroundColor: const Color(0xFF0B2C44),
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    child: const Text('Alles klar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RescueRingArt extends CustomPainter {
  const _RescueRingArt();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    // Ripples below the floating ring.
    final ripple = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final radius in [51.0, 74.0, 96.0]) {
      ripple.color = Color.lerp(
        const Color(0xFF47788C),
        const Color(0xFF2C536D),
        (radius - 51) / 45,
      )!;
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(0, 28),
          width: 2 * radius,
          height: radius * .31,
        ),
        ripple,
      );
    }
    canvas.translate(0, -3);
    canvas.rotate(-0.23);
    canvas.scale(1, .84);
    final rim = Rect.fromCircle(center: Offset.zero, radius: 32);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 17;
    // The undercut and the four bands follow the same tilted ring.
    canvas.drawOval(
      rim.shift(const Offset(0, 5)),
      stroke..color = const Color(0xFF9C5943),
    );
    canvas.drawOval(
      rim,
      stroke
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF6DA), Color(0xFFEACD9D)],
        ).createShader(rim),
    );
    stroke.shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFF9C68), Color(0xFFEC664A)],
    ).createShader(rim);
    for (int i = 0; i < 4; i++) {
      canvas.drawArc(
        rim,
        math.pi * (.09 + i / 2),
        math.pi * .21,
        false,
        stroke,
      );
    }
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 37),
      3.48,
      .85,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xB3FFF3D6),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RescueRingArt oldDelegate) => false;
}
