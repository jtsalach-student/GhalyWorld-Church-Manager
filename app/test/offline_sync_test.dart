import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:church_manager/core/offline/local_database.dart';

void main() {
  test('Drift SQLite persists snapshots & outbox, preserves outbox on cache clear, and purges revoked workspace', () async {
    final db = AppLocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    // Write snapshots & outbox for Tenant A and Tenant B
    await db.putSnapshot(
      cacheKey: 'today:tenantA:all',
      tenantId: 'tenantA',
      userUid: 'user1',
      payload: {'hello': 'tenantA'},
    );
    await db.putSnapshot(
      cacheKey: 'today:tenantB:all',
      tenantId: 'tenantB',
      userUid: 'user1',
      payload: {'hello': 'tenantB'},
    );

    await db.enqueueOutbox(
      clientActionId: 'act-1',
      tenantId: 'tenantA',
      userUid: 'user1',
      actionType: 'care_call',
      endpointPath: '/care/calls',
      payload: {'outcome': 'reached'},
    );
    await db.saveDraft(
      draftKey: 'draft-1',
      tenantId: 'tenantA',
      userUid: 'user1',
      payload: {'fullName': 'Kofi Draft'},
    );

    expect((await db.getSnapshot(cacheKey: 'today:tenantA:all', tenantId: 'tenantA', userUid: 'user1'))?['hello'], 'tenantA');
    expect((await db.listOutbox(tenantId: 'tenantA', userUid: 'user1')).length, 1);

    // Clear cached snapshots ONLY — pending offline outbox & drafts MUST survive!
    await db.clearCachedDataPreservingOutbox(tenantId: 'tenantA', userUid: 'user1');
    expect(await db.getSnapshot(cacheKey: 'today:tenantA:all', tenantId: 'tenantA', userUid: 'user1'), isNull);
    expect((await db.listOutbox(tenantId: 'tenantA', userUid: 'user1')).length, 1);
    expect((await db.getDraft(draftKey: 'draft-1', tenantId: 'tenantA', userUid: 'user1'))?['fullName'], 'Kofi Draft');

    // Conflict marking persists across reads
    await db.updateOutboxStatus(clientActionId: 'act-1', status: 'conflict', retryCount: 1, lastError: '403 FORBIDDEN');
    final afterConflict = await db.listOutbox(tenantId: 'tenantA', userUid: 'user1');
    expect(afterConflict.first.status, 'conflict');
    expect(afterConflict.first.lastError, '403 FORBIDDEN');

    // Purge Tenant A on role revocation — Tenant A wiped, Tenant B preserved!
    await db.purgeTenantWorkspaceOnRevocation(tenantId: 'tenantA', userUid: 'user1');
    expect(await db.listOutbox(tenantId: 'tenantA', userUid: 'user1'), isEmpty);
    expect(await db.getDraft(draftKey: 'draft-1', tenantId: 'tenantA', userUid: 'user1'), isNull);
    expect((await db.getSnapshot(cacheKey: 'today:tenantB:all', tenantId: 'tenantB', userUid: 'user1'))?['hello'], 'tenantB');
  });
}
