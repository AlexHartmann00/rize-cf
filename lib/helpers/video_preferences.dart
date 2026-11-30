import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _autoplayKey = 'videoAutoplay.v1';
final videoAutoplay = ValueNotifier<bool>(true);

Future<void> loadVideoPreferences() async {
  final preferences = await SharedPreferences.getInstance();
  videoAutoplay.value = preferences.getBool(_autoplayKey) ?? true;
}

Future<void> setVideoAutoplay(bool enabled) async {
  final preferences = await SharedPreferences.getInstance();
  if (!await preferences.setBool(_autoplayKey, enabled)) {
    throw StateError('Video preference could not be saved');
  }
  videoAutoplay.value = enabled;
}
