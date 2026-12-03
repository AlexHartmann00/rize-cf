// Test the Firestore requests through the FlutterFire host channels.
// ignore_for_file: depend_on_referenced_packages, implementation_imports

import 'package:cloud_firestore_platform_interface/src/pigeon/messages.pigeon.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart'
    show setupFirebaseCoreMocks;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rize/firestore.dart';
import 'package:rize/types/user.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FirestoreTestCodec extends PigeonCodec {
  const _FirestoreTestCodec();

  @override
  Object? readValueOfType(int type, ReadBuffer buffer) {
    // Field paths are decoded by the host, so the Dart SDK only writes them.
    if (type != 192) return super.readValueOfType(type, buffer);
    return List.generate(readSize(buffer), (_) => readValue(buffer)).join('.');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a new account ignores a previous account’s device completion', () {
    SharedPreferences.setMockInitialValues({'anamnesisDone': true});
    final previousAccount = UserData.fromJson({
      'intensityScore': 0.5,
      'anamnesisCompleted': true,
    });
    final newAccount = UserData.fromJson({
      'intensityScore': 0.0,
      'anamnesisCompleted': false,
    });
    expect(previousAccount.anamnesisCompleted, isTrue);
    expect(newAccount.anamnesisCompleted, isFalse);
  });

  test('completed questionnaire stays completed with a zero score', () {
    final account = UserData.fromJson({
      'intensityScore': 0.0,
      'anamnesisCompleted': true,
    });
    expect(account.anamnesisCompleted, isTrue);
  });

  test('a legacy score does not count as a completed questionnaire', () {
    expect(
      UserData.fromJson({'intensityScore': 0.4}).anamnesisCompleted,
      isFalse,
    );
    expect(
      UserData.fromJson({'intensityScore': 0.0}).anamnesisCompleted,
      isFalse,
    );
  });

  test('explicit incomplete status takes precedence over the legacy score', () {
    expect(
      UserData.fromJson({
        'intensityScore': 0.4,
        'anamnesisCompleted': false,
      }).anamnesisCompleted,
      isFalse,
    );
  });

  test(
    'a saved legacy questionnaire restores the server flag at score zero',
    () async {
      setupFirebaseCoreMocks();
      await Firebase.initializeApp();

      const userId = 'legacy-account';
      final metadata = InternalSnapshotMetadata(
        hasPendingWrites: false,
        isFromCache: false,
      );
      final account = <String, Object?>{'intensityScore': 0.0};
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var historyReads = 0;

      void mock(String method, Future<Object?> Function(List<Object?>) handle) {
        final channel = BasicMessageChannel<Object?>(
          'dev.flutter.pigeon.cloud_firestore_platform_interface.FirebaseFirestoreHostApi.$method',
          const _FirestoreTestCodec(),
        );
        messenger.setMockDecodedMessageHandler(
          channel,
          (message) => handle(message as List<Object?>),
        );
        addTearDown(
          () => messenger.setMockDecodedMessageHandler(channel, null),
        );
      }

      mock('documentReferenceGet', (args) async {
        final request = args[1] as DocumentReferenceRequest;
        expect(request.path, 'users/$userId');
        expect(request.source, Source.server);
        return [
          InternalDocumentSnapshot(
            path: request.path,
            data: account,
            metadata: metadata,
          ),
        ];
      });
      mock('queryGet', (args) async {
        historyReads++;
        expect(args[1], 'userAnamnesis');
        final query = args[3] as InternalQueryParameters;
        expect(query.where, [
          ['userId', '==', userId],
        ]);
        expect(query.limit, 1);
        expect((args[4] as InternalGetOptions).source, Source.server);
        return [
          InternalQuerySnapshot(
            documents: [
              InternalDocumentSnapshot(
                path: 'userAnamnesis/old-response',
                data: {'userId': userId},
                metadata: metadata,
              ),
            ],
            documentChanges: [],
            metadata: metadata,
          ),
        ];
      });
      mock('documentReferenceSet', (args) async {
        final request = args[1] as DocumentReferenceRequest;
        expect(request.path, 'users/$userId');
        expect(request.option?.merge, isTrue);
        expect(request.data, {'anamnesisCompleted': true});
        account['anamnesisCompleted'] = true;
        return [null];
      });

      expect(await hasCompletedAnamnesis(userId), isTrue);
      expect(account, {'intensityScore': 0.0, 'anamnesisCompleted': true});
      expect(await hasCompletedAnamnesis(userId), isTrue);
      expect(historyReads, 1);
    },
  );
}
