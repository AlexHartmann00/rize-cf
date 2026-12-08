import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart' hide TimeOfDay;
import 'package:rize/globals.dart' as globals;
import 'package:rize/helpers/workout_library_helpers.dart';
import 'package:rize/helpers/muscle_group_labels.dart';
import 'package:rize/helpers/home_page_helpers.dart';
import 'package:rize/helpers/progress_statistics.dart';
import 'package:rize/types/workout.dart';
import 'package:rize/types/user.dart';
import 'package:rize/widgets/workout_rounds_list.dart';
import 'package:rize/pages/settings_page.dart';
import 'package:rize/types/anamnesis.dart';
import 'package:rize/widgets/anamnesis_questionnaire_flow.dart';
import 'package:rize/widgets/pro_upgrade_cta.dart';
import 'package:rize/helpers/pro_checkout_service.dart';
import 'package:rize/helpers/milestone_service.dart';
import 'package:rize/widgets/milestone_widgets.dart';
import 'package:rize/widgets/muscle_visualizer.dart';
import 'package:rize/base_widgets.dart';
import 'package:rize/widgets/drag_safe_filter_chip.dart';
import 'package:rize/utils.dart' show computeCurrentStreakFromHistoryAt;

Workout workout(
  String id,
  List<String> muscles, {
  List<String> tags = const <String>[],
  double impactScore = 0.5,
}) => Workout(
  id: id,
  name: id,
  description: '',
  coachingCues: '',
  usedMuscleGroups: muscles,
  tags: tags,
  workoutType: WorkoutType.dynamic,
  impactScore: impactScore,
  baseReps: 10,
);

