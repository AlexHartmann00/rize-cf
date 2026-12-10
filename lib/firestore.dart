library;

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:rize/helpers/auth_service.dart';
import 'package:rize/helpers/progress_firestore_parser.dart';
import 'package:rize/types/anamnesis.dart';
import 'package:rize/types/config.dart' show IntensityLevel;
import 'package:rize/types/user.dart';
import 'package:rize/types/workout.dart';
import 'package:intl/intl.dart';
import 'package:rize/utils.dart' show Time;

Future<List<Workout>> loadWorkoutCollection() async {
  CollectionReference<Map<String, dynamic>> collection = FirebaseFirestore
      .instance
      .collection('workouts');

  QuerySnapshot<Map<String, dynamic>> snapshot = await collection.get();

  List<Workout> workouts = [];

  for (QueryDocumentSnapshot<Map<String, dynamic>> doc in snapshot.docs) {
    if (doc.data().isEmpty) continue;
    print('FS debug: ${doc.data()['type']}');
    workouts.add(Workout.fromJson(doc.data()));
  }

  return workouts;
}

Future<AnamnesisQuestionnaire> loadAnamnesisQuestionnaire() async {
  //Questionnaire entries are stored as auto ID documents in the anamnesisQuestions collection
  CollectionReference<Map<String, dynamic>> collection = FirebaseFirestore
      .instance
      .collection('anamnesisQuestions');

  QuerySnapshot<Map<String, dynamic>> snapshot = await collection.get();

  List<QuestionnaireEntry> entries = [];

  for (QueryDocumentSnapshot<Map<String, dynamic>> doc in snapshot.docs) {
    if (doc.data().isEmpty) continue;
    entries.add(QuestionnaireEntry.fromJson(doc.data()));
  }
  entries.sort(
    (QuestionnaireEntry first, QuestionnaireEntry second) =>
        first.order.compareTo(second.order),
  );

  return AnamnesisQuestionnaire(entries: entries);
}

Future<bool> hasCompletedAnamnesis(String userId) async {
  final database = FirebaseFirestore.instance;
  final user = database.collection('users').doc(userId);
  const server = GetOptions(source: Source.server);

  final account = await user.get(server);
  if (account.data()?['anamnesisCompleted'] == true) return true;

  // Older app versions saved the answers without a completion flag.
  final responses = await database
      .collection('userAnamnesis')
      .where('userId', isEqualTo: userId)
      .limit(1)
      .get(server);
  if (responses.docs.isEmpty) return false;

  await user.set({'anamnesisCompleted': true}, SetOptions(merge: true));
  return true;
}

Future<void> saveAnamnesisResponse(
  AnamnesisQuestionnaire questionnaire, {
  String? expectedUserId,
}) async {
  print('FB usage: Saving anamnesis response to Firestore');
  final userId = authServiceNotifier.value.currentUser?.uid;
  if (userId == null || (expectedUserId != null && userId != expectedUserId)) {
    throw StateError('The signed-in account changed during the questionnaire.');
  }
  final database = FirebaseFirestore.instance;
  final response = database.collection('userAnamnesis').doc();
  final user = database.collection('users').doc(userId);
  final score = questionnaire.totalScore;
  final timestamp = FieldValue.serverTimestamp();

  final answers = {
    'completionTime': timestamp,
    'responses': questionnaire.entries.map((entry) {
      final QuestionnaireResponseOption? selected = entry.selectedOption;
      return <String, dynamic>{
        'questionId': entry.id,
        'role': entry.role,
        'answerType': entry.input,
        'questionText': entry.questionText,
        'chosenResponseText': selected?.optionText,
        'chosenNumber': entry.numberAnswer,
        'questionScore': selected?.optionValue,
        'multiplier': selected?.multiplier,
      };
    }).toList(),
    'totalScore': score,
    'userId': userId,
  };

  await database.runTransaction((transaction) async {
    final account = await transaction.get(user);
    // Two devices can both have the questionnaire open before either saves it.
    if (account.data()?['anamnesisCompleted'] == true) return;

    transaction.set(response, answers);
    transaction.set(user, {
      'intensityScore': score,
      'anamnesisCompleted': true,
    }, SetOptions(merge: true));
    transaction.set(
      user.collection('scoreHistory').doc('anamnesis-${response.id}'),
      {'ts': timestamp, 'type': anamnesisScoreEventType, 'newScore': score},
    );
  });
}

