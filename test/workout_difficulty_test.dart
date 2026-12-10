import 'package:flutter/material.dart' hide TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:rize/helpers/workout_execution_helpers.dart';
import 'package:rize/types/workout.dart';
import 'package:rize/widgets/workout_difficulty_sheet.dart';

ScheduledWorkout exercise(WorkoutType type, List<int?> actual) =>
    ScheduledWorkout(
      id: 'exercise',
      name: 'Kniebeuge',
      description: '',
      coachingCues: '',
      usedMuscleGroups: [],
      tags: [],
      workoutType: type,
      baseReps: 10,
      baseSeconds: 10,
      intensityFactor: 1,
      impactScore: .4,
      schedule: [
        for (final n in actual)
          WorkoutStep(
            timeOfDay: TimeOfDay.any,
            plannedUnits: 1,
            completedUnits: n == null ? 0 : 1,
            actualValue: n,
            targetValue: 10,
          ),
      ],
    );

Future<void> openSheet(
  WidgetTester tester,
  Future<void> Function(int) save,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => WorkoutDifficultySheet(
                workoutName: 'Kniebeuge',
                onSave: save,
              ),
            ),
            child: const Text('Öffnen'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Öffnen'));
  await tester.pumpAndSettle();
}

void main() {
  test(
    'only the round completing every exercise target prompts for feedback',
    () {
      for (final type in WorkoutType.values) {
        final started = exercise(type, [10, null]),
            finished = exercise(type, [10, 10]);
        expect(
          shouldAskWorkoutDifficulty(exercise(type, [null, null]), started),
          isFalse,
        );
        expect(
          shouldAskWorkoutDifficulty(started, exercise(type, [9, 15])),
          isFalse,
        );
        expect(shouldAskWorkoutDifficulty(started, finished), isTrue);
        expect(shouldAskWorkoutDifficulty(finished, finished), isFalse);
      }
    },
  );

  testWidgets('a precise slider value is saved without showing a number', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final ratings = <int>[];
    await openSheet(tester, (rating) async => ratings.add(rating));
    final slider = find.byType(Slider);
    final rect = tester.getRect(slider);
    await tester.dragFrom(rect.center, Offset(rect.width * .23, 0));
    await tester.pumpAndSettle();
    final selected = tester.widget<Slider>(slider).value;
    expect(selected.round(), inInclusiveRange(71, 75));
    expect(find.text(selected.round().toString()), findsNothing);
    expect(
      tester.widget<Slider>(slider).semanticFormatterCallback!(selected),
      'Schwierig',
    );
    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();
    expect(ratings, [selected.round()]);
    expect(find.byType(WorkoutDifficultySheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'skipping is distinct from confirming Normal and a failed save can be retried',
    (tester) async {
      final ratings = <int>[];
      await openSheet(tester, (value) async {
        ratings.add(value);
        if (ratings.length == 1) throw StateError('offline');
      });
      await tester.tap(find.text('Überspringen'));
      await tester.pumpAndSettle();
      expect(ratings, isEmpty);
      await tester.tap(find.text('Öffnen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(find.textContaining('nicht gespeichert'), findsOneWidget);
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(ratings, [50, 50]);
      expect(find.byType(WorkoutDifficultySheet), findsNothing);
    },
  );
}