void main() {
  test('private billing profile contains no company fields', () {
    const BillingProfile profile = BillingProfile(
      fullName: 'Alex Hartmann',
      street: 'Musterstraße 1',
      postalCode: '12345',
      city: 'Berlin',
    );

    expect(profile.toJson(), <String, String>{
      'fullName': 'Alex Hartmann',
      'street': 'Musterstraße 1',
      'postalCode': '12345',
      'city': 'Berlin',
      'country': 'Deutschland',
    });
  });

  test('expired subscription cannot stay Pro through a stale flag', () {
    final UserData user = UserData.fromJson(<String, dynamic>{
      'isPro': true,
      'subscriptionStatus': 'expired',
      'proAccessUntil': '2026-07-20',
    });

    expect(user.isPro, isFalse);
  });

  test('canceled subscription keeps Pro during its paid period', () {
    final UserData user = UserData.fromJson(<String, dynamic>{
      'isPro': false,
      'subscriptionStatus': 'canceled',
      'proAccessUntil': '2099-07-20',
    });

    expect(user.isPro, isTrue);
  });

  test('missing and invalid reminder times leave the reminder disabled', () {
    expect(UserData.fromJson({}).spinReminderTime, isNull);
    for (final value in [
      null,
      '',
      '  ',
      '-1:-1',
      '24:00',
      '10:60',
      '9',
      1600,
    ]) {
      final user = UserData.fromJson({'spinReminderTime': value});
      expect(user.spinReminderTime, isNull, reason: 'Stored value: $value');
    }
  });

  test('reminder times accept legacy unpadded values and midnight', () {
    for (final (value, hour, minute) in [('8:5', 8, 5), ('00:00', 0, 0)]) {
      final user = UserData.fromJson({'spinReminderTime': value});
      expect(user.spinReminderTime?.hour, hour);
      expect(user.spinReminderTime?.minute, minute);
    }
  });

  test('current progress score comes from the newest history day', () {
    final Map<DateTime, double> scores = <DateTime, double>{
      DateTime(2026, 8, 31): 0.61,
      DateTime(2026, 8, 29): 0.82,
      DateTime(2026, 9, 1): 0.66,
    };

    expect(latestScoreFromHistory(scores), 0.66);
    expect(latestScoreFromHistory(<DateTime, double>{}), isNull);
  });

  test('shoulder muscle aliases resolve to the matching view assets', () {
    final MuscleVisualizer visualizer = MuscleVisualizer();

    expect(
      visualizer.groupToAsset('Front Shoulders', true),
      'assets/muscle_graphics/front/shoulders.png',
    );
    expect(
      visualizer.groupToAsset('Rear Shoulders', false),
      'assets/muscle_graphics/back/shoulders.png',
    );
    expect(
      visualizer.groupToAsset('Shoulder', true),
      'assets/muscle_graphics/front/shoulders.png',
    );
    expect(
      visualizer.groupToAsset('Shoulder', false),
      'assets/muscle_graphics/back/shoulders.png',
    );
  });

  test('muscle masks use the corrected side and aliases', () {
    expect(
      muscleAssetPath('Hamstrings', false),
      'assets/muscle_graphics/back/hamstring.png',
    );
    expect(
      muscleAssetPath('LowerBack', false),
      'assets/muscle_graphics/back/lower back.png',
    );
    expect(muscleAssetPath('Calves', true), isNull);
    expect(
      muscleAssetPath('Calves', false),
      'assets/muscle_graphics/back/calves.png',
    );
  });

  testWidgets('asymmetric masks are corrected while rendering', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MuscleVisualization(
            workout: workout('visual', const <String>[
              'Upper Back',
              'Triceps',
              'Lower Back',
            ]),
          ),
        ),
      ),
    );

    expect(
      find.byKey(const ValueKey<String>('symmetric-back-body')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('central-lower-back')),
      findsNWidgets(2),
    );
  });

  testWidgets('swiping from a filter chip does not select it', (
    WidgetTester tester,
  ) async {
    final Set<String> selected = <String>{};
    const List<String> tags = <String>[
      'Impact',
      'Knee',
      'LowerBack',
      'Shoulder',
      'Wrist',
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: <Widget>[
                const SizedBox(height: 150),
                SizedBox(
                  width: 400,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: tags
                        .map(
                          (String tag) => DragSafeFilterChip(
                            key: ValueKey<String>(tag),
                            label: Text(tag),
                            selected: selected.contains(tag),
                            onSelected: (bool value) => value
                                ? selected.add(tag)
                                : selected.remove(tag),
                          ),
                        )
                        .toList(growable: false),
                  ),
                ),
                const SizedBox(height: 800),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.drag(
      find.byKey(const ValueKey<String>('Impact')),
      const Offset(0, -40),
    );
    await tester.pump();

    expect(selected, isEmpty);

    final Offset wristBottomRight = tester.getBottomRight(
      find.byKey(const ValueKey<String>('Wrist')),
    );
    await tester.dragFrom(
      wristBottomRight + const Offset(30, -10),
      const Offset(0, -40),
    );
    await tester.pump();

    expect(selected, isEmpty);

    await tester.tap(find.byKey(const ValueKey<String>('Wrist')));
    await tester.pump();

    expect(selected, <String>{'Wrist'});
  });

  testWidgets('RIZE background fills the viewport with short content', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: RizeScaffold(body: SizedBox(height: 100))),
    );

    expect(
      tester.getSize(find.byKey(const ValueKey<String>('rize-background'))),
      tester.view.physicalSize / tester.view.devicePixelRatio,
    );
  });

  test('exclusion tags have German labels', () {
    expect(muscleGroupLabel('Impact'), 'Stoßbelastung');
    expect(muscleGroupLabel('Knee'), 'Knie');
    expect(muscleGroupLabel('LowerBack'), 'Unterer Rücken');
    expect(muscleGroupLabel('Shoulder'), 'Schulter');
    expect(muscleGroupLabel('Wrist'), 'Handgelenk');
    expect(muscleGroupLabel('Front Shoulders'), 'Vordere Schultern');
    expect(muscleGroupLabel('Rear Shoulders'), 'Hintere Schultern');
  });

  test('YouTube IDs are extracted from current sharing URL formats', () {
    expect(
      youtubeVideoIdFromUrl('https://youtu.be/5BNYPq1WRek?si=uUvfJDTpBjhSgVhT'),
      '5BNYPq1WRek',
    );
    expect(
      youtubeVideoIdFromUrl('https://www.youtube.com/watch?v=5BNYPq1WRek'),
      '5BNYPq1WRek',
    );
    expect(
      youtubeVideoIdFromUrl('https://www.youtube.com/embed/5BNYPq1WRek'),
      '5BNYPq1WRek',
    );
    expect(youtubeVideoIdFromUrl('https://example.com/5BNYPq1WRek'), isEmpty);
  });

  test('library search matches German muscle names', () {
    final Workout shoulderWorkout = workout('rotation', const <String>[
      'Rear Shoulders',
    ]);
    expect(workoutMatchesSearch(shoulderWorkout, 'hintere Schulter'), isTrue);
    expect(workoutMatchesSearch(shoulderWorkout, 'vordere Schulter'), isFalse);
  });

  test('free Pro nudge appears once after five completed workouts', () {
    expect(
      shouldShowFreeProNudge(
        isPro: false,
        completedWorkoutCount: 4,
        wasAlreadyShown: false,
      ),
      isFalse,
    );
    expect(
      shouldShowFreeProNudge(
        isPro: false,
        completedWorkoutCount: 5,
        wasAlreadyShown: false,
      ),
      isTrue,
    );
    expect(
      shouldShowFreeProNudge(
        isPro: false,
        completedWorkoutCount: 6,
        wasAlreadyShown: true,
      ),
      isFalse,
    );
  });

  test('daily plan aggregates multiple independently completed workouts', () {
    final first = ScheduledWorkout.fromBaseWorkout(
      workout('a', const <String>['chest']),
      <WorkoutStep>[
        WorkoutStep(
          timeOfDay: TimeOfDay.any,
          plannedUnits: 2,
          completedUnits: 2,
        ),
      ],
      1,
    );
    final second = ScheduledWorkout.fromBaseWorkout(
      workout('b', const <String>['legs']),
      <WorkoutStep>[
        WorkoutStep(
          timeOfDay: TimeOfDay.any,
          plannedUnits: 2,
          completedUnits: 1,
        ),
      ],
      1,
    );
    final plan = DailyWorkoutPlan(
      id: 'plan',
      workouts: <ScheduledWorkout>[first, second],
    );
    expect(plan.progress, 0.75);
    expect(plan.isCompleted, isFalse);
  });

  test('home streak ignores an unfinished workout planned for today', () {
    ScheduledWorkout entry(DateTime day, int completed) {
      return ScheduledWorkout.fromBaseWorkout(
        workout('entry-$day-$completed', const <String>['chest']),
        <WorkoutStep>[
          WorkoutStep(
            timeOfDay: TimeOfDay.any,
            plannedUnits: 1,
            completedUnits: completed,
          ),
        ],
        1,
      )..scheduledDay = day;
    }

    final DateTime today = DateTime(2026, 8, 28, 14);
    final List<ScheduledWorkout> history = <ScheduledWorkout>[
      entry(today, 0),
      entry(DateTime(2026, 8, 27, 20), 1),
      entry(DateTime(2026, 8, 26, 8), 1),
    ];

    expect(computeCurrentStreakFromHistoryAt(history, today), 2);
  });

  test('daily plan position survives persistence', () {
    final ScheduledWorkout original =
        ScheduledWorkout.fromBaseWorkout(
            workout('ordered', const <String>['chest']),
            <WorkoutStep>[
              WorkoutStep(
                timeOfDay: TimeOfDay.any,
                plannedUnits: 1,
                completedUnits: 0,
              ),
            ],
            1,
          )
          ..planId = 'plan'
          ..planPosition = 1;

    final ScheduledWorkout restored = ScheduledWorkout.fromJson(
      original.toJson(),
    );
    expect(restored.planId, 'plan');
    expect(restored.planPosition, 1);
  });

  test('planned workouts keep completion state independent', () {
    final List<WorkoutStep> sharedSchedule = <WorkoutStep>[
      WorkoutStep(timeOfDay: TimeOfDay.any, plannedUnits: 1, completedUnits: 0),
      WorkoutStep(timeOfDay: TimeOfDay.any, plannedUnits: 1, completedUnits: 0),
    ];
    final ScheduledWorkout first = ScheduledWorkout.fromBaseWorkout(
      workout('first', const <String>['chest']),
      sharedSchedule,
      1,
    );
    final ScheduledWorkout second = ScheduledWorkout.fromBaseWorkout(
      workout('second', const <String>['legs']),
      sharedSchedule,
      1,
    );

    first.schedule[0].completedUnits = 1;

    expect(first.schedule[0].completedUnits, 1);
    expect(second.schedule[0].completedUnits, 0);
    expect(sharedSchedule[0].completedUnits, 0);
  });

  test('free selection covers muscle groups with few workouts', () {
    final selection = freeWorkoutSelection(
      <Workout>[
        workout('combined', const <String>['chest', 'legs']),
        workout('chest', const <String>['chest']),
        workout('legs', const <String>['legs']),
      ],
      0.5,
      workoutCount: 1,
    );
    expect(selection.map((Workout item) => item.id), <String>['combined']);
  });

  test('free selection contains exactly twelve workouts', () {
    final List<Workout> catalogue = List<Workout>.generate(
      100,
      (int index) => workout('workout-$index', <String>[
        'muscle-$index',
      ], impactScore: index / 100),
    );

    final List<Workout> selection = freeWorkoutSelection(catalogue, 0.5);

    expect(selection, hasLength(12));
    expect(selection.toSet(), hasLength(12));
  });

  test('Pro entitlement returns the full workout catalogue', () {
    final catalogue = <Workout>[
      workout('one', const <String>['chest']),
      workout('two', const <String>['legs']),
    ];
    expect(
      availableWorkoutsForUser(
        workouts: catalogue,
        intensityScore: 0.5,
        isPro: true,
      ),
      catalogue,
    );
  });

  test('multi exercise spin prefers new muscle groups', () {
    final chest = workout('chest', const <String>['chest']);
    final chestAgain = workout('chest-2', const <String>['chest']);
    final legs = workout('legs', const <String>['quadriceps']);

    final selection = selectDiverseWorkouts(
      workouts: <Workout>[chest, chestAgain, legs],
      count: 2,
    );

    expect(selection.map((Workout item) => item.id), <String>['chest', 'legs']);
  });

  test(
    'single exercise spin draws a random candidate instead of the first',
    () {
      final Workout chest = workout('chest-many-muscles', const <String>[
        'chest',
        'triceps',
        'front shoulders',
        'abs',
      ]);
      final Workout calves = workout('calves-only', const <String>['calves']);

      final Set<String> drawnIds = <String>{
        for (int seed = 0; seed < 30; seed++)
          selectWorkoutsForSpin(
            workouts: <Workout>[chest, calves],
            count: 1,
            random: Random(seed),
          ).single.id,
      };

      expect(drawnIds, <String>{'chest-many-muscles', 'calves-only'});
    },
  );

  test('spin candidates include -0.30 and +0.15 boundaries', () {
    final List<Workout> matches = workoutsForUserIntensity(
      workouts: <Workout>[
        workout('too-easy', const <String>['chest'], impactScore: 0.199),
        workout('lower-boundary', const <String>['chest'], impactScore: 0.2),
        workout('upper-boundary', const <String>['chest'], impactScore: 0.65),
        workout('above-boundary', const <String>['chest'], impactScore: 0.651),
        workout('lower-match', const <String>['glutes'], impactScore: 0.4),
        workout('exact-match', const <String>['back'], impactScore: 0.5),
        workout('upper-match', const <String>['calves'], impactScore: 0.6),
        workout('too-hard', const <String>['abs'], impactScore: 0.8),
      ],
      intensityScore: 0.5,
    );

    expect(matches.map((Workout item) => item.id), <String>[
      'lower-boundary',
      'upper-boundary',
      'lower-match',
      'exact-match',
      'upper-match',
    ]);
  });

  test('high scores extend only the lower edge by one minus the score', () {
    List<double> pool(double score, List<double> impacts) =>
        workoutsForUserIntensity(
          workouts: [
            for (final value in impacts)
              workout('w$value', [], impactScore: value),
          ],
          intensityScore: score,
          upperTolerance: 0.02,
        ).map((w) => w.impactScore).toList();
    expect(pool(.85, [.549, .55, .87, .871]), [.55, .87]);
    expect(pool(.9, [.499, .5, .6, .92, .921]), [.5, .6, .92]);
    expect(pool(1, [.699, .7, 1]), [.7, 1]);
  });

  test(
    'free catalogue selection can include exercises in the expanded band',
    () {
      final near = workout('near', ['chest'], impactScore: .9);
      final easier = workout('easier', ['legs', 'back'], impactScore: .65);
      final outside = workout('outside', [
        'legs',
        'back',
        'arms',
      ], impactScore: .649);
      expect(
        freeWorkoutSelection([near, easier, outside], .9, workoutCount: 1),
        [easier],
      );
    },
  );

  test('daily spin deprioritizes recently trained muscles', () {
    final DateTime today = DateTime(2026, 8, 30);
    final ScheduledWorkout recentChest = ScheduledWorkout.fromBaseWorkout(
      workout('recent-chest', const <String>['chest']),
      <WorkoutStep>[
        WorkoutStep(
          timeOfDay: TimeOfDay.any,
          plannedUnits: 1,
          completedUnits: 1,
        ),
      ],
      1,
    )..scheduledDay = DateTime(2026, 8, 29);

    final List<Workout> prioritized = prioritizeWorkoutsForRecentVariety(
      workouts: <Workout>[
        workout('chest-again', const <String>['chest']),
        workout('legs', const <String>['quadriceps']),
      ],
      history: <ScheduledWorkout>[recentChest],
      now: today,
    );

    expect(prioritized.first.id, 'legs');
  });

  test('muscle filter is respected by diverse spin selection', () {
    final selection = selectDiverseWorkouts(
      workouts: <Workout>[
        workout('chest', const <String>['chest']),
        workout('legs', const <String>['quadriceps']),
      ],
      count: 2,
      muscleFilter: const <String>{'chest'},
    );

    expect(selection.map((Workout item) => item.id), <String>['chest']);
  });

  test('muscle exclusion uses workout tags instead of muscle groups', () {
    final List<Workout> selection = selectDiverseWorkouts(
      workouts: <Workout>[
        workout('tagged', <String>['chest'], tags: <String>['shoulders']),
        workout('muscle-only', <String>['shoulders']),
        workout('allowed', <String>['back']),
      ],
      count: 3,
      excludedTags: const <String>{'SHOULDERS'},
    );

    expect(selection.map((Workout item) => item.id), <String>[
      'muscle-only',
      'allowed',
    ]);
  });

  test('multiple selected muscle groups are rotated first', () {
    final selection = selectDiverseWorkouts(
      workouts: <Workout>[
        workout('chest-one', const <String>['chest', 'shoulders']),
        workout('chest-two', const <String>['chest', 'biceps']),
        workout('legs', const <String>['quadriceps']),
      ],
      count: 2,
      muscleFilter: const <String>{'chest', 'quadriceps'},
    );

    expect(selection.map((Workout item) => item.id), <String>[
      'chest-one',
      'legs',
    ]);
  });

  test('career, weekly and monthly milestones use workout history', () {
    final ScheduledWorkout completed = ScheduledWorkout.fromBaseWorkout(
      workout('milestone', const <String>['chest', 'quadriceps']),
      <WorkoutStep>[
        WorkoutStep(
          timeOfDay: TimeOfDay.any,
          plannedUnits: 1,
          completedUnits: 1,
          actualValue: 100,
        ),
      ],
      1,
    )..scheduledDay = DateTime.now();

    final states = buildMilestoneStates(<ScheduledWorkout>[completed]);

    expect(
      states
          .firstWhere((state) => state.definition.id == 'first_workout')
          .reached,
      isTrue,
    );
    expect(
      states.firstWhere((state) => state.definition.id == 'reps_100').reached,
      isTrue,
    );
    expect(
      states
          .firstWhere((state) => state.definition.id == 'week_days_3')
          .current,
      1,
    );
  });

  test('new and pending milestones are always returned for celebration', () {
    final ScheduledWorkout completed = ScheduledWorkout.fromBaseWorkout(
      workout('celebration', const <String>['chest']),
      <WorkoutStep>[
        WorkoutStep(
          timeOfDay: TimeOfDay.any,
          plannedUnits: 1,
          completedUnits: 1,
          actualValue: 100,
        ),
      ],
      1,
    )..scheduledDay = DateTime.now();
    final List<MilestoneState> reached = buildMilestoneStates(
      <ScheduledWorkout>[completed],
    ).where((MilestoneState state) => state.reached).toList();

    expect(
      milestonesRequiringCelebration(reached, const <String, bool>{}),
      reached,
    );
    expect(
      milestonesRequiringCelebration(reached, <String, bool>{
        reached.first.storageId: true,
        for (final MilestoneState state in reached.skip(1))
          state.storageId: false,
      }),
      <MilestoneState>[reached.first],
    );
  });

  testWidgets('round list stays within a narrow phone layout', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final scheduled = ScheduledWorkout.fromBaseWorkout(
      workout('Kneeling Lean Back', const <String>['quadriceps']),
      List<WorkoutStep>.generate(
        3,
        (_) => WorkoutStep(
          timeOfDay: TimeOfDay.any,
          plannedUnits: 1,
          completedUnits: 0,
        ),
      ),
      3,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: const Color(0xFF0D376D),
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: WorkoutRoundsList(workout: scheduled),
          ),
        ),
      ),
    );

    expect(find.text('DEINE RUNDEN'), findsOneWidget);
    expect(find.text('START'), findsOneWidget);
    expect(find.text('GESPERRT'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings page uses an in-page header without an app bar', (
    WidgetTester tester,
  ) async {
    final previousUser = globals.userData;
    addTearDown(() => globals.userData = previousUser);
    globals.userData = UserData.fromJson({'spinReminderTime': ''});

    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    await tester.pump();

    expect(find.text('Einstellungen'), findsOneWidget);
    expect(find.text('Tagesaufgaben-Erinnerung'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isFalse);
    expect(find.text('Erinnerungszeit'), findsNothing);
    expect(find.textContaining('0-1'), findsNothing);
    expect(find.byType(AppBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the time picker opens at the saved reminder time', (
    tester,
  ) async {
    final previousUser = globals.userData;
    addTearDown(() => globals.userData = previousUser);
    globals.userData = UserData.fromJson({'spinReminderTime': '8:5'});

    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
    expect(find.text('08:05 Uhr'), findsOneWidget);
    await tester.tap(find.text('Erinnerungszeit'));
    await tester.pumpAndSettle();

    final picker = tester.widget<TimePickerDialog>(
      find.byType(TimePickerDialog),
    );
    expect(picker.initialTime.hour, 8);
    expect(picker.initialTime.minute, 5);
    expect(tester.takeException(), isNull);
  });

  testWidgets('anamnesis presents one focused question at a time', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final questionnaire = AnamnesisQuestionnaire(
      entries: <QuestionnaireEntry>[
        QuestionnaireEntry(
          questionTitle: 'Alltag',
          questionText: 'Wie aktiv bist Du?',
          responseOptions: <QuestionnaireResponseOption>[
            QuestionnaireResponseOption(
              optionText: 'Eher ruhig',
              optionValue: 0.2,
            ),
            QuestionnaireResponseOption(
              optionText: 'Sehr aktiv',
              optionValue: 0.8,
            ),
          ],
        ),
        QuestionnaireEntry(
          questionTitle: 'Kraft',
          questionText: 'Wie fühlst Du Dich?',
          responseOptions: <QuestionnaireResponseOption>[
            QuestionnaireResponseOption(
              optionText: 'Einsteiger',
              optionValue: 0.2,
            ),
            QuestionnaireResponseOption(
              optionText: 'Trainiert',
              optionValue: 0.8,
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AnamnesisQuestionnaireFlow(
          questionnaire: questionnaire,
          userId: 'test-user',
        ),
      ),
    );
    expect(find.text('Willkommen bei RIZE'), findsOneWidget);
    expect(find.text("LOS GEHT'S"), findsOneWidget);
    expect(find.textContaining('Ich freue mich darauf'), findsOneWidget);
    expect(find.text('– Coach Flo'), findsOneWidget);
    expect(
      find.text('„Das Geheimnis des Erfolgs ist anzufangen.“'),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('coach-flo-welcome')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<PopScope<Object?>>(
            find.byKey(const ValueKey<String>('onboarding-pop-scope')),
          )
          .canPop,
      isFalse,
    );
    expect(find.text('Wie aktiv bist Du?'), findsNothing);
    await tester.tap(find.text("LOS GEHT'S"));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<PopScope<Object?>>(
            find.byKey(const ValueKey<String>('onboarding-pop-scope')),
          )
          .canPop,
      isFalse,
    );
    expect(find.text('Wie aktiv bist Du?'), findsOneWidget);
    expect(find.text('Wie fühlst Du Dich?'), findsNothing);
    await tester.tap(find.text('Sehr aktiv'));
    await tester.pump();
    await tester.tap(find.text('WEITER'));
    await tester.pumpAndSettle();
    expect(find.text('Wie fühlst Du Dich?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('onboarding score applies weights, pause multiplier and age cap', () {
    QuestionnaireResponseOption option(double value, {double? multiplier}) =>
        QuestionnaireResponseOption(
          optionText: 'Antwort',
          optionValue: value,
          multiplier: multiplier,
        )..isSelected = true;

    final AnamnesisQuestionnaire questionnaire = AnamnesisQuestionnaire(
      entries: <QuestionnaireEntry>[
        QuestionnaireEntry(
          id: 'F1_age',
          role: 'safety_cap',
          input: 'number',
          questionTitle: 'Alter',
          questionText: 'Wie alt bist du?',
          responseOptions: <QuestionnaireResponseOption>[],
        )..numberAnswer = 65,
        QuestionnaireEntry(
          id: 'F2_capacity',
          role: 'score_primary',
          weightInScore: 0.55,
          questionTitle: 'Belastbarkeit',
          questionText: 'Wie belastbar bist du?',
          responseOptions: <QuestionnaireResponseOption>[option(0.88)],
        ),
        QuestionnaireEntry(
          id: 'F3_activity',
          role: 'score_secondary',
          weightInScore: 0.45,
          questionTitle: 'Aktivität',
          questionText: 'Wie aktiv bist du?',
          responseOptions: <QuestionnaireResponseOption>[option(0.80)],
        ),
        QuestionnaireEntry(
          id: 'F4_returnToActivity',
          role: 'safety_multiplier',
          questionTitle: 'Pause',
          questionText: 'Kommst du aus einer Pause?',
          responseOptions: <QuestionnaireResponseOption>[
            option(1, multiplier: 1),
          ],
        ),
      ],
    );

    expect(questionnaire.totalScore, 0.65);
  });

  testWidgets('onboarding accepts age as a number before select questions', (
    WidgetTester tester,
  ) async {
    final AnamnesisQuestionnaire questionnaire = AnamnesisQuestionnaire(
      entries: <QuestionnaireEntry>[
        QuestionnaireEntry(
          id: 'F1_age',
          order: 1,
          role: 'safety_cap',
          input: 'number',
          questionTitle: 'Alter',
          questionText: 'Wie alt bist du?',
          responseOptions: <QuestionnaireResponseOption>[],
        ),
        QuestionnaireEntry(
          id: 'F2_capacity',
          order: 2,
          role: 'score_primary',
          weightInScore: 0.55,
          questionTitle: 'Belastbarkeit',
          questionText: 'Wie belastbar bist du?',
          responseOptions: <QuestionnaireResponseOption>[
            QuestionnaireResponseOption(
              optionText: 'Gut belastbar',
              optionValue: 0.62,
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AnamnesisQuestionnaireFlow(
          questionnaire: questionnaire,
          userId: 'test-user',
        ),
      ),
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('start-onboarding')),
    );
    await tester.tap(find.text("LOS GEHT'S"));
    await tester.pumpAndSettle();
    expect(find.text('Wie alt bist du?'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);
    expect(find.text('WEITER'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '42');
    await tester.pump();
    await tester.tap(find.text('WEITER'));
    await tester.pumpAndSettle();

    expect(find.text('Wie belastbar bist du?'), findsOneWidget);
    expect(questionnaire.entries.first.numberAnswer, 42);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pro banner is a tappable upgrade entry point', (
    WidgetTester tester,
  ) async {
    bool tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProUpgradeBanner(availableCount: 6, onTap: () => tapped = true),
        ),
      ),
    );
    await tester.tap(find.text('Mehr Abwechslung mit RIZE Pro'));
    expect(tapped, isTrue);
  });

  testWidgets('Pro checkout offers monthly and yearly billing', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => TextButton(
              onPressed: () =>
                  showProUpgradeSheet(context, source: 'billing_test'),
              child: const Text('Abo öffnen'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abo öffnen'));
    await tester.pumpAndSettle();
    final SegmentedButton<ProBillingPeriod> billingSelector = tester.widget(
      find.byType(SegmentedButton<ProBillingPeriod>),
    );
    expect(
      billingSelector.style?.foregroundColor?.resolve(<WidgetState>{}),
      Colors.white,
    );
    expect(
      billingSelector.style?.foregroundColor?.resolve(<WidgetState>{
        WidgetState.selected,
      }),
      const Color(0xFF102F55),
    );
    final Container sheetBackground = tester.widget<Container>(
      find.byKey(const ValueKey<String>('pro-upgrade-sheet-background')),
    );
    expect(
      (sheetBackground.decoration! as BoxDecoration).color,
      const Color(0xFF102F55),
    );
    expect(find.text('RIZE PRO · 3,99 € / MONAT'), findsOneWidget);
    expect(
      find.text('Monatliche Verlängerung, wenn nicht gekündigt.'),
      findsOneWidget,
    );

    await tester.tap(find.text('JÄHRLICH'));
    await tester.pumpAndSettle();
    expect(find.text('RIZE PRO · 39,90 € / JAHR'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('milestone overview fits a mobile viewport', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          backgroundColor: Color(0xFF0D376D),
          body: SingleChildScrollView(
            child: MilestoneOverviewCard(history: <ScheduledWorkout>[]),
          ),
        ),
      ),
    );

    expect(find.text('Deine Meilensteine'), findsOneWidget);
    expect(find.text('Gesamt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
