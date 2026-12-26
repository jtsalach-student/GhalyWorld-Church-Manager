import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:church_manager/core/offline/local_database.dart';
import 'package:church_manager/core/offline/local_payload_cipher.dart';
import 'package:church_manager/core/providers/app_providers.dart';
import 'package:church_manager/core/services/api_client.dart';

class _MemoryPayloadKeyStore implements LocalPayloadKeyStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

class _MemorySessionTokenStore implements SessionTokenStore {
  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String value) async => token = value;

  @override
  Future<void> delete() async => token = null;
}

class _OfflineApiClient extends ChurchApiClient {
  _OfflineApiClient() : super(getIdToken: () async => null);

  @override
  Future<Map<String, dynamic>> postJson(
    String path, {
    String? tenantId,
    Map<String, dynamic>? body,
  }) async {
    throw const ApiException(
      statusCode: 0,
      code: 'NETWORK_UNREACHABLE',
      message: 'Test network unavailable.',
      isNetworkError: true,
    );
  }
}

class _SessionRestoreApiClient extends ChurchApiClient {
  _SessionRestoreApiClient()
    : super(getIdToken: () async => 'stored-neon-token');

  @override
  Future<Map<String, dynamic>> getJson(
    String path, {
    String? tenantId,
    Map<String, String>? query,
  }) async {
    if (path == '/auth/session') {
      return {
        'user': {
          'uid': 'restored-user',
          'email': 'pastor@church.org',
          'displayName': 'Pastor',
        },
      };
    }
    if (path == '/workspaces') return {'workspaces': <dynamic>[]};
    throw StateError('Unexpected API path: $path');
  }
}

