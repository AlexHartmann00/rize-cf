import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rize/audio_player.dart';
import 'package:rize/helpers/workout_countdown_sound.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'iOS uses the silent-aware audio category on every timer start',
    () async {
      final previousPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);
      final temp = await Directory.systemTemp.createTemp('rize-timer-test-');
      addTearDown(() => temp.delete(recursive: true));

      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      void mock(String name, Future<Object?> Function(MethodCall) handle) {
        final channel = MethodChannel(name);
        messenger.setMockMethodCallHandler(channel, handle);
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      }

      final calls = <MethodCall>[];
      mock('xyz.luan/audioplayers.global', (_) async => null);
      mock('xyz.luan/audioplayers.global/events', (_) async => null);
      mock('plugins.flutter.io/path_provider', (_) async => temp.path);
      mock('xyz.luan/audioplayers', (call) async {
        calls.add(call);
        final playerId = call.arguments['playerId'];
        final events = 'xyz.luan/audioplayers/events/$playerId';
        if (call.method == 'create') mock(events, (_) async => null);
        final event = switch (call.method) {
          'setSourceUrl' => {'event': 'audio.onPrepared', 'value': true},
          'seek' => {'event': 'audio.onSeekComplete'},
          _ => null,
        };
        if (event != null) {
          await messenger.handlePlatformMessage(
            events,
            const StandardMethodCodec().encodeSuccessEnvelope(event),
            (_) {},
          );
        }
        return null;
      });

      for (final position in [Duration.zero, const Duration(seconds: 1)]) {
        calls.clear();
        await playTimerSound(position: position);
        final config = calls.singleWhere(
          (call) => call.method == 'setAudioContext',
        );
        expect(config.arguments['category'], 'ambient');
        expect(
          calls.map((call) => call.method),
          containsAllInOrder(['setAudioContext', 'resume']),
        );
        await stopTimerSound();
      }
    },
  );

  test('plays only during the last three seconds and stops at zero', () async {
    final events = <String>[];
    final sound = WorkoutCountdownSound(
      play: (position) async {
        events.add('play:${position.inSeconds}');
      },
      stop: () async {
        events.add('stop');
      },
    );
    for (final remaining in [10, 9, 8, 7, 6, 5, 4]) {
      await sound.update(remainingSeconds: remaining, active: true);
    }
    expect(events, isEmpty);
    await sound.update(remainingSeconds: 3, active: true);
    expect(events, ['play:0']);
    await sound.update(remainingSeconds: 2, active: true);
    await sound.update(remainingSeconds: 1, active: true);
    expect(events, ['play:0']);
    await sound.update(remainingSeconds: 0, active: true);
    expect(events, ['play:0', 'stop']);
    await sound.update(remainingSeconds: 0, active: false);
    expect(events, ['play:0', 'stop']);
  });

  test(
    'pause stops playback and resume aligns to the remaining time',
    () async {
      final events = <String>[];
      final sound = WorkoutCountdownSound(
        play: (position) async {
          events.add('play:${position.inSeconds}');
        },
        stop: () async {
          events.add('stop');
        },
      );
      await sound.update(remainingSeconds: 3, active: true);
      await sound.update(remainingSeconds: 2, active: true);
      await sound.update(remainingSeconds: 2, active: false);
      expect(events, ['play:0', 'stop']);
      await sound.update(remainingSeconds: 2, active: true);
      expect(events, ['play:0', 'stop', 'play:1']);
      await sound.update(remainingSeconds: 1, active: true);
      await sound.update(remainingSeconds: 0, active: true);
      expect(events.last, 'stop');
    },
  );

  test(
    'short timers and each new side start at the correct sound position',
    () async {
      final positions = <Duration>[];
      final sound = WorkoutCountdownSound(
        play: (position) async {
          positions.add(position);
        },
        stop: () async {},
      );
      await sound.update(remainingSeconds: 2, active: true);
      await sound.update(remainingSeconds: 0, active: false);
      await sound.update(remainingSeconds: 3, active: true);
      expect(positions, [const Duration(seconds: 1), Duration.zero]);
    },
  );

  test(
    'leaving during a delayed start still stops the sound afterwards',
    () async {
      final started = Completer<void>();
      final events = <String>[];
      final sound = WorkoutCountdownSound(
        play: (_) async {
          events.add('play');
          await started.future;
        },
        stop: () async {
          events.add('stop');
        },
      );
      final playing = sound.update(remainingSeconds: 3, active: true);
      await Future<void>.delayed(Duration.zero);
      final leaving = sound.update(remainingSeconds: 0, active: false);
      started.complete();
      await Future.wait([playing, leaving]);
      expect(events, ['play', 'stop']);
    },
  );
}