// Future<void> updateUserIntensityScore(double intensityScore) async {
//   CollectionReference<Map<String, dynamic>> usersCollection = FirebaseFirestore
//       .instance
//       .collection('users');

//   //Create document if it does not exist
//   await usersCollection.doc(authServiceNotifier.value.currentUser!.uid).set({
//     'intensityScore': intensityScore,
//   }, SetOptions(merge: true));
// }

Future<void> createUserDocument(String userId) {
  print('FB usage: Creating user document in Firestore');
  final database = FirebaseFirestore.instance;
  final user = database.collection('users').doc(userId);
  return database.runTransaction((transaction) async {
    if ((await transaction.get(user)).exists) return;
    transaction.set(user, {'intensityScore': 0.0, 'anamnesisCompleted': false});
  });
}

Future<UserData> loadUserData(String userId) async {
  DocumentReference<Map<String, dynamic>> docRef = FirebaseFirestore.instance
      .collection('users')
      .doc(userId);

  DocumentSnapshot<Map<String, dynamic>> docSnap = await docRef.get();

  if (docSnap.exists && docSnap.data() != null) {
    return UserData.fromJson(docSnap.data()!);
  } else {
    // Return default UserData if no data exists
    return UserData(intensityScore: 0.0, spinReminderTime: null);
  }
}

Future<void> updateUserFCMToken(String? fcmToken) async {
  print('FB usage: Updating user FCM token in Firestore');
  String userId = authServiceNotifier.value.currentUser?.uid ?? '';
  if (userId.isEmpty) return;

  CollectionReference<Map<String, dynamic>> usersCollection = FirebaseFirestore
      .instance
      .collection('users');

  await usersCollection.doc(userId).update({'fcmToken': fcmToken});
}

Future<DocumentReference<Map<String, dynamic>>?> uploadWorkoutToServer(
  ScheduledWorkout workout,
) async {
  final String userId = authServiceNotifier.value.currentUser?.uid ?? '';
  if (userId.isEmpty) return null;
  final DateTime now = workout.scheduledDay ??= DateTime.now();
  final Map<String, dynamic> jsonData = workout.toJson()
    ..addAll(<String, dynamic>{
      'scheduledAt': Timestamp.fromDate(now),
      'dayKey': DateFormat('yyyy-MM-dd').format(now),
      'updatedAt': FieldValue.serverTimestamp(),
      'schemaVersion': 2,
    });
  final CollectionReference<Map<String, dynamic>> history = FirebaseFirestore
      .instance
      .collection('users')
      .doc(userId)
      .collection('workoutHistory');
  final bool isNewSession = workout.historyId == null;
  final DocumentReference<Map<String, dynamic>> reference = isNewSession
      ? history.doc()
      : history.doc(workout.historyId);
  workout.historyId = reference.id;
  jsonData['historyId'] = reference.id;
  if (isNewSession) jsonData['createdAt'] = FieldValue.serverTimestamp();
  await reference.set(jsonData, SetOptions(merge: true));
  return reference;
}

/// Only one device announces an earned ring for this account and calendar day.
Future<bool> claimRescueRingNotice(String userId, DateTime day) {
  final store = FirebaseFirestore.instance;
  final user = store.collection('users').doc(userId);
  final dayKey = DateFormat('yyyy-MM-dd').format(day);
  return store.runTransaction((transaction) async {
    final snapshot = await transaction.get(user);
    final lastDay = snapshot.data()?['lastRescueRingNoticeDay'];
    if (lastDay is String && lastDay.compareTo(dayKey) >= 0) return false;
    transaction.set(user, {
      'lastRescueRingNoticeDay': dayKey,
    }, SetOptions(merge: true));
    return true;
  });
}