void main() {
  test('signUpUser fails closed when the Neon API is unavailable', () async {
    final db = AppLocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final container = ProviderContainer(
      overrides: [
        localDatabaseProvider.overrideWithValue(db),
        sessionTokenStorageProvider.overrideWithValue(
          _MemorySessionTokenStore(),
        ),
        apiClientProvider.overrideWithValue(_OfflineApiClient()),
      ],
    );
    addTearDown(container.dispose);

    final auth = container.read(authSessionProvider.notifier);
    await expectLater(
      auth.signUpUser(
        displayName: 'Senior Pastor',
        email: 'pastor@church.org',
        phoneE164: '+233200000001',
        password: 'CorrectPassword123!',
      ),
      throwsA(isA<ApiException>()),
    );
    expect(container.read(authSessionProvider).isAuthenticated, isFalse);
    expect(await db.findLocalAccountByEmail('pastor@church.org'), isNull);
  });

  test(
    'restores a persisted Neon session and clears the initializing state',
    () async {
      final tokenStore = _MemorySessionTokenStore()
        ..token = 'stored-neon-token';
      final container = ProviderContainer(
        overrides: [
          sessionTokenStorageProvider.overrideWithValue(tokenStore),
          apiClientProvider.overrideWithValue(_SessionRestoreApiClient()),
        ],
      );
      addTearDown(container.dispose);

      final restored = Completer<AuthSessionState>();
      final subscription = container.listen(authSessionProvider, (
        previous,
        next,
      ) {
        if (!next.isInitializing && next.uid == 'restored-user') {
          restored.complete(next);
        }
      });
      addTearDown(subscription.close);

      final state = await restored.future.timeout(const Duration(seconds: 2));
      expect(state.isAuthenticated, isTrue);
      expect(state.uid, 'restored-user');
      expect(state.neonAuthToken, 'stored-neon-token');
      expect(tokenStore.token, 'stored-neon-token');
    },
  );

  test('an unauthorized response clears the expired Neon session', () async {
    final tokenStore = _MemorySessionTokenStore();
    final db = AppLocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        localDatabaseProvider.overrideWithValue(db),
        sessionTokenStorageProvider.overrideWithValue(tokenStore),
      ],
    );
    addTearDown(container.dispose);

    final auth = container.read(authSessionProvider.notifier);
    await Future<void>.delayed(Duration.zero);
    tokenStore.token = 'expired-neon-token';
    auth.setSessionForTesting(
      const AuthSessionState(
        isAuthenticated: true,
        uid: 'expired-user',
        email: 'pastor@church.org',
        neonAuthToken: 'expired-neon-token',
        activeTenantId: 'tenant-1',
      ),
    );

    await Future.wait([
      auth.handleUnauthorizedResponse(),
      auth.handleUnauthorizedResponse(),
    ]);

    expect(tokenStore.token, isNull);
    expect(container.read(authSessionProvider).isAuthenticated, isFalse);
    expect(container.read(authSessionProvider).activeTenantId, isNull);
  });

  test('purgeAllUserData wipes all tenants for signed-out user and preserves other users', () async {
    final db = AppLocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await db.putSnapshot(
      cacheKey: 'k1',
      tenantId: 't1',
      userUid: 'u1',
      payload: {'a': 1},
    );
    await db.putSnapshot(
      cacheKey: 'k2',
      tenantId: 't2',
      userUid: 'u1',
      payload: {'b': 2},
    );
    await db.putSnapshot(
      cacheKey: 'k3',
      tenantId: 't1',
      userUid: 'u2',
      payload: {'c': 3},
    );
    await db.enqueueOutbox(
      clientActionId: 'act-u1',
      tenantId: 't2',
      userUid: 'u1',
      actionType: 'finance_entry',
      endpointPath: '/finance/entries',
      payload: {'amountMajor': '50.00'},
    );

    await db.purgeAllUserData(userUid: 'u1');

    expect(
      await db.getSnapshot(cacheKey: 'k1', tenantId: 't1', userUid: 'u1'),
      isNull,
    );
    expect(
      await db.getSnapshot(cacheKey: 'k2', tenantId: 't2', userUid: 'u1'),
      isNull,
    );
    expect(await db.listOutbox(tenantId: 't2', userUid: 'u1'), isEmpty);
    expect(
      (await db.getSnapshot(
        cacheKey: 'k3',
        tenantId: 't1',
        userUid: 'u2',
      ))?['c'],
      3,
    );
  });

  test(
    'legacy cached payloads are encrypted on migration and remain readable',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'church-manager-local-data-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final databaseFile = File('${directory.path}/local.sqlite');

      final legacyDb = AppLocalDatabase(NativeDatabase(databaseFile));
      await legacyDb.putSnapshot(
        cacheKey: 'member-profile',
        tenantId: 'tenant-1',
        userUid: 'user-1',
        payload: {'note': 'private pastoral detail'},
      );
      await legacyDb.close();

      final keyStore = _MemoryPayloadKeyStore();
      final encryptedDb = AppLocalDatabase(
        NativeDatabase(databaseFile),
        payloadCipher: LocalPayloadCipher(keyStore: keyStore),
      );
      addTearDown(encryptedDb.close);

      final restored = await encryptedDb.getSnapshot(
        cacheKey: 'member-profile',
        tenantId: 'tenant-1',
        userUid: 'user-1',
      );
      expect(restored?['note'], 'private pastoral detail');

      final storedPayload = await encryptedDb
          .customSelect('SELECT payload_json FROM cached_snapshots LIMIT 1')
          .getSingle();
      final encryptedValue = storedPayload.read<String>('payload_json');
      expect(encryptedValue, startsWith('enc:v1:'));
      expect(encryptedValue, isNot(contains('private pastoral detail')));
      expect(keyStore.values, isNotEmpty);
    },
  );

  test('local service money is stored as exact integer minor units', () async {
    final db = AppLocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await db.saveLocalServiceStats(
      tenantId: 'tenant-1',
      activityId: 'activity-1',
      serviceDate: '2026-05-01',
      attendeesAbove12: 10,
      attendeesBelow12: 2,
      totalAttendance: 12,
      newConverts: 0,
      firstTimers: 1,
      titheAmount: 1200.50,
      offeringAmount: 920.25,
    );
    final stored = await db
        .customSelect(
          'SELECT tithe_amount_minor, offering_amount_minor FROM local_service_stats_minor LIMIT 1',
        )
        .getSingle();
    expect(stored.read<int>('tithe_amount_minor'), 120050);
    expect(stored.read<int>('offering_amount_minor'), 92025);
    await expectLater(
      db.saveLocalServiceStats(
        tenantId: 'tenant-1',
        activityId: 'activity-2',
        serviceDate: '2026-05-01',
        attendeesAbove12: 1,
        attendeesBelow12: 0,
        totalAttendance: 1,
        newConverts: 0,
        firstTimers: 0,
        titheAmount: 1.005,
        offeringAmount: 0,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });
}
