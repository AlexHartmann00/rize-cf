import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:rize/helpers/rize_style_helpers.dart';

const _labels = [
  'Sehr einfach',
  'Einfach',
  'Normal',
  'Schwierig',
  'Sehr schwierig',
];
const _colors = [
  Color(0xFF0A9254),
  Color(0xFF82AF0D),
  Color(0xFFEAB600),
  Color(0xFFF17811),
  Color(0xFFD52F39),
];

int _band(double value) => (value / 20).floor().clamp(0, 4);

class WorkoutDifficultySheet extends StatefulWidget {
  const WorkoutDifficultySheet({
    super.key,
    required this.workoutName,
    required this.onSave,
  });

  final String workoutName;
  final Future<void> Function(int rating) onSave;

  @override
  State<WorkoutDifficultySheet> createState() => _WorkoutDifficultySheetState();
}

class _WorkoutDifficultySheetState extends State<WorkoutDifficultySheet> {
  double _value = 50;
  bool _saving = false;
  bool _failed = false;

  Future<void> _submit() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await widget.onSave(_value.round());
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted)
        setState(() {
          _saving = false;
          _failed = true;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.workoutName,
              style: const TextStyle(
                color: rizeCyan,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Wie schwierig war die Übung für Dich?',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            _DifficultySlider(
              value: _value,
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _value = value),
            ),
            if (_failed)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Deine Einschätzung konnte nicht gespeichert werden. Versuche es erneut oder überspringe die Frage.',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: rizeCyan,
                foregroundColor: const Color(0xFF102339),
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? 'Wird gespeichert …' : 'Weiter'),
            ),
            TextButton(
              onPressed: _saving ? null : () => Navigator.pop(context),
              style: TextButton.styleFrom(foregroundColor: rizeMutedText),
              child: const Text('Überspringen'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DifficultySlider extends StatelessWidget {
  const _DifficultySlider({required this.value, required this.onChanged});
  final double value;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) {
    final edge = BorderRadius.circular(20);
    return Stack(
      children: [
        ExcludeSemantics(
          child: Column(
            children: [
              Align(
                alignment: Alignment(value / 50 - 1, 0),
                child: const Icon(
                  Icons.arrow_drop_down,
                  color: Colors.white,
                  size: 23,
                ),
              ),
              Container(
                clipBehavior: Clip.antiAlias,
                foregroundDecoration: BoxDecoration(
                  border: Border.all(color: Colors.white, width: 1.5),
                  borderRadius: edge,
                ),
                decoration: BoxDecoration(
                  borderRadius: edge,
                  gradient: const LinearGradient(colors: _colors),
                ),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (int i = 0; i < _labels.length; i++)
                        Expanded(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Color(0x66000000)],
                              ),
                              border: i == 0
                                  ? null
                                  : const Border(
                                      left: BorderSide(color: Colors.white70),
                                    ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 10,
                              ),
                              child: Column(
                                children: [
                                  CustomPaint(
                                    size: const Size(32, 19),
                                    painter: _GaugePainter(i),
                                  ),
                                  const SizedBox(height: 6),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      _labels[i].replaceFirst(' ', '\n'),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        height: 1.05,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned.fill(
          child: Semantics(
            label: 'Schwierigkeit der Übung',
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 0,
                thumbShape: SliderComponentShape.noThumb,
                overlayShape: SliderComponentShape.noOverlay,
                showValueIndicator: ShowValueIndicator.never,
              ),
              child: Slider(
                value: value,
                max: 100,
                padding: EdgeInsets.zero,
                semanticFormatterCallback: (v) => _labels[_band(v)],
                onChanged: onChanged,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter(this.band);
  final int band;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height - 2);
    final radius = size.width / 2 - 2;
    final pen = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      math.pi,
      math.pi,
      false,
      pen,
    );
    for (var i = 0; i <= 4; i++) {
      final direction = Offset.fromDirection(math.pi + i * math.pi / 4);
      canvas.drawLine(
        center + direction * (radius - 2.5),
        center + direction * radius,
        pen,
      );
    }
    final needle = Offset.fromDirection(
      math.pi * (1.1 + band * .2),
      radius - 4,
    );
    canvas.drawLine(center, center + needle, pen..strokeWidth = 2.8);
    canvas.drawCircle(center, 2, pen..style = PaintingStyle.fill);
  }

  @override
  bool shouldRepaint(_GaugePainter oldDelegate) => oldDelegate.band != band;
}
