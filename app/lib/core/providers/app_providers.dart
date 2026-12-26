import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

import '../models/app_models.dart';
import '../offline/local_database.dart';
import '../services/api_client.dart';

final localDatabaseProvider = Provider<AppLocalDatabase>((ref) {
  final db = AppLocalDatabase.persistent();
  ref.onDispose(db.close);
  return db;
});

abstract interface class SessionTokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> delete();
}

class SecureSessionTokenStore implements SessionTokenStore {
  static const _tokenStorageKey = 'neon_auth_session_token';
  final FlutterSecureStorage _storage;

  SecureSessionTokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<String?> read() => _storage.read(key: _tokenStorageKey);

  @override
  Future<void> write(String token) =>
      _storage.write(key: _tokenStorageKey, value: token);

  @override
  Future<void> delete() => _storage.delete(key: _tokenStorageKey);
}

final sessionTokenStorageProvider = Provider<SessionTokenStore>(
  (ref) => SecureSessionTokenStore(),
);

class AppPreferencesState {
  final bool darkMode;
  final bool reduceMotion;
  final bool reduceVisualEffects;
  final bool highContrast;
  final bool soundEnabled;
  final double textScalePref;

  const AppPreferencesState({
    this.darkMode = false,
    this.reduceMotion = false,
    this.reduceVisualEffects = false,
    this.highContrast = false,
    this.soundEnabled = false,
    this.textScalePref = 1.0,
  });

  AppPreferencesState copyWith({
    bool? darkMode,
    bool? reduceMotion,
    bool? reduceVisualEffects,
    bool? highContrast,
    bool? soundEnabled,
    double? textScalePref,
  }) {
    return AppPreferencesState(
      darkMode: darkMode ?? this.darkMode,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      reduceVisualEffects: reduceVisualEffects ?? this.reduceVisualEffects,
      highContrast: highContrast ?? this.highContrast,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      textScalePref: textScalePref ?? this.textScalePref,
    );
  }
}

final appPreferencesProvider =
    NotifierProvider<AppPreferencesNotifier, AppPreferencesState>(
      AppPreferencesNotifier.new,
    );

class AppPreferencesNotifier extends Notifier<AppPreferencesState> {
  @override
  AppPreferencesState build() => const AppPreferencesState();

  void setDarkMode(bool v) => state = state.copyWith(darkMode: v);
  void toggleDarkMode() => state = state.copyWith(darkMode: !state.darkMode);
  void setReduceMotion(bool v) => state = state.copyWith(reduceMotion: v);
  void setReduceVisualEffects(bool v) =>
      state = state.copyWith(reduceVisualEffects: v);
  void setHighContrast(bool v) => state = state.copyWith(highContrast: v);
  void setSoundEnabled(bool v) => state = state.copyWith(soundEnabled: v);
  void setTextScale(double v) =>
      state = state.copyWith(textScalePref: v.clamp(0.85, 1.5));
}

/// Controls hiding floating bottom navigation during soft keyboard open or live calls.
final hideBottomNavProvider = NotifierProvider<HideBottomNavNotifier, bool>(
  HideBottomNavNotifier.new,
);

class HideBottomNavNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setHidden(bool hidden) => state = hidden;
}

final apiClientProvider = Provider<ChurchApiClient>((ref) {
  return ChurchApiClient(
    getIdToken: () async {
      final neonToken = ref.read(authSessionProvider).neonAuthToken;
      return neonToken?.isNotEmpty == true ? neonToken : null;
    },
    onUnauthorized: () =>
        ref.read(authSessionProvider.notifier).handleUnauthorizedResponse(),
  );
});

class AuthSessionState {
  final bool isAuthenticated;
  final String? uid;
  final String? email;
  final String? displayName;
  final String? neonAuthToken;
  final List<WorkspaceMembership> workspaces;
  final String? activeTenantId;
  final TenantContextModel? tenantContext;
  final String? selectedBranchId;
  final String? selectedGroupId;
  final bool dailyChecklistComplete;
  final bool isInitializing;
  final String? sessionRestoreError;

  const AuthSessionState({
    this.isAuthenticated = false,
    this.uid,
    this.email,
    this.displayName,
    this.neonAuthToken,
    this.workspaces = const [],
    this.activeTenantId,
    this.tenantContext,
    this.selectedBranchId,
    this.selectedGroupId,
    this.dailyChecklistComplete = false,
    this.isInitializing = false,
    this.sessionRestoreError,
  });

