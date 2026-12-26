import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import '../models/app_models.dart';
import 'local_payload_cipher.dart';

class LocalAccountRecord {
  const LocalAccountRecord({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.phoneE164,
    required this.createdAtUtc,
  });

  final String uid;
  final String email;
  final String displayName;
  final String phoneE164;
  final String createdAtUtc;
}

class SubscriptionPaymentRecord {
  const SubscriptionPaymentRecord({
    required this.paymentId,
    required this.tenantId,
    required this.ownerUid,
    required this.planCode,
    required this.billingCycle,
    required this.amountMinor,
    required this.currency,
    required this.paymentMethod,
    required this.accountMasked,
    required this.referenceCode,
    required this.status,
    required this.createdAtUtc,
  });

  final String paymentId;
  final String tenantId;
  final String ownerUid;
  final String planCode;
  final String billingCycle;
  final int amountMinor;
  final String currency;
  final String paymentMethod;
  final String accountMasked;
  final String referenceCode;
  final String status;
  final String createdAtUtc;
}

class LocalServiceStatsRecord {
  const LocalServiceStatsRecord({
    required this.id,
    required this.tenantId,
    required this.activityId,
    required this.serviceDate,
    required this.attendeesAbove12,
    required this.attendeesBelow12,
    required this.totalAttendance,
    required this.newConverts,
    required this.firstTimers,
    required this.titheAmount,
    required this.offeringAmount,
    required this.updatedAtUtc,
  });

  final String id;
  final String tenantId;
  final String activityId;
  final String serviceDate;
  final int attendeesAbove12;
  final int attendeesBelow12;
  final int totalAttendance;
  final int newConverts;
  final int firstTimers;
  final double titheAmount;
  final double offeringAmount;
  final String updatedAtUtc;
}

/// Cross-platform Drift SQLite database supporting mobile, desktop, web, and in-memory tests.
/// Strictly isolates tenant/user cache, offline idempotent outbox actions, and drafts.
class AppLocalDatabase extends GeneratedDatabase {
  AppLocalDatabase(super.executor, {LocalPayloadCipher? payloadCipher})
      : _payloadCipher = payloadCipher;

  final LocalPayloadCipher? _payloadCipher;

  factory AppLocalDatabase.persistent() {
    return AppLocalDatabase(
      driftDatabase(
        name: 'ghalyworld_church_manager_db',
        web: DriftWebOptions(
          sqlite3Wasm: Uri.parse('sqlite3.wasm'),
          driftWorker: Uri.parse('drift_worker.js'),
        ),
      ),
      payloadCipher: LocalPayloadCipher(),
    );
  }

