-- GhalyWorld Church Manager — Lakebase Postgres Schema (idempotent)

CREATE TABLE IF NOT EXISTS tenants (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  default_currency TEXT NOT NULL DEFAULT 'GHS',
  default_timezone TEXT NOT NULL DEFAULT 'Africa/Accra',
  subscription_plan_code TEXT NOT NULL DEFAULT 'starter',
  billing_cycle TEXT NOT NULL DEFAULT 'monthly',
  first_timer_hours_policy INTEGER NOT NULL DEFAULT 48,
  require_two_person_finance_approval BOOLEAN NOT NULL DEFAULT TRUE,
  default_report_reminder_delays_minutes JSONB NOT NULL DEFAULT '[15,120,300]'::jsonb,
  default_report_deadline_minutes INTEGER NOT NULL DEFAULT 360,
  use_actual_closing_for_reminders BOOLEAN NOT NULL DEFAULT FALSE,
  enabled_modules JSONB NOT NULL DEFAULT '{"child_checkin":true,"discipleship":true,"welfare":true,"assets":true,"custom_forms":true,"sermon_media":true,"live_broadcast":false}'::jsonb,
  owner_uid TEXT NOT NULL,
  first_login_setup_completed BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE tenants ADD COLUMN IF NOT EXISTS first_login_setup_completed BOOLEAN NOT NULL DEFAULT FALSE;

UPDATE tenants
SET enabled_modules = enabled_modules - 'nl_analytics'
WHERE enabled_modules ? 'nl_analytics';

CREATE TABLE IF NOT EXISTS branches (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  code TEXT NOT NULL,
  timezone TEXT NOT NULL DEFAULT 'Africa/Accra',
  currency TEXT NOT NULL DEFAULT 'GHS',
  address TEXT,
  is_primary BOOLEAN NOT NULL DEFAULT FALSE,
  branch_pastor_uid TEXT,
  branch_pastor_name TEXT,
  default_service_recorder_uid TEXT,
  default_report_reminder_delays_minutes JSONB NOT NULL DEFAULT '[15,120,300]'::jsonb,
  default_report_deadline_minutes INTEGER NOT NULL DEFAULT 360,
  use_actual_closing_for_reminders BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE branches ADD COLUMN IF NOT EXISTS branch_pastor_uid TEXT;
ALTER TABLE branches ADD COLUMN IF NOT EXISTS branch_pastor_name TEXT;

CREATE TABLE IF NOT EXISTS tenant_memberships (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  user_uid TEXT NOT NULL,
  email TEXT NOT NULL,
  display_name TEXT NOT NULL,
  phone_e164 TEXT,
  is_tenant_owner BOOLEAN NOT NULL DEFAULT FALSE,
  roles JSONB NOT NULL DEFAULT '["member"]'::jsonb,
  authorized_branch_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (tenant_id, user_uid)
);

CREATE TABLE IF NOT EXISTS people (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  primary_branch_id UUID REFERENCES branches(id) ON DELETE SET NULL,
  full_name TEXT NOT NULL,
  phone_e164 TEXT,
  email TEXT,
  membership_stage TEXT NOT NULL DEFAULT 'member',
  participation_status TEXT NOT NULL DEFAULT 'active',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS groups (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  branch_id UUID REFERENCES branches(id) ON DELETE SET NULL,
  name TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT 'fellowship',
  purpose TEXT,
  status TEXT NOT NULL DEFAULT 'active',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS group_memberships (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  group_id UUID NOT NULL REFERENCES groups(id) ON DELETE CASCADE,
  person_id UUID NOT NULL REFERENCES people(id) ON DELETE CASCADE,
  role TEXT NOT NULL DEFAULT 'member',
  joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  left_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS activities (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  branch_id UUID REFERENCES branches(id) ON DELETE SET NULL,
  group_id UUID REFERENCES groups(id) ON DELETE SET NULL,
  title TEXT NOT NULL,
  purpose TEXT,
  venue_or_room TEXT,
  activity_type TEXT NOT NULL DEFAULT 'sunday_service',
  mode TEXT NOT NULL DEFAULT 'in_person',
  service_date_local TEXT NOT NULL,
  closing_date_local TEXT,
  local_start_time TEXT,
  local_closing_time TEXT,
  timezone TEXT NOT NULL DEFAULT 'Africa/Accra',
  recurrence_pattern TEXT NOT NULL DEFAULT 'none',
  schedule_status TEXT NOT NULL DEFAULT 'published',
  status TEXT NOT NULL DEFAULT 'scheduled',
  requires_service_report BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS attendance_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  activity_id UUID NOT NULL REFERENCES activities(id) ON DELETE CASCADE,
  person_id UUID REFERENCES people(id) ON DELETE SET NULL,
  status TEXT NOT NULL DEFAULT 'present',
  attendee_type TEXT NOT NULL DEFAULT 'member',
  absence_reason TEXT,
  client_action_id TEXT,
  recorded_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS service_stats (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  activity_id UUID NOT NULL REFERENCES activities(id) ON DELETE CASCADE,
  service_date_local TEXT NOT NULL,
  attendees_above_12 INTEGER NOT NULL DEFAULT 0,
  attendees_below_12 INTEGER NOT NULL DEFAULT 0,
  total_attendance INTEGER NOT NULL DEFAULT 0,
  new_converts_count INTEGER NOT NULL DEFAULT 0,
  first_timers_count INTEGER NOT NULL DEFAULT 0,
  tithe_amount NUMERIC(14, 2) NOT NULL DEFAULT 0,
  offering_amount NUMERIC(14, 2) NOT NULL DEFAULT 0,
  service_notes TEXT,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (tenant_id, activity_id, service_date_local)
);

CREATE TABLE IF NOT EXISTS care_cases (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  branch_id UUID REFERENCES branches(id) ON DELETE SET NULL,
  person_id UUID REFERENCES people(id) ON DELETE CASCADE,
  person_name TEXT NOT NULL,
  bucket TEXT NOT NULL DEFAULT 'first_timer_48h',
  status TEXT NOT NULL DEFAULT 'open',
  deadline_at TIMESTAMPTZ,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS finance_entries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  branch_id UUID REFERENCES branches(id) ON DELETE SET NULL,
  entry_kind TEXT NOT NULL DEFAULT 'income',
  category TEXT NOT NULL DEFAULT 'general',
  payment_method TEXT NOT NULL DEFAULT 'cash',
  currency TEXT NOT NULL DEFAULT 'GHS',
  amount_minor BIGINT NOT NULL DEFAULT 0,
  description TEXT NOT NULL,
  notes TEXT,
  is_inter_branch BOOLEAN NOT NULL DEFAULT FALSE,
  created_by_uid TEXT,
  approved_by_uid TEXT,
  status TEXT NOT NULL DEFAULT 'posted',
  transaction_date TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE finance_entries ADD COLUMN IF NOT EXISTS category TEXT NOT NULL DEFAULT 'general';
ALTER TABLE finance_entries ADD COLUMN IF NOT EXISTS payment_method TEXT NOT NULL DEFAULT 'cash';
ALTER TABLE finance_entries ADD COLUMN IF NOT EXISTS notes TEXT;
ALTER TABLE finance_entries ADD COLUMN IF NOT EXISTS is_inter_branch BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE finance_entries ADD COLUMN IF NOT EXISTS created_by_uid TEXT;
ALTER TABLE finance_entries ADD COLUMN IF NOT EXISTS approved_by_uid TEXT;
ALTER TABLE finance_entries ADD COLUMN IF NOT EXISTS idempotency_key TEXT;
ALTER TABLE finance_entries ADD COLUMN IF NOT EXISTS reverses_entry_id UUID REFERENCES finance_entries(id) ON DELETE RESTRICT;

CREATE TABLE IF NOT EXISTS care_notes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  person_id UUID REFERENCES people(id) ON DELETE CASCADE,
  care_case_id UUID REFERENCES care_cases(id) ON DELETE CASCADE,
  author_uid TEXT NOT NULL,
  author_name TEXT,
  interaction_type TEXT NOT NULL DEFAULT 'note',
  body_text TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS support_tickets (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  created_by_uid TEXT NOT NULL,
  subject TEXT NOT NULL,
  description TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'open',
  priority TEXT NOT NULL DEFAULT 'normal',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS announcements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  audience_type TEXT NOT NULL DEFAULT 'all_church',
  title TEXT NOT NULL,
  body_text TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'sent',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  user_uid TEXT NOT NULL,
  kind TEXT NOT NULL DEFAULT 'info',
  title TEXT NOT NULL,
  body_preview TEXT NOT NULL,
  deep_link_route TEXT NOT NULL DEFAULT '/today',
  is_read BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS payment_checkouts (
  reference_code TEXT PRIMARY KEY,
  owner_uid TEXT NOT NULL,
  email TEXT NOT NULL,
  plan_code TEXT NOT NULL,
  billing_cycle TEXT NOT NULL,
  amount_minor BIGINT NOT NULL CHECK (amount_minor > 0),
  currency TEXT NOT NULL DEFAULT 'GHS',
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'paid', 'consumed', 'failed')),
  authorization_url TEXT,
  tenant_id UUID REFERENCES tenants(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  paid_at TIMESTAMPTZ,
  consumed_at TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_payment_checkouts_owner ON payment_checkouts (owner_uid, created_at DESC);

CREATE TABLE IF NOT EXISTS paystack_webhook_events (
  event_key TEXT PRIMARY KEY,
  received_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS conversations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  kind TEXT NOT NULL DEFAULT 'direct',
  title TEXT NOT NULL,
  created_by_uid TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (tenant_id, id)
);

CREATE TABLE IF NOT EXISTS conversation_members (
  tenant_id UUID NOT NULL,
  conversation_id UUID NOT NULL,
  user_uid TEXT NOT NULL,
  added_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  last_read_at TIMESTAMPTZ,
  PRIMARY KEY (tenant_id, conversation_id, user_uid),
  FOREIGN KEY (tenant_id, conversation_id) REFERENCES conversations(tenant_id, id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL,
  conversation_id UUID NOT NULL,
  sender_uid TEXT NOT NULL,
  message_type TEXT NOT NULL DEFAULT 'text',
  body_text TEXT,
  attachment_object_path TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  FOREIGN KEY (tenant_id, conversation_id) REFERENCES conversations(tenant_id, id) ON DELETE CASCADE,
  CHECK (COALESCE(length(body_text), 0) > 0 OR attachment_object_path IS NOT NULL)
);

CREATE INDEX IF NOT EXISTS idx_conversation_members_user ON conversation_members (tenant_id, user_uid, conversation_id);
CREATE INDEX IF NOT EXISTS idx_messages_conversation ON messages (tenant_id, conversation_id, created_at DESC);

CREATE TABLE IF NOT EXISTS report_snapshots (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  report_key TEXT NOT NULL,
  branch_id UUID REFERENCES branches(id) ON DELETE SET NULL,
  revision_number INTEGER NOT NULL,
  revision_reason TEXT NOT NULL,
  payload JSONB NOT NULL,
  created_by_uid TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_report_snapshot_revision
  ON report_snapshots (tenant_id, report_key, COALESCE(branch_id, '00000000-0000-0000-0000-000000000000'::uuid), revision_number);
CREATE INDEX IF NOT EXISTS idx_report_snapshots_tenant ON report_snapshots (tenant_id, created_at DESC);

CREATE TABLE IF NOT EXISTS meeting_participant_intervals (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  activity_id UUID NOT NULL REFERENCES activities(id) ON DELETE CASCADE,
  participant_uid TEXT NOT NULL,
  participant_name TEXT,
  joined_at TIMESTAMPTZ NOT NULL,
  left_at TIMESTAMPTZ,
  provider_event_key TEXT NOT NULL UNIQUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_meeting_interval_open_participant
  ON meeting_participant_intervals (tenant_id, activity_id, participant_uid)
  WHERE left_at IS NULL;

CREATE TABLE IF NOT EXISTS livekit_webhook_events (
  event_key TEXT PRIMARY KEY,
  received_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS api_rate_limit_buckets (
  rate_key TEXT PRIMARY KEY,
  timestamps_ms BIGINT[] NOT NULL DEFAULT '{}',
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS storage_objects (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  object_key TEXT NOT NULL,
  content_type TEXT NOT NULL,
  uploaded_by_uid TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS tenant_invitations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  email TEXT NOT NULL,
  role_code TEXT NOT NULL DEFAULT 'branch_pastor',
  scope_type TEXT NOT NULL DEFAULT 'branch',
  branch_id UUID REFERENCES branches(id) ON DELETE SET NULL,
  invite_token TEXT NOT NULL UNIQUE,
  token_hash TEXT,
  invited_by_uid TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending',
  expires_at TIMESTAMPTZ NOT NULL DEFAULT (NOW() + INTERVAL '7 days'),
  accepted_by_uid TEXT,
  accepted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE tenant_invitations ADD COLUMN IF NOT EXISTS token_hash TEXT;
ALTER TABLE tenant_invitations ADD COLUMN IF NOT EXISTS expires_at TIMESTAMPTZ NOT NULL DEFAULT (NOW() + INTERVAL '7 days');
ALTER TABLE tenant_invitations ADD COLUMN IF NOT EXISTS accepted_by_uid TEXT;
ALTER TABLE tenant_invitations ADD COLUMN IF NOT EXISTS accepted_at TIMESTAMPTZ;

CREATE TABLE IF NOT EXISTS role_todo_completions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
  user_uid TEXT NOT NULL,
  role_code TEXT NOT NULL,
  item_id TEXT NOT NULL,
  period_key TEXT NOT NULL,
  completed BOOLEAN NOT NULL DEFAULT TRUE,
  completed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (tenant_id, user_uid, item_id, period_key)
);

-- ============================================================================
-- Multi-Tenant Indexes & Data Integrity Constraints (Idempotent)
-- ============================================================================
CREATE INDEX IF NOT EXISTS idx_branches_tenant ON branches (tenant_id, is_primary DESC, created_at);
CREATE INDEX IF NOT EXISTS idx_tenant_memberships_user ON tenant_memberships (user_uid, tenant_id);
CREATE INDEX IF NOT EXISTS idx_tenant_memberships_tenant ON tenant_memberships (tenant_id, created_at);
CREATE INDEX IF NOT EXISTS idx_people_tenant_branch ON people (tenant_id, primary_branch_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_people_tenant_stage ON people (tenant_id, membership_stage);
CREATE INDEX IF NOT EXISTS idx_groups_tenant_branch ON groups (tenant_id, branch_id, status);
CREATE INDEX IF NOT EXISTS idx_group_memberships_tenant_group ON group_memberships (tenant_id, group_id) WHERE left_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_group_memberships_tenant_person ON group_memberships (tenant_id, person_id) WHERE left_at IS NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_group_memberships_active ON group_memberships (tenant_id, group_id, person_id) WHERE left_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_activities_tenant_date ON activities (tenant_id, service_date_local DESC, branch_id);
CREATE INDEX IF NOT EXISTS idx_activities_tenant_branch ON activities (tenant_id, branch_id, status);
CREATE INDEX IF NOT EXISTS idx_attendance_tenant_activity ON attendance_records (tenant_id, activity_id, status);
CREATE INDEX IF NOT EXISTS idx_attendance_tenant_person ON attendance_records (tenant_id, person_id, recorded_at DESC);
CREATE UNIQUE INDEX IF NOT EXISTS uq_attendance_client_action ON attendance_records (tenant_id, client_action_id) WHERE client_action_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_service_stats_tenant_date ON service_stats (tenant_id, service_date_local DESC);
CREATE INDEX IF NOT EXISTS idx_care_cases_tenant_status ON care_cases (tenant_id, status, deadline_at);
CREATE INDEX IF NOT EXISTS idx_care_cases_tenant_branch ON care_cases (tenant_id, branch_id, bucket);
CREATE INDEX IF NOT EXISTS idx_care_notes_tenant_person ON care_notes (tenant_id, person_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_care_notes_tenant_case ON care_notes (tenant_id, care_case_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_finance_entries_tenant_date ON finance_entries (tenant_id, transaction_date DESC, status);
CREATE INDEX IF NOT EXISTS idx_finance_entries_tenant_branch ON finance_entries (tenant_id, branch_id, entry_kind);
CREATE UNIQUE INDEX IF NOT EXISTS uq_finance_entries_idempotency ON finance_entries (tenant_id, idempotency_key) WHERE idempotency_key IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_finance_entries_single_reversal ON finance_entries (tenant_id, reverses_entry_id) WHERE reverses_entry_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_support_tickets_tenant ON support_tickets (tenant_id, status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_announcements_tenant ON announcements (tenant_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_notifications_tenant_user ON notifications (tenant_id, user_uid, is_read, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_storage_objects_tenant ON storage_objects (tenant_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_tenant_invitations_tenant_status ON tenant_invitations (tenant_id, status, created_at DESC);
CREATE UNIQUE INDEX IF NOT EXISTS uq_tenant_invitations_token_hash ON tenant_invitations (token_hash) WHERE token_hash IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_role_todo_completions_lookup ON role_todo_completions (tenant_id, user_uid, period_key);
