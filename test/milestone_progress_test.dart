import 'package:flutter/material.dart' hide TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:rize/helpers/milestone_service.dart';
import 'package:rize/types/workout.dart';
import 'package:rize/widgets/milestone_widgets.dart';

ScheduledWorkout _exercise(
  DateTime day, {
  String id = 'squat',
  String? planId,
  int? planSize,
  String? historyId,
  int planned = 1,
  int completed = 1,
}) =>
    ScheduledWorkout(
        id: id,
        name: id,
        description: '',
        coachingCues: '',
        usedMuscleGroups: [],
        tags: [],
        workoutType: WorkoutType.dynamic,
        impactScore: .5,
        baseReps: 10,
        intensityFactor: 1,
        schedule: [
          WorkoutStep(
            timeOfDay: TimeOfDay.any,
            plannedUnits: planned,
            completedUnits: completed,
          ),
        ],
      )
      ..scheduledDay = day
      ..historyId = historyId
      ..planId = planId
      ..planExerciseCount = planSize;

Map<String, MilestoneState> _states(
  List<ScheduledWorkout> history,
  DateTime now,
) => {
  for (final state in buildMilestoneStates(history, referenceTime: now))
    state.definition.id: state,
};

void main() {
  test('task goals count completed plans once per calendar day', () {
    final states = _states([
      _exercise(DateTime(2026, 1, 1)), // Legacy single exercise task.
      _exercise(DateTime(2026, 1, 1, 21), planId: 'other-plan'),
      _exercise(DateTime(2026, 1, 2), planId: 'complete', planSize: 2),
      _exercise(
        DateTime(2026, 1, 2, 18),
        id: 'plank',
        planId: 'complete',
        planSize: 2,
      ),
      _exercise(DateTime(2026, 1, 2), planId: 'other-plan', completed: 0),
      _exercise(DateTime(2026, 1, 3), planId: 'partial', planSize: 2),
      _exercise(
        DateTime(2026, 1, 3),
        planId: 'partial',
        planSize: 2,
        completed: 0,
      ),
      _exercise(DateTime(2026, 1, 4), planId: 'missing', planSize: 2),
      _exercise(DateTime(2026, 1, 5), completed: 0),
      _exercise(DateTime(2026, 1, 7)), // Future task.
    ], DateTime(2026, 1, 6));

    for (final target in [100, 250, 500]) {
      expect(states['task_days_$target']!.current, 2);
    }
    expect(states['workouts_5']!.reached, isTrue);
  });

  test('finishing the last exercise unlocks the hundredth task once', () {
    final history = [
      for (var day = 1; day <= 99; day++) _exercise(DateTime(2025, 1, day)),
      _exercise(DateTime(2025, 1, 100), planId: 'group', planSize: 2),
    ];
    final previous = _exercise(
      DateTime(2025, 1, 100),
      planId: 'group',
      planSize: 2,
      historyId: 'last-exercise',
      completed: 0,
    );
    final finished = _exercise(
      DateTime(2025, 1, 100),
      planId: 'group',
      planSize: 2,
      historyId: 'last-exercise',
    );
    final before = _states([...history, previous], DateTime(2025, 5));
    expect(before['task_days_100']!.current, 99);

    final reached = milestonesReachedByCompletion(
      [...history, previous],
      previous,
      finished,
    );
    expect(reached.map((state) => state.storageId), contains('task_days_100'));
    expect(
      milestonesReachedByCompletion([...history, finished], finished, finished),
      isEmpty,
    );
  });

  test('successful weeks use three days per Monday to Sunday week', () {
    final history = [
      for (final offset in [
        0,
        2,
        6,
        14,
        16,
        20,
        21,
        23,
        27,
        42,
        44,
        48,
        49,
        50,
      ])
        _exercise(DateTime(2025, 12, 29 + offset)),
      _exercise(DateTime(2025, 12, 29 + 50, 20)),
      _exercise(DateTime(2025, 12, 29 + 51), planId: 'incomplete', planSize: 2),
    ];
    final states = _states(history, DateTime(2026, 3));

    expect(states['successful_weeks_4']!.reached, isTrue);
    for (final target in [4, 12, 26, 52]) {
      expect(states['successful_weeks_$target']!.current, 4);
    }
    expect(states['successful_weeks_12']!.progressLabel, '4 / 12 Wochen');
  });

  test(
    'variety counts each exercise after completion on two distinct days',
    () {
      final history = [
        for (var id = 0; id < 10; id++) ...[
          _exercise(DateTime(2026, 1, 1), id: '$id'),
          _exercise(DateTime(2026, 1, 1, 13), id: '$id'),
          _exercise(DateTime(2026, 1, 2), id: '$id', planned: 2),
        ],
        for (var id = 0; id < 5; id++)
          _exercise(DateTime(2026, 1, 3), id: '$id'),
      ];
      final states = _states(history, DateTime(2026, 1, 3));
      expect(states['repeated_exercises_5']!.reached, isTrue);
      expect(states['repeated_exercises_10']!.current, 5);
      expect(states['repeated_exercises_10']!.reached, isFalse);
    },
  );

  test(
    'comeback needs seven full inactive days and three tasks in seven days',
    () {
      final lastTraining = _exercise(DateTime(2026, 3, 22));
      final returnWeek = [
        _exercise(DateTime(2026, 3, 30), planned: 2),
        _exercise(DateTime(2026, 3, 31)),
        _exercise(DateTime(2026, 4, 4)),
        _exercise(DateTime(2026, 4, 4, 18)),
      ];
      final thirdTask = _exercise(DateTime(2026, 4, 5));

      expect(
        _states(returnWeek, DateTime(2026, 4, 4))['comeback_3_days']!.current,
        0,
      );
      expect(
        _states([
          lastTraining,
          ...returnWeek,
          thirdTask,
        ], DateTime(2026, 4, 4))['comeback_3_days']!.current,
        2,
      );
      expect(
        _states([
          lastTraining,
          ...returnWeek,
          thirdTask,
        ], DateTime(2026, 4, 20))['comeback_3_days']!.reached,
        isTrue,
      );
      expect(
        _states([
          lastTraining,
          _exercise(DateTime(2026, 3, 23), planned: 2),
          ...returnWeek,
          thirdTask,
        ], DateTime(2026, 4, 5))['comeback_3_days']!.reached,
        isFalse,
      );
      expect(
        _states([
          lastTraining,
          ...returnWeek,
          _exercise(DateTime(2026, 4, 6)),
        ], DateTime(2026, 4, 6))['comeback_3_days']!.current,
        0,
      );
    },
  );

  testWidgets('preview shows open goals with progress and details', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MilestoneOverviewCard(
              history: [
                for (var day = 1; day <= 99; day++)
                  _exercise(DateTime(2025, 1, day)),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Der Anfang ist gemacht'), findsNothing);
    expect(find.text('99 / 100 Tage'), findsOneWidget);
    expect(find.text('💯'), findsOneWidget);
    await tester.tap(find.text('100 Tage für Dich'));
    await tester.pumpAndSettle();
    expect(
      find.text('Schließe an 100 verschiedenen Tagen eine Tagesaufgabe ab.'),
      findsOneWidget,
    );
    final close = find.text('VERSTANDEN');
    await tester.ensureVisible(close);
    await tester.tap(close);
    await tester.pumpAndSettle();
    final showAll = find.text('ALLE MEILENSTEINE ANSEHEN');
    await tester.ensureVisible(showAll);
    await tester.tap(showAll);
    await tester.pumpAndSettle();
    expect(find.text('Der Anfang ist gemacht'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('new milestone celebrates with its icon and message', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final definition = milestoneDefinitions.singleWhere(
      (definition) => definition.id == 'successful_weeks_52',
    );
    Future<bool>? shown;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => shown = showMilestoneCelebration(context, [
                MilestoneState(
                  definition: definition,
                  current: 52,
                  storageId: definition.id,
                ),
              ]),
              child: const Text('Öffnen'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Öffnen'));
    await tester.pumpAndSettle();
    expect(find.text(definition.title), findsOneWidget);
    expect(find.text(definition.emoji), findsOneWidget);
    expect(find.text(definition.message), findsOneWidget);
    await tester.tap(find.text('STARK – WEITER SO!'));
    await tester.pumpAndSettle();
    expect(await shown, isTrue);
    expect(tester.takeException(), isNull);
  });
}