  AuthSessionState copyWith({
    bool? isAuthenticated,
    String? uid,
    String? email,
    String? displayName,
    String? neonAuthToken,
    List<WorkspaceMembership>? workspaces,
    String? activeTenantId,
    TenantContextModel? tenantContext,
    String? selectedBranchId,
    String? selectedGroupId,
    bool? dailyChecklistComplete,
    bool? isInitializing,
    String? sessionRestoreError,
    bool clearSelectedBranch = false,
    bool clearSelectedGroup = false,
    bool clearSessionRestoreError = false,
  }) {
    return AuthSessionState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      uid: uid ?? this.uid,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      neonAuthToken: neonAuthToken ?? this.neonAuthToken,
      workspaces: workspaces ?? this.workspaces,
      activeTenantId: activeTenantId ?? this.activeTenantId,
      tenantContext: tenantContext ?? this.tenantContext,
      selectedBranchId: clearSelectedBranch
          ? null
          : (selectedBranchId ?? this.selectedBranchId),
      selectedGroupId: clearSelectedGroup
          ? null
          : (selectedGroupId ?? this.selectedGroupId),
      dailyChecklistComplete:
          dailyChecklistComplete ?? this.dailyChecklistComplete,
      isInitializing: isInitializing ?? this.isInitializing,
      sessionRestoreError: clearSessionRestoreError
          ? null
          : (sessionRestoreError ?? this.sessionRestoreError),
    );
  }
}

final authSessionProvider =
    NotifierProvider<AuthSessionNotifier, AuthSessionState>(
      AuthSessionNotifier.new,
    );

class AuthSessionNotifier extends Notifier<AuthSessionState> {
  Future<void>? _sessionClearTask;

  @override
  AuthSessionState build() {
    Future<void>.microtask(_restoreSession);
    return const AuthSessionState(isInitializing: true);
  }

  Future<void> _restoreSession() async {
    String? token;
    try {
      token = await ref.read(sessionTokenStorageProvider).read();
    } catch (error) {
      if (!ref.mounted) return;
      debugPrint('[AuthSession] Secure token read failed: $error');
      state = const AuthSessionState(
        isInitializing: false,
        sessionRestoreError:
            'Secure session storage is unavailable. Please sign in again.',
      );
      return;
    }

    if (token == null || token.isEmpty) {
      if (ref.mounted) state = const AuthSessionState(isInitializing: false);
      return;
    }

    state = AuthSessionState(
      isAuthenticated: true,
      neonAuthToken: token,
      isInitializing: true,
    );
    try {
      final result = await ref.read(apiClientProvider).getJson('/auth/session');
      final user = (result['user'] as Map<String, dynamic>?) ?? const {};
      final uid = user['uid']?.toString() ?? '';
      if (uid.isEmpty) {
        throw const ApiException(
          statusCode: 502,
          code: 'INVALID_AUTH_RESPONSE',
          message: 'The authentication service returned an incomplete session.',
        );
      }
      state = AuthSessionState(
        isAuthenticated: true,
        uid: uid,
        email: user['email']?.toString(),
        displayName: user['displayName']?.toString(),
        neonAuthToken: token,
        isInitializing: true,
      );
      await refreshSession();
    } on ApiException catch (error) {
      if (!ref.mounted) return;
      if (error.statusCode == 401) {
        await ref.read(sessionTokenStorageProvider).delete();
        state = const AuthSessionState(isInitializing: false);
      } else {
        debugPrint(
          '[AuthSession] Session restore request failed (${error.code}).',
        );
        state = AuthSessionState(
          isInitializing: false,
          sessionRestoreError: 'Could not restore your session. Check your connection and sign in again.',
        );
      }
    } catch (error) {
      if (!ref.mounted) return;
      debugPrint('[AuthSession] Session restore failed: $error');
      state = const AuthSessionState(
        isInitializing: false,
        sessionRestoreError:
            'Could not restore your session. Please sign in again.',
      );
    }
  }