Future<List<ScheduledWorkout>> loadWorkoutHistoryFromServer() async {
  String userId = authServiceNotifier.value.currentUser?.uid ?? '';

  QuerySnapshot<Map<String, dynamic>> snapshot = await FirebaseFirestore
      .instance
      .collection('users')
      .doc(userId)
      .collection('workoutHistory')
      .get();

  // Share date fallbacks and malformed-record handling with the progress page.
  // A single legacy record must not suppress every milestone celebration.
  return parseWorkoutHistory(
    snapshot.docs,
  ).map((entry) => entry.workout).toList(growable: false);
}

Future<List<IntensityLevel>> loadIntensityLevels() async {
  DocumentReference<Map<String, dynamic>> docRef = FirebaseFirestore.instance
      .collection('config')
      .doc('intensityLevels');
  DocumentSnapshot<Map<String, dynamic>> docSnap = await docRef.get();
  List<IntensityLevel> levels = [];
  if (docSnap.exists && docSnap.data() != null) {
    Map<String, dynamic> data = docSnap.data()!;
    for (MapEntry entry in data.entries) {
      levels.add(IntensityLevel.fromJson(entry.value));
    }
  }

  return levels;
}

Future<DailyWorkoutPlan?> loadDailyWorkoutPlan() async {
  String userId = authServiceNotifier.value.currentUser?.uid ?? '';
  if (userId.isEmpty) return null;

  final String dayKey = DateFormat('yyyy-MM-dd').format(DateTime.now());
  final QuerySnapshot<Map<String, dynamic>> snapshot = await FirebaseFirestore
      .instance
      .collection('users')
      .doc(userId)
      .collection('workoutHistory')
      .where('dayKey', isEqualTo: dayKey)
      .get();

  final List<ScheduledWorkout> workouts = <ScheduledWorkout>[];
  for (final doc in snapshot.docs) {
    final ScheduledWorkout workout = ScheduledWorkout.fromJson(doc.data());
    workout.historyId = doc.id;
    workout.scheduledDay ??= DateTime.now();
    workouts.add(workout);
  }
  workouts.sort(_compareDailyPlanWorkouts);
  // Read the old date-keyed document during the migration period.
  if (workouts.isEmpty) {
    final legacy = await FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .collection('workoutHistory')
        .doc(dayKey)
        .get();
    if (legacy.data() != null) {
      final workout = ScheduledWorkout.fromJson(legacy.data()!);
      workout.historyId = legacy.id;
      workout.scheduledDay = DateTime.now();
      workouts.add(workout);
    }
  }
  if (workouts.isEmpty) return null;
  final String planId = workouts.first.planId ?? 'legacy-$dayKey';
  return DailyWorkoutPlan(id: planId, workouts: workouts);
}

int _compareDailyPlanWorkouts(ScheduledWorkout first, ScheduledWorkout second) {
  final int? firstPosition = first.planPosition;
  final int? secondPosition = second.planPosition;
  if (firstPosition != null && secondPosition != null) {
    final int positionComparison = firstPosition.compareTo(secondPosition);
    if (positionComparison != 0) return positionComparison;
  } else if (firstPosition != null) {
    return -1;
  } else if (secondPosition != null) {
    return 1;
  }
  return (first.historyId ?? '').compareTo(second.historyId ?? '');
}

Future<void> updateSpinReminderTime(Time? newTime) async {
  print('FB usage: Updating spin reminder time');
  String userId = authServiceNotifier.value.currentUser?.uid ?? '';

  await FirebaseFirestore.instance.collection('users').doc(userId).update({
    'spinReminderTime': newTime != null
        ? '${newTime.hour}:${newTime.minute}'
        : null,
  });
}
