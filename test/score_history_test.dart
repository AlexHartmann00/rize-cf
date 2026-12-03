import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rize/helpers/progress_firestore_parser.dart';
import 'package:rize/helpers/progress_statistics.dart';
import 'package:rize/widgets/progress_overview_widgets.dart';

Map<String, Object?> _event(
  DateTime timestamp,
  double score, {
  double? previous,
  String type = 'workout_completed',
}) => {
  'ts': Timestamp.fromDate(timestamp),
  'type': type,
  'previousScore': previous,
  'newScore': score,
};

void main() {
  testWidgets(
    'a legacy score reset splits the line and marks the new baseline',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final end = DateTime(2026, 11, 30);
      final history = parseScoreHistory([
        _event(
          DateTime(2026, 11, 30, 20, 56),
          .5790033333333333,
          previous: .57567,
        ),
        _event(
          DateTime(2026, 11, 25, 0, 5),
          0,
          previous: .0001,
          type: 'daily_decay',
        ),
        _event(DateTime(2026, 11, 15, 16, 24), .08),
        _event(
          DateTime(2026, 11, 24, 0, 5),
          .0001,
          previous: .08,
          type: 'daily_decay',
        ),
      ]);
      expect(history.segmentStarts, {end});
      final points = scorePointsForPeriod(
        history.scoresByDay,
        end,
        segmentStarts: history.segmentStarts,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProgressChartCard(
              impactPoints: impactPointsForPeriod({}, end),
              scorePoints: points,
              currentScore: latestScoreFromHistory(history.scoresByDay),
              lastImpact: null,
            ),
          ),
        ),
      );
      final chart = tester.widget<LineChart>(find.byType(LineChart));
      final scoreLine = chart.data.lineBarsData.first;
      expect(scoreLine.spots.map((spot) => spot.isNull() ? null : spot.y), [
        .08,
        .0001,
        0,
        null,
        .5790033333333333,
      ]);
      expect(scoreLine.isCurved, isFalse);
      expect(chart.data.maxX, greaterThan(scoreLine.spots.last.x));
      expect(find.text('Neue Score-Basis'), findsOneWidget);
      expect(find.text('0,58'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test('an assessment sets a baseline even without a later workout', () {
    final day = DateTime(2026, 11, 30);
    final assessment = _event(
      DateTime(2026, 11, 30, 20, 47),
      .57567,
      type: anamnesisScoreEventType,
    );
    final history = parseScoreHistory([assessment]);
    expect(history.scoresByDay, {day: .57567});
    expect(history.segmentStarts, {day});

    final withWorkout = parseScoreHistory([
      _event(DateTime(2026, 11, 30, 20, 56), .579, previous: .57567),
      assessment,
    ]);
    expect(withWorkout.scoresByDay, {day: .579});
    expect(withWorkout.segmentStarts, {day});
  });

  test('ordinary score history stays continuous across missing days', () {
    final history = parseScoreHistory([
      _event(DateTime(2026, 11, 1, 21), .29999999999999993),
      _event(DateTime(2026, 11, 4, 17), .32, previous: .3),
      {'workoutId': '2026-11-04', 'newScore': .28},
    ]);
    expect(history.segmentStarts, isEmpty);
    expect(history.scoresByDay[DateTime(2026, 11, 4)], .32);
  });
}