  @override
  int get schemaVersion => 5;

  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await _ensureSchema();
        },
        onUpgrade: (m, from, to) async {
          await _ensureSchema();
        },
        beforeOpen: (details) async {
          await _ensureSchema();
        },
      );

  bool _schemaReady = false;

  Future<void> _ensureSchema() async {
    if (_schemaReady) return;
    await customStatement('''
      CREATE TABLE IF NOT EXISTS cached_snapshots (
        cache_key TEXT NOT NULL,
        tenant_id TEXT NOT NULL,
        user_uid TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        updated_at_utc TEXT NOT NULL,
        PRIMARY KEY (cache_key, tenant_id, user_uid)
      );
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS local_outbox (
        client_action_id TEXT PRIMARY KEY,
        tenant_id TEXT NOT NULL,
        user_uid TEXT NOT NULL,
        action_type TEXT NOT NULL,
        endpoint_path TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'queued',
        retry_count INTEGER NOT NULL DEFAULT 0,
        last_error TEXT,
        created_at_utc TEXT NOT NULL
      );
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS local_drafts (
        draft_key TEXT NOT NULL,
        tenant_id TEXT NOT NULL,
        user_uid TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        updated_at_utc TEXT NOT NULL,
        PRIMARY KEY (draft_key, tenant_id, user_uid)
      );
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS app_prefs (
        pref_key TEXT PRIMARY KEY,
        pref_value TEXT NOT NULL
      );
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS local_accounts (
        uid TEXT PRIMARY KEY,
        email TEXT NOT NULL UNIQUE,
        display_name TEXT NOT NULL,
        phone_e164 TEXT NOT NULL,
        password_hash TEXT NOT NULL,
        password_salt TEXT NOT NULL,
        created_at_utc TEXT NOT NULL
      );
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS local_workspaces (
        tenant_id TEXT PRIMARY KEY,
        owner_uid TEXT NOT NULL,
        tenant_json TEXT NOT NULL,
        updated_at_utc TEXT NOT NULL
      );
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS local_subscription_payments (
        payment_id TEXT PRIMARY KEY,
        tenant_id TEXT NOT NULL,
        owner_uid TEXT NOT NULL,
        plan_code TEXT NOT NULL,
        billing_cycle TEXT NOT NULL,
        amount_minor INTEGER NOT NULL,
        currency TEXT NOT NULL,
        payment_method TEXT NOT NULL,
        account_masked TEXT NOT NULL,
        reference_code TEXT NOT NULL,
        status TEXT NOT NULL,
        created_at_utc TEXT NOT NULL
      );
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS local_activities (
        id TEXT PRIMARY KEY,
        tenant_id TEXT NOT NULL,
        branch_id TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        created_at_utc TEXT NOT NULL
      );
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS local_service_stats_minor (
        id TEXT PRIMARY KEY,
        tenant_id TEXT NOT NULL,
        activity_id TEXT NOT NULL,
        service_date TEXT NOT NULL,
        attendees_above_12 INTEGER NOT NULL,
        attendees_below_12 INTEGER NOT NULL,
        total_attendance INTEGER NOT NULL,
        new_converts INTEGER NOT NULL,
        first_timers INTEGER NOT NULL,
        tithe_amount_minor INTEGER NOT NULL,
        offering_amount_minor INTEGER NOT NULL,
        updated_at_utc TEXT NOT NULL
      );
    ''');
    await _migrateLegacyServiceStats();
    await _migrateLegacyPayloads();
    _schemaReady = true;
  }

  Future<void> _migrateLegacyServiceStats() async {
    final oldTable = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'local_service_stats' LIMIT 1",
    ).get();
    if (oldTable.isEmpty) return;
    await transaction(() async {
      await customStatement('''
        INSERT OR IGNORE INTO local_service_stats_minor (
          id, tenant_id, activity_id, service_date, attendees_above_12, attendees_below_12,
          total_attendance, new_converts, first_timers, tithe_amount_minor, offering_amount_minor, updated_at_utc
        )
        SELECT id, tenant_id, activity_id, service_date, attendees_above_12, attendees_below_12,
               total_attendance, new_converts, first_timers,
               CAST(ROUND(tithe_amount * 100) AS INTEGER),
               CAST(ROUND(offering_amount * 100) AS INTEGER),
               updated_at_utc
        FROM local_service_stats
      ''');
      await customStatement('DROP TABLE local_service_stats');
    });
  }

  int _toMinorUnits(double amount) {
    if (!amount.isFinite || amount < 0) {
      throw ArgumentError.value(amount, 'amount', 'Must be a non-negative finite amount.');
    }
    final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(amount.toString());
    if (match == null) {
      throw ArgumentError.value(amount, 'amount', 'Must have no more than two decimal places.');
    }
    final major = int.parse(match.group(1)!);
    final fraction = int.parse((match.group(2) ?? '').padRight(2, '0'));
    return major * 100 + fraction;
  }

  Future<void> _migrateLegacyPayloads() async {
    final cipher = _payloadCipher;
    if (cipher == null) return;

    final snapshots = await customSelect(
      'SELECT cache_key, tenant_id, user_uid, payload_json FROM cached_snapshots',
    ).get();
    for (final row in snapshots) {
      final payload = row.read<String>('payload_json');
      if (cipher.isEncrypted(payload)) continue;
      await customStatement(
        'UPDATE cached_snapshots SET payload_json = ? WHERE cache_key = ? AND tenant_id = ? AND user_uid = ?',
        [
          await cipher.encrypt(payload),
          row.read<String>('cache_key'),
          row.read<String>('tenant_id'),
          row.read<String>('user_uid'),
        ],
      );
    }

    final outbox = await customSelect(
      'SELECT client_action_id, payload_json FROM local_outbox',
    ).get();
    for (final row in outbox) {
      final payload = row.read<String>('payload_json');
      if (cipher.isEncrypted(payload)) continue;
      await customStatement(
        'UPDATE local_outbox SET payload_json = ? WHERE client_action_id = ?',
        [await cipher.encrypt(payload), row.read<String>('client_action_id')],
      );
    }

    final drafts = await customSelect(
      'SELECT draft_key, tenant_id, user_uid, payload_json FROM local_drafts',
    ).get();
    for (final row in drafts) {
      final payload = row.read<String>('payload_json');
      if (cipher.isEncrypted(payload)) continue;
      await customStatement(
        'UPDATE local_drafts SET payload_json = ? WHERE draft_key = ? AND tenant_id = ? AND user_uid = ?',
        [
          await cipher.encrypt(payload),
          row.read<String>('draft_key'),
          row.read<String>('tenant_id'),
          row.read<String>('user_uid'),
        ],
      );
    }
  }

  Future<String> _encodePayload(Map<String, dynamic> payload) async {
    final json = jsonEncode(payload);
    final cipher = _payloadCipher;
    return cipher == null ? json : cipher.encrypt(json);
  }

  Future<String> _decodePayload(String payload) {
    final cipher = _payloadCipher;
    return cipher == null ? Future.value(payload) : cipher.decrypt(payload);
  }

  Future<void> putSnapshot({
    required String cacheKey,
    required String tenantId,
    required String userUid,
    required Map<String, dynamic> payload,
  }) async {
    await _ensureSchema();
    final encodedPayload = await _encodePayload(payload);
    await customStatement(
      '''
      INSERT INTO cached_snapshots (cache_key, tenant_id, user_uid, payload_json, updated_at_utc)
      VALUES (?, ?, ?, ?, ?)
      ON CONFLICT(cache_key, tenant_id, user_uid)
      DO UPDATE SET payload_json = excluded.payload_json, updated_at_utc = excluded.updated_at_utc
      ''',
      [cacheKey, tenantId, userUid, encodedPayload, DateTime.now().toUtc().toIso8601String()],
    );
  }

  Future<Map<String, dynamic>?> getSnapshot({
    required String cacheKey,
    required String tenantId,
    required String userUid,
  }) async {
    await _ensureSchema();
    final rows = await customSelect(
      'SELECT payload_json, updated_at_utc FROM cached_snapshots WHERE cache_key = ? AND tenant_id = ? AND user_uid = ? LIMIT 1',
      variables: [Variable.withString(cacheKey), Variable.withString(tenantId), Variable.withString(userUid)],
    ).get();
    if (rows.isEmpty) return null;
    final raw = await _decodePayload(rows.first.read<String>('payload_json'));
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    decoded['_cachedAtUtc'] = rows.first.read<String>('updated_at_utc');
    return decoded;
  }

  Future<void> enqueueOutbox({
    required String clientActionId,
    required String tenantId,
    required String userUid,
    required String actionType,
    required String endpointPath,
    required Map<String, dynamic> payload,
  }) async {
    await _ensureSchema();
    final encodedPayload = await _encodePayload(payload);
    await customStatement(
      '''
      INSERT OR IGNORE INTO local_outbox
        (client_action_id, tenant_id, user_uid, action_type, endpoint_path, payload_json, status, retry_count, created_at_utc)
      VALUES (?, ?, ?, ?, ?, ?, 'queued', 0, ?)
      ''',
      [
        clientActionId,
        tenantId,
        userUid,
        actionType,
        endpointPath,
        encodedPayload,
        DateTime.now().toUtc().toIso8601String(),
      ],
    );
  }

  Future<List<OutboxMutation>> listOutbox({
    required String tenantId,
    required String userUid,
  }) async {
    await _ensureSchema();
    final rows = await customSelect(
      'SELECT * FROM local_outbox WHERE tenant_id = ? AND user_uid = ? ORDER BY created_at_utc ASC',
      variables: [Variable.withString(tenantId), Variable.withString(userUid)],
    ).get();
    final items = <OutboxMutation>[];
    for (final r in rows) {
      items.add(OutboxMutation(
        clientActionId: r.read<String>('client_action_id'),
        tenantId: r.read<String>('tenant_id'),
        userUid: r.read<String>('user_uid'),
        actionType: r.read<String>('action_type'),
        endpointPath: r.read<String>('endpoint_path'),
        payload: jsonDecode(await _decodePayload(r.read<String>('payload_json'))) as Map<String, dynamic>,
        status: r.read<String>('status'),
        retryCount: r.read<int>('retry_count'),
        lastError: r.readNullable<String>('last_error'),
        createdAtUtc: r.read<String>('created_at_utc'),
      ));
    }
    return items;
  }

  Future<void> updateOutboxStatus({
    required String clientActionId,
    required String status,
    int? retryCount,
    String? lastError,
  }) async {
    await _ensureSchema();
    await customStatement(
      'UPDATE local_outbox SET status = ?, retry_count = COALESCE(?, retry_count), last_error = ? WHERE client_action_id = ?',
      [status, retryCount, lastError, clientActionId],
    );
  }

  Future<void> removeOutboxItem(String clientActionId) async {
    await _ensureSchema();
    await customStatement(
      'DELETE FROM local_outbox WHERE client_action_id = ?',
      [clientActionId],
    );
  }

  Future<void> saveDraft({
    required String draftKey,
    required String tenantId,
    required String userUid,
    required Map<String, dynamic> payload,
  }) async {
    await _ensureSchema();
    final encodedPayload = await _encodePayload(payload);
    await customStatement(
      '''
      INSERT INTO local_drafts (draft_key, tenant_id, user_uid, payload_json, updated_at_utc)
      VALUES (?, ?, ?, ?, ?)
      ON CONFLICT(draft_key, tenant_id, user_uid)
      DO UPDATE SET payload_json = excluded.payload_json, updated_at_utc = excluded.updated_at_utc
      ''',
      [draftKey, tenantId, userUid, encodedPayload, DateTime.now().toUtc().toIso8601String()],
    );
  }

  Future<Map<String, dynamic>?> getDraft({
    required String draftKey,
    required String tenantId,
    required String userUid,
  }) async {
    await _ensureSchema();
    final rows = await customSelect(
      'SELECT payload_json FROM local_drafts WHERE draft_key = ? AND tenant_id = ? AND user_uid = ? LIMIT 1',
      variables: [Variable.withString(draftKey), Variable.withString(tenantId), Variable.withString(userUid)],
    ).get();
    if (rows.isEmpty) return null;
    return jsonDecode(await _decodePayload(rows.first.read<String>('payload_json'))) as Map<String, dynamic>;
  }

  Future<void> deleteDraft({
    required String draftKey,
    required String tenantId,
    required String userUid,
  }) async {
    await _ensureSchema();
    await customStatement(
      'DELETE FROM local_drafts WHERE draft_key = ? AND tenant_id = ? AND user_uid = ?',
      [draftKey, tenantId, userUid],
    );
  }

  /// Clears ONLY cached read snapshots while preserving unsynced offline outbox items & drafts.
  Future<void> clearCachedDataPreservingOutbox({
    String? tenantId,
    String? userUid,
  }) async {
    await _ensureSchema();
    if (tenantId != null && userUid != null) {
      await customStatement(
        'DELETE FROM cached_snapshots WHERE tenant_id = ? AND user_uid = ?',
        [tenantId, userUid],
      );
    } else {
      await customStatement('DELETE FROM cached_snapshots');
    }
  }

  /// Purges ALL cached data, drafts, and queued mutations when workspace access is revoked or signed out.
  Future<void> purgeTenantWorkspaceOnRevocation({
    required String tenantId,
    required String userUid,
  }) async {
    await _ensureSchema();
    await transaction(() async {
      await customStatement(
        'DELETE FROM cached_snapshots WHERE tenant_id = ? AND user_uid = ?',
        [tenantId, userUid],
      );
      await customStatement(
        'DELETE FROM local_outbox WHERE tenant_id = ? AND user_uid = ?',
        [tenantId, userUid],
      );
      await customStatement(
        'DELETE FROM local_drafts WHERE tenant_id = ? AND user_uid = ?',
        [tenantId, userUid],
      );
    });
  }

  /// Purges ALL cached data, drafts, and queued mutations across all tenants for a user on sign-out.
  Future<void> purgeAllUserData({required String userUid}) async {
    await _ensureSchema();
    await transaction(() async {
      await customStatement(
        'DELETE FROM cached_snapshots WHERE user_uid = ?',
        [userUid],
      );
      await customStatement(
        'DELETE FROM local_outbox WHERE user_uid = ?',
        [userUid],
      );
      await customStatement(
        'DELETE FROM local_drafts WHERE user_uid = ?',
        [userUid],
      );
    });
  }

  Future<void> setPref(String key, String value) async {
    await _ensureSchema();
    await customStatement(
      '''
      INSERT INTO app_prefs (pref_key, pref_value) VALUES (?, ?)
      ON CONFLICT(pref_key) DO UPDATE SET pref_value = excluded.pref_value
      ''',
      [key, value],
    );
  }

  Future<String?> getPref(String key) async {
    await _ensureSchema();
    final rows = await customSelect(
      'SELECT pref_value FROM app_prefs WHERE pref_key = ? LIMIT 1',
      variables: [Variable.withString(key)],
    ).get();
    if (rows.isEmpty) return null;
    return rows.first.read<String>('pref_value');
  }

  String _generateSalt() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes);
  }

  String _hashPasswordLegacy(String password, String salt) {
    List<int> digest = utf8.encode('$salt:$password');
    for (var i = 0; i < 1000; i++) {
      digest = sha256.convert(digest).bytes;
    }
    return base64UrlEncode(digest);
  }

  String _hashPassword(String password, String salt) {
    final key = utf8.encode(password);
    final hmac = Hmac(sha256, key);
    List<int> digest = hmac.convert(utf8.encode('v2:$salt')).bytes;
    for (var i = 0; i < 20000; i++) {
      digest = hmac.convert(digest).bytes;
    }
    return 'v2:${base64UrlEncode(digest)}';
  }

  bool _constantTimeEquals(String a, String b) {
    final aBytes = utf8.encode(a);
    final bBytes = utf8.encode(b);
    if (aBytes.length != bBytes.length) return false;
    var diff = 0;
    for (var i = 0; i < aBytes.length; i++) {
      diff |= aBytes[i] ^ bBytes[i];
    }
    return diff == 0;
  }

  Future<LocalAccountRecord> registerLocalAccount({
    required String uid,
    required String email,
    required String displayName,
    required String phoneE164,
    required String password,
  }) async {
    await _ensureSchema();
    final normalizedEmail = email.trim().toLowerCase();
    final existing = await findLocalAccountByEmail(normalizedEmail);
    if (existing != null) {
      throw StateError('An account with $normalizedEmail already exists. Please sign in.');
    }
    final salt = _generateSalt();
    final hash = _hashPassword(password, salt);
    final now = DateTime.now().toUtc().toIso8601String();
    await customStatement(
      '''
      INSERT INTO local_accounts (uid, email, display_name, phone_e164, password_hash, password_salt, created_at_utc)
      VALUES (?, ?, ?, ?, ?, ?, ?)
      ''',
      [uid, normalizedEmail, displayName.trim(), phoneE164.trim(), hash, salt, now],
    );
    return LocalAccountRecord(
      uid: uid,
      email: normalizedEmail,
      displayName: displayName.trim(),
      phoneE164: phoneE164.trim(),
      createdAtUtc: now,
    );
  }

  Future<LocalAccountRecord?> findLocalAccountByEmail(String email) async {
    await _ensureSchema();
    final normalizedEmail = email.trim().toLowerCase();
    final rows = await customSelect(
      'SELECT uid, email, display_name, phone_e164, created_at_utc FROM local_accounts WHERE email = ? LIMIT 1',
      variables: [Variable.withString(normalizedEmail)],
    ).get();
    if (rows.isEmpty) return null;
    final row = rows.first;
    return LocalAccountRecord(
      uid: row.read<String>('uid'),
      email: row.read<String>('email'),
      displayName: row.read<String>('display_name'),
      phoneE164: row.read<String>('phone_e164'),
      createdAtUtc: row.read<String>('created_at_utc'),
    );
  }

  Future<LocalAccountRecord?> authenticateLocalAccount({
    required String email,
    required String password,
  }) async {
    await _ensureSchema();
    final normalizedEmail = email.trim().toLowerCase();
    final rows = await customSelect(
      'SELECT uid, email, display_name, phone_e164, password_hash, password_salt, created_at_utc FROM local_accounts WHERE email = ? LIMIT 1',
      variables: [Variable.withString(normalizedEmail)],
    ).get();
    if (rows.isEmpty) return null;
    final row = rows.first;
    final salt = row.read<String>('password_salt');
    final expectedHash = row.read<String>('password_hash');
    final candidateHash = expectedHash.startsWith('v2:')
        ? _hashPassword(password, salt)
        : _hashPasswordLegacy(password, salt);
    if (!_constantTimeEquals(candidateHash, expectedHash)) return null;
    return LocalAccountRecord(
      uid: row.read<String>('uid'),
      email: row.read<String>('email'),
      displayName: row.read<String>('display_name'),
      phoneE164: row.read<String>('phone_e164'),
      createdAtUtc: row.read<String>('created_at_utc'),
    );
  }

  Future<void> saveLocalWorkspace({
    required String ownerUid,
    required WorkspaceMembership workspace,
  }) async {
    await _ensureSchema();
    final now = DateTime.now().toUtc().toIso8601String();
    await customStatement(
      '''
      INSERT INTO local_workspaces (tenant_id, owner_uid, tenant_json, updated_at_utc)
      VALUES (?, ?, ?, ?)
      ON CONFLICT(tenant_id) DO UPDATE SET
        owner_uid = excluded.owner_uid,
        tenant_json = excluded.tenant_json,
        updated_at_utc = excluded.updated_at_utc
      ''',
      [workspace.tenantId, ownerUid, jsonEncode(workspace.toJson()), now],
    );
  }

  Future<List<WorkspaceMembership>> listLocalWorkspacesForUser(String ownerUid) async {
    await _ensureSchema();
    final rows = await customSelect(
      'SELECT tenant_json FROM local_workspaces WHERE owner_uid = ? ORDER BY updated_at_utc DESC',
      variables: [Variable.withString(ownerUid)],
    ).get();
    return rows
        .map((r) => WorkspaceMembership.fromJson(jsonDecode(r.read<String>('tenant_json')) as Map<String, dynamic>))
        .toList();
  }

  Future<SubscriptionPaymentRecord> recordSubscriptionPayment({
    required String paymentId,
    required String tenantId,
    required String ownerUid,
    required String planCode,
    required String billingCycle,
    required int amountMinor,
    required String currency,
    required String paymentMethod,
    required String accountMasked,
    required String referenceCode,
    required String status,
  }) async {
    await _ensureSchema();
    final now = DateTime.now().toUtc().toIso8601String();
    await customStatement(
      '''
      INSERT INTO local_subscription_payments (
        payment_id, tenant_id, owner_uid, plan_code, billing_cycle,
        amount_minor, currency, payment_method, account_masked,
        reference_code, status, created_at_utc
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        paymentId,
        tenantId,
        ownerUid,
        planCode,
        billingCycle,
        amountMinor,
        currency,
        paymentMethod,
        accountMasked,
        referenceCode,
        status,
        now,
      ],
    );
    return SubscriptionPaymentRecord(
      paymentId: paymentId,
      tenantId: tenantId,
      ownerUid: ownerUid,
      planCode: planCode,
      billingCycle: billingCycle,
      amountMinor: amountMinor,
      currency: currency,
      paymentMethod: paymentMethod,
      accountMasked: accountMasked,
      referenceCode: referenceCode,
      status: status,
      createdAtUtc: now,
    );
  }

  Future<List<SubscriptionPaymentRecord>> listSubscriptionPayments(String tenantId) async {
    await _ensureSchema();
    final rows = await customSelect(
      '''
      SELECT payment_id, tenant_id, owner_uid, plan_code, billing_cycle,
             amount_minor, currency, payment_method, account_masked,
             reference_code, status, created_at_utc
      FROM local_subscription_payments
      WHERE tenant_id = ?
      ORDER BY created_at_utc DESC
      ''',
      variables: [Variable.withString(tenantId)],
    ).get();
    return rows
        .map(
          (r) => SubscriptionPaymentRecord(
            paymentId: r.read<String>('payment_id'),
            tenantId: r.read<String>('tenant_id'),
            ownerUid: r.read<String>('owner_uid'),
            planCode: r.read<String>('plan_code'),
            billingCycle: r.read<String>('billing_cycle'),
            amountMinor: r.read<int>('amount_minor'),
            currency: r.read<String>('currency'),
            paymentMethod: r.read<String>('payment_method'),
            accountMasked: r.read<String>('account_masked'),
            referenceCode: r.read<String>('reference_code'),
            status: r.read<String>('status'),
            createdAtUtc: r.read<String>('created_at_utc'),
          ),
        )
        .toList();
  }

  Future<void> saveLocalActivity({
    required String id,
    required String tenantId,
    required String branchId,
    required Map<String, dynamic> activityJson,
  }) async {
    await _ensureSchema();
    final now = DateTime.now().toUtc().toIso8601String();
    await customStatement(
      '''
      INSERT INTO local_activities (id, tenant_id, branch_id, payload_json, created_at_utc)
      VALUES (?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        branch_id = excluded.branch_id,
        payload_json = excluded.payload_json
      ''',
      [id, tenantId, branchId, jsonEncode(activityJson), now],
    );
  }

  Future<List<Map<String, dynamic>>> listLocalActivities({
    required String tenantId,
    String? branchId,
  }) async {
    await _ensureSchema();
    final rows = branchId == null
        ? await customSelect(
            'SELECT payload_json FROM local_activities WHERE tenant_id = ? ORDER BY created_at_utc DESC',
            variables: [Variable.withString(tenantId)],
          ).get()
        : await customSelect(
            'SELECT payload_json FROM local_activities WHERE tenant_id = ? AND branch_id = ? ORDER BY created_at_utc DESC',
            variables: [Variable.withString(tenantId), Variable.withString(branchId)],
          ).get();
    return rows
        .map((r) => jsonDecode(r.read<String>('payload_json')) as Map<String, dynamic>)
        .toList();
  }

  Future<LocalServiceStatsRecord> saveLocalServiceStats({
    required String tenantId,
    required String activityId,
    required String serviceDate,
    required int attendeesAbove12,
    required int attendeesBelow12,
    required int totalAttendance,
    required int newConverts,
    required int firstTimers,
    required double titheAmount,
    required double offeringAmount,
  }) async {
    await _ensureSchema();
    final titheMinor = _toMinorUnits(titheAmount);
    final offeringMinor = _toMinorUnits(offeringAmount);
    final id = '${tenantId}_${activityId}_$serviceDate';
    final now = DateTime.now().toUtc().toIso8601String();
    await customStatement(
      '''
      INSERT INTO local_service_stats_minor (
        id, tenant_id, activity_id, service_date,
        attendees_above_12, attendees_below_12, total_attendance,
        new_converts, first_timers, tithe_amount_minor, offering_amount_minor, updated_at_utc
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        attendees_above_12 = excluded.attendees_above_12,
        attendees_below_12 = excluded.attendees_below_12,
        total_attendance = excluded.total_attendance,
        new_converts = excluded.new_converts,
        first_timers = excluded.first_timers,
        tithe_amount_minor = excluded.tithe_amount_minor,
        offering_amount_minor = excluded.offering_amount_minor,
        updated_at_utc = excluded.updated_at_utc
      ''',
      [
        id,
        tenantId,
        activityId,
        serviceDate,
        attendeesAbove12,
        attendeesBelow12,
        totalAttendance,
        newConverts,
        firstTimers,
        titheMinor,
        offeringMinor,
        now,
      ],
    );
    return LocalServiceStatsRecord(
      id: id,
      tenantId: tenantId,
      activityId: activityId,
      serviceDate: serviceDate,
      attendeesAbove12: attendeesAbove12,
      attendeesBelow12: attendeesBelow12,
      totalAttendance: totalAttendance,
      newConverts: newConverts,
      firstTimers: firstTimers,
      titheAmount: titheMinor / 100,
      offeringAmount: offeringMinor / 100,
      updatedAtUtc: now,
    );
  }

  Future<List<LocalServiceStatsRecord>> listLocalServiceStats({
    required String tenantId,
    required String activityId,
  }) async {
    await _ensureSchema();
    final rows = await customSelect(
      '''
      SELECT id, tenant_id, activity_id, service_date,
             attendees_above_12, attendees_below_12, total_attendance,
             new_converts, first_timers, tithe_amount_minor, offering_amount_minor, updated_at_utc
      FROM local_service_stats_minor
      WHERE tenant_id = ? AND activity_id = ?
      ORDER BY service_date DESC
      ''',
      variables: [Variable.withString(tenantId), Variable.withString(activityId)],
    ).get();
    return rows
        .map(
          (r) => LocalServiceStatsRecord(
            id: r.read<String>('id'),
            tenantId: r.read<String>('tenant_id'),
            activityId: r.read<String>('activity_id'),
            serviceDate: r.read<String>('service_date'),
            attendeesAbove12: r.read<int>('attendees_above_12'),
            attendeesBelow12: r.read<int>('attendees_below_12'),
            totalAttendance: r.read<int>('total_attendance'),
            newConverts: r.read<int>('new_converts'),
            firstTimers: r.read<int>('first_timers'),
            titheAmount: r.read<int>('tithe_amount_minor') / 100,
            offeringAmount: r.read<int>('offering_amount_minor') / 100,
            updatedAtUtc: r.read<String>('updated_at_utc'),
          ),
        )
        .toList();
  }
}
