library;

import 'package:flutter/foundation.dart';
import 'package:rize/types/config.dart' show IntensityLevel;
import 'package:rize/types/user.dart';
import 'package:rize/types/workout.dart';

late List<Workout> workoutLibrary;
DailyWorkoutPlan? dailyWorkoutPlan;
int navBarIndex = 0;

final _currentUserData = ValueNotifier<UserData?>(null);
ValueListenable<UserData?> get currentUserData => _currentUserData;

UserData? get userData => _currentUserData.value;
set userData(UserData? data) => _currentUserData.value = data;

String? authenticatedUserId;

List<IntensityLevel> intensityLevels = [];