  Future<void> refreshSession({
    String? preferredTenantId,
    String? preferredBranchId,
  }) async {
    final neonToken = state.neonAuthToken;
    final hasNeon = neonToken != null && neonToken.isNotEmpty;
    if (!hasNeon) {
      state = const AuthSessionState();
      return;
    }

    final effectiveUid = state.uid ?? '';
    final effectiveEmail = state.email;
    final effectiveName = state.displayName;

    final client = ref.read(apiClientProvider);
    final res = await client.getJson('/workspaces');
    final rawWorkspaces = res['workspaces'] as List<dynamic>? ?? const [];
    final workspaces = rawWorkspaces
        .map((e) => WorkspaceMembership.fromJson(e as Map<String, dynamic>))
        .toList();

    final currentActive = state.activeTenantId;
    final nextTenantId =
        (preferredTenantId != null &&
            workspaces.any((w) => w.tenantId == preferredTenantId))
        ? preferredTenantId
        : (currentActive != null &&
              workspaces.any((w) => w.tenantId == currentActive))
        ? currentActive
        : (workspaces.isNotEmpty ? workspaces.first.tenantId : null);

    TenantContextModel? ctx;
    if (nextTenantId != null) {
      try {
        final ctxJson = await client.getJson(
          '/tenant/context',
          tenantId: nextTenantId,
        );
        if (!ref.mounted) return;
        ctx = TenantContextModel.fromJson(ctxJson);
      } on ApiException catch (e) {
        if (e.statusCode == 403) {
          await ref
              .read(localDatabaseProvider)
              .purgeTenantWorkspaceOnRevocation(
                tenantId: nextTenantId,
                userUid: effectiveUid,
              );
        }
        rethrow;
      }
    }

    if (!ref.mounted) return;
    final nextBranchId =
        (preferredBranchId != null &&
            (ctx?.branches.any((b) => b.id == preferredBranchId) ?? false))
        ? preferredBranchId
        : state.selectedBranchId;
    state = AuthSessionState(
      isAuthenticated: true,
      uid: effectiveUid,
      email: effectiveEmail,
      displayName: effectiveName,
      neonAuthToken: neonToken,
      workspaces: workspaces,
      activeTenantId: nextTenantId,
      tenantContext: ctx,
      selectedBranchId: nextBranchId,
      isInitializing: false,
    );
  }

  Future<void> applyNeonSessionAndRefresh({
    required String uid,
    required String email,
    required String displayName,
    required String token,
    String? preferredTenantId,
    String? preferredBranchId,
  }) async {
    await ref.read(sessionTokenStorageProvider).write(token);
    state = AuthSessionState(
      isAuthenticated: true,
      uid: uid,
      email: email,
      displayName: displayName,
      neonAuthToken: token,
    );
    await refreshSession(
      preferredTenantId: preferredTenantId,
      preferredBranchId: preferredBranchId,
    );
  }

  Future<void> selectWorkspace(String tenantId) async {
    final client = ref.read(apiClientProvider);
    final ctxJson = await client.getJson('/tenant/context', tenantId: tenantId);
    if (!ref.mounted) return;
    state = state.copyWith(
      activeTenantId: tenantId,
      tenantContext: TenantContextModel.fromJson(ctxJson),
      dailyChecklistComplete: false,
      clearSelectedBranch: true,
      clearSelectedGroup: true,
    );
    await ref.read(syncOutboxProvider.notifier).refreshOutbox();
  }

  void completeDailyChecklist() {
    state = state.copyWith(dailyChecklistComplete: true);
  }

  Future<void> reloadTenantContext() async {
    final tid = state.activeTenantId;
    if (tid == null) return;
    final ctxJson = await ref
        .read(apiClientProvider)
        .getJson('/tenant/context', tenantId: tid);
    if (!ref.mounted) return;
    state = state.copyWith(tenantContext: TenantContextModel.fromJson(ctxJson));
  }

  void updateLocalTenantContext(TenantContextModel ctx) {
    state = state.copyWith(tenantContext: ctx);
  }

  @visibleForTesting
  void setSessionForTesting(AuthSessionState next) {
    state = next;
  }

  void selectScope({String? branchId, String? groupId}) {
    state = state.copyWith(
      selectedBranchId: branchId,
      selectedGroupId: groupId,
      clearSelectedBranch: branchId == null,
      clearSelectedGroup: groupId == null,
    );
  }

  Future<void> signUpUser({
    required String displayName,
    required String email,
    required String phoneE164,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final cleanName = displayName.trim();
    final res = await ref
        .read(apiClientProvider)
        .postJson(
          '/auth/signup',
          body: {
            'displayName': cleanName,
            'email': normalizedEmail,
            'password': password,
          },
        );
    final userMap = (res['user'] as Map<String, dynamic>?) ?? const {};
    final token = res['token']?.toString() ?? '';
    final uid = userMap['uid']?.toString() ?? '';
    if (uid.isEmpty || token.isEmpty) {
      throw const ApiException(
        statusCode: 502,
        code: 'INVALID_AUTH_RESPONSE',
        message: 'The authentication service returned an incomplete session.',
      );
    }
    await ref.read(sessionTokenStorageProvider).write(token);
    if (!ref.mounted) return;
    state = AuthSessionState(
      isAuthenticated: true,
      uid: uid,
      email: userMap['email']?.toString() ?? normalizedEmail,
      displayName: userMap['displayName']?.toString() ?? cleanName,
      neonAuthToken: token,
    );
  }

  Future<void> signInUser({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final res = await ref
        .read(apiClientProvider)
        .postJson(
          '/auth/login',
          body: {'email': normalizedEmail, 'password': password},
        );
    final userMap = (res['user'] as Map<String, dynamic>?) ?? const {};
    final token = res['token']?.toString() ?? '';
    final uid = userMap['uid']?.toString() ?? '';
    if (uid.isEmpty || token.isEmpty) {
      throw const ApiException(
        statusCode: 502,
        code: 'INVALID_AUTH_RESPONSE',
        message: 'The authentication service returned an incomplete session.',
      );
    }
    await ref.read(sessionTokenStorageProvider).write(token);
    if (!ref.mounted) return;
    state = AuthSessionState(
      isAuthenticated: true,
      uid: uid,
      email: userMap['email']?.toString() ?? normalizedEmail,
      displayName: userMap['displayName']?.toString() ?? normalizedEmail,
      neonAuthToken: token,
    );
    await refreshSession();
  }

  Future<void> signOut() async {
    await _clearSession();
  }

  Future<void> handleUnauthorizedResponse() => _clearSession();

  Future<void> _clearSession() {
    final activeClear = _sessionClearTask;
    if (activeClear != null) return activeClear;

    final clearTask = _clearSessionData();
    _sessionClearTask = clearTask;
    return clearTask.whenComplete(() {
      if (identical(_sessionClearTask, clearTask)) {
        _sessionClearTask = null;
      }
    });
  }

  Future<void> _clearSessionData() async {
    await ref.read(sessionTokenStorageProvider).delete();
    final uid = state.uid;
    if (uid != null) {
      await ref.read(localDatabaseProvider).purgeAllUserData(userUid: uid);
    }
    if (!ref.mounted) return;
    state = const AuthSessionState();
    ref.read(syncOutboxProvider.notifier).reset();
  }
}

class SyncState {
  final bool isOnline;
  final bool isSyncing;
  final List<OutboxMutation> pendingItems;
  final String? lastSyncMessage;

  const SyncState({
    this.isOnline = true,
    this.isSyncing = false,
    this.pendingItems = const [],
    this.lastSyncMessage,
  });

  int get queuedCount => pendingItems
      .where((i) => i.status == 'queued' || i.status == 'syncing')
      .length;
  int get conflictCount => pendingItems
      .where((i) => i.status == 'conflict' || i.status == 'failed')
      .length;

  List<OutboxMutation> pendingForActivity(String activityId) {
    return pendingItems
        .where(
          (i) =>
              i.status != 'conflict' &&
              (i.endpointPath.contains(activityId) ||
                  i.payload['activityInstanceId'] == activityId),
        )
        .toList();
  }

  bool hasPendingForActivity(String activityId) =>
      pendingForActivity(activityId).isNotEmpty;
}

final syncOutboxProvider = NotifierProvider<SyncOutboxNotifier, SyncState>(
  SyncOutboxNotifier.new,
);

class SyncOutboxNotifier extends Notifier<SyncState> {
  static const _uuid = Uuid();

  @override
  SyncState build() => const SyncState();

  void reset() {
    state = const SyncState();
  }

  Future<void> refreshOutbox() async {
    final session = ref.read(authSessionProvider);
    if (session.uid == null || session.activeTenantId == null) {
      state = const SyncState();
      return;
    }
    final list = await ref
        .read(localDatabaseProvider)
        .listOutbox(tenantId: session.activeTenantId!, userUid: session.uid!);
    if (!ref.mounted) return;
    state = SyncState(
      isOnline: state.isOnline,
      isSyncing: state.isSyncing,
      pendingItems: list,
      lastSyncMessage: state.lastSyncMessage,
    );
  }

  /// Sends immediately when online; on network failure queues idempotently in Drift SQLite outbox.
  Future<Map<String, dynamic>?> submitOrQueue({
    required String actionType,
    required String endpointPath,
    required Map<String, dynamic> payload,
  }) async {
    final session = ref.read(authSessionProvider);
    final uid = session.uid;
    final tenantId = session.activeTenantId;
    if (uid == null || tenantId == null) {
      throw const ApiException(
        statusCode: 401,
        code: 'NO_WORKSPACE',
        message: 'Sign in and select a church workspace first.',
      );
    }

    final enriched = <String, dynamic>{...payload};
    final actionId = (enriched['clientActionId'] as String?) ?? _uuid.v4();
    enriched['clientActionId'] = actionId;

    try {
      final res = await ref
          .read(apiClientProvider)
          .postJson(endpointPath, tenantId: tenantId, body: enriched);
      return res;
    } on ApiException catch (e) {
      if (!e.isNetworkError && e.statusCode != 0) rethrow;
      await ref
          .read(localDatabaseProvider)
          .enqueueOutbox(
            clientActionId: actionId,
            tenantId: tenantId,
            userUid: uid,
            actionType: actionType,
            endpointPath: endpointPath,
            payload: enriched,
          );
      await refreshOutbox();
      return {'queuedOffline': true, 'clientActionId': actionId};
    }
  }

  static const int _maxRetryAttempts = 5;

  Future<void> syncNow() async {
    if (state.isSyncing) return;
    final session = ref.read(authSessionProvider);
    final uid = session.uid;
    final tenantId = session.activeTenantId;
    if (uid == null || tenantId == null) return;

    final db = ref.read(localDatabaseProvider);
    final client = ref.read(apiClientProvider);
    final items = await db.listOutbox(tenantId: tenantId, userUid: uid);

    state = SyncState(
      isOnline: state.isOnline,
      isSyncing: true,
      pendingItems: items,
    );
    var synced = 0;
    var stillOnline = true;

    for (final item in items) {
      if (item.status == 'conflict') continue;
      if (item.retryCount >= _maxRetryAttempts) {
        await db.updateOutboxStatus(
          clientActionId: item.clientActionId,
          status: 'failed',
          retryCount: item.retryCount,
          lastError:
              'Max retry attempts reached. Please retry manually or discard.',
        );
        continue;
      }
      await db.updateOutboxStatus(
        clientActionId: item.clientActionId,
        status: 'syncing',
      );
      try {
        if (item.actionType == 'update_service_schedule') {
          await client.patchJson(
            item.endpointPath,
            tenantId: item.tenantId,
            body: item.payload,
          );
        } else {
          await client.postJson(
            item.endpointPath,
            tenantId: item.tenantId,
            body: item.payload,
          );
        }
        await db.removeOutboxItem(item.clientActionId);
        synced += 1;
      } on ApiException catch (e) {
        if (e.isNetworkError || e.statusCode == 0) {
          stillOnline = false;
          await db.updateOutboxStatus(
            clientActionId: item.clientActionId,
            status: 'queued',
            retryCount: item.retryCount + 1,
            lastError: e.message,
          );
          break;
        }
        if (e.statusCode == 403 || e.statusCode == 404 || e.statusCode == 409) {
          await db.updateOutboxStatus(
            clientActionId: item.clientActionId,
            status: 'conflict',
            retryCount: item.retryCount + 1,
            lastError: '${e.code}: ${e.message}',
          );
        } else {
          await db.updateOutboxStatus(
            clientActionId: item.clientActionId,
            status: 'failed',
            retryCount: item.retryCount + 1,
            lastError: e.message,
          );
        }
      }
    }

    final remaining = await db.listOutbox(tenantId: tenantId, userUid: uid);
    if (!ref.mounted) return;
    state = SyncState(
      isOnline: stillOnline,
      isSyncing: false,
      pendingItems: remaining,
      lastSyncMessage: synced > 0 ? '$synced queued updates synced' : null,
    );
  }

  Future<void> discardConflictItem(String clientActionId) async {
    await ref.read(localDatabaseProvider).removeOutboxItem(clientActionId);
    await refreshOutbox();
  }
}
