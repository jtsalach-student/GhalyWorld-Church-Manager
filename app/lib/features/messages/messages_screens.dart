import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/design_tokens.dart';
import '../../shared/widgets/common_widgets.dart';
import '../../shared/widgets/motion_widgets.dart';
import '../../shared/widgets/spatial_widgets.dart';

/// M01: Conversations & Scoped Announcements Hub
class MessagesHubScreen extends ConsumerStatefulWidget {
  const MessagesHubScreen({super.key});

  @override
  ConsumerState<MessagesHubScreen> createState() => _MessagesHubScreenState();
}

class _MessagesHubScreenState extends ConsumerState<MessagesHubScreen> {
  final _broadcastFabKey = GlobalKey();
  int _tab = 0; // 0 = Chats, 1 = Announcements
  bool _loading = true;
  String? _error;
  List<dynamic> _conversations = const [];
  List<dynamic> _announcements = const [];

  void _openBroadcastFlyout() {
    var origin = Alignment.bottomRight;
    final box = _broadcastFabKey.currentContext?.findRenderObject() as RenderBox?;
    final size = MediaQuery.sizeOf(context);
    if (box != null && box.hasSize && size.width > 0 && size.height > 0) {
      final center = box.localToGlobal(box.size.center(Offset.zero));
      final ax = ((center.dx / size.width) * 2 - 1).clamp(-1.0, 1.0);
      final ay = ((center.dy / size.height) * 2 - 1).clamp(-1.0, 1.0);
      origin = Alignment(ax, ay);
    }

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close Broadcast form',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (dlgCtx, _, _) => SafeArea(
        child: Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 20, 24),
            child: _BroadcastFlyoutCard(onSent: _load),
          ),
        ),
      ),
      transitionBuilder: (_, anim, _, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: MotionTokens.springCurve,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
          child: ScaleTransition(
            scale: Tween<double>(begin: MotionTokens.popoverStartScale, end: 1.0).animate(curved),
            alignment: origin,
            child: child,
          ),
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final tid = ref.read(authSessionProvider).activeTenantId;
      final client = ref.read(apiClientProvider);
      final convs = await client.getJson('/conversations', tenantId: tid);
      final anns = await client.getJson('/announcements', tenantId: tid);
      if (mounted) {
        setState(() {
          _conversations = convs['conversations'] as List<dynamic>? ?? const [];
          _announcements = anns['announcements'] as List<dynamic>? ?? const [];
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctx = ref.watch(authSessionProvider).tenantContext;
    final canBroadcast = (ctx?.can('canBroadcastAllChurch') ?? false) ||
        (ctx?.can('canBroadcastBranch') ?? false) ||
        (ctx?.can('canBroadcastGroup') ?? false);
    final width = MediaQuery.sizeOf(context).width;
    final hideTopBar = width >= 840;
    final isDesktop = width >= 960;

    final bodyContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: DesignTokens.space8),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('Chats')),
            ButtonSegment(value: 1, label: Text('Announcements')),
          ],
          selected: {_tab},
          onSelectionChanged: (s) => setState(() => _tab = s.first),
        ),
        const SizedBox(height: DesignTokens.space16),
        if (_loading)
          const Column(
            children: [
              SpatialShimmerBox(height: 92, borderRadius: 20),
              SizedBox(height: 12),
              SpatialShimmerBox(height: 92, borderRadius: 20),
            ],
          )
        else if (_error != null)
          ErrorRetryView(message: _error!, onRetry: _load)
        else if (_tab == 0)
          _conversations.isEmpty
              ? const EmptyStateView(
                  title: 'No conversations yet',
                  subtitle: 'Start a pastoral thread or group conversation.',
                  icon: LucideIcons.messageSquare,
                )
              : SpatialGlassPanel(
                  title: 'Conversations (${_conversations.length})',
                  icon: LucideIcons.messageSquare,
                  child: Column(
                    children: [
                      for (var i = 0; i < _conversations.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        Builder(builder: (context) {
                          final m = _conversations[i] as Map<String, dynamic>;
                          return ListTile(
                            leading: const Icon(LucideIcons.messageSquare, color: DesignTokens.primaryPressed),
                            title: Text(m['title']?.toString() ?? 'Chat Thread', style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text('Kind: ${m['kind']}'),
                            trailing: const Icon(LucideIcons.chevronRight),
                            onTap: () => context.push('/messages/thread/${m['id']}'),
                          );
                        }),
                      ],
                    ],
                  ),
                )
        else
          _announcements.isEmpty
              ? const EmptyStateView(
                  title: 'No announcements sent',
                  subtitle: 'Leaders can compose scoped church, branch, or group broadcasts.',
                  icon: LucideIcons.bell,
                )
              : SpatialGlassPanel(
                  title: 'Announcements (${_announcements.length})',
                  icon: LucideIcons.bell,
                  child: Column(
                    children: [
                      for (var i = 0; i < _announcements.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        Builder(builder: (context) {
                          final m = _announcements[i] as Map<String, dynamic>;
                          return ListTile(
                            leading: const Icon(LucideIcons.bell, color: DesignTokens.primaryPressed),
                            title: Text(m['title']?.toString() ?? 'Announcement', style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text('${m['audienceType']} · ${m['uniqueRecipientCount'] ?? 0} recipients · ${m['status']}'),
                            trailing: const Icon(LucideIcons.chevronRight),
                            onTap: () => context.push('/messages/announcements/${m['id']}'),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
      ],
    );

    return Scaffold(
      appBar: hideTopBar ? null : AppBar(title: const Text('Messages')),
      floatingActionButton: canBroadcast
          ? Padding(
              padding: EdgeInsets.only(bottom: isDesktop ? 28 : 84),
              child: FloatingActionButton.extended(
                key: _broadcastFabKey,
                onPressed: _openBroadcastFlyout,
                backgroundColor: DesignTokens.accentGreen,
                foregroundColor: DesignTokens.accentGreenInk,
                icon: const Icon(LucideIcons.plus),
                label: const Text('Broadcast'),
              ),
            )
          : null,
      body: SpatialBackdropShell(
        child: isDesktop
            ? SpatialDesktopPageFrame(
                onRefresh: _load,
                onQuickAdd: () => context.go('/activities'),
                child: bodyContent,
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 120),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1280),
                      child: bodyContent,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// M02: Conversation Thread with Text, Voice Note Metadata & Attachment Picker
class ThreadScreen extends ConsumerStatefulWidget {
  final String conversationId;
  const ThreadScreen({super.key, required this.conversationId});

  @override
  ConsumerState<ThreadScreen> createState() => _ThreadScreenState();
}

class _ThreadScreenState extends ConsumerState<ThreadScreen> {
  final _msgCtrl = TextEditingController();
  List<dynamic> _messages = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final res = await ref.read(apiClientProvider).getJson(
        '/conversations/${widget.conversationId}',
        tenantId: ref.read(authSessionProvider).activeTenantId,
      );
      if (mounted) {
        setState(() {
          _messages = res['messages'] as List<dynamic>? ?? const [];
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _send() async {
    if (_msgCtrl.text.trim().isEmpty) return;
    await ref.read(syncOutboxProvider.notifier).submitOrQueue(
      actionType: 'chat_message',
      endpointPath: '/messages',
      payload: {
        'conversationId': widget.conversationId,
        'messageType': 'text',
        'bodyText': _msgCtrl.text.trim(),
      },
    );
    _msgCtrl.clear();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Conversation Thread')),
      body: Column(
        children: [
          Expanded(
            child: _error != null
                ? Padding(
                    padding: const EdgeInsets.all(DesignTokens.space16),
                    child: ErrorRetryView(message: _error!, onRetry: _load),
                  )
                : _loading
                ? const SpatialListSkeleton()
                : ListView.builder(
                    padding: const EdgeInsets.all(DesignTokens.space16),
                    itemCount: _messages.length,
                    itemBuilder: (_, i) {
                      final m = _messages[i] as Map<String, dynamic>;
                      return Card(
                        child: ListTile(
                          leading: Icon(m['messageType'] == 'voice' ? LucideIcons.mic : LucideIcons.messageSquare),
                          title: Text(m['bodyText']?.toString() ?? m['attachmentObjectPath']?.toString() ?? '(Voice note)'),
                          subtitle: Text('By ${m['senderUid']} · ${m['messageType']}'),
                        ),
                      );
                    },
                  ),
          ),
          Container(
            padding: const EdgeInsets.all(DesignTokens.space12),
            decoration: const BoxDecoration(
              color: DesignTokens.surface,
              border: Border(top: BorderSide(color: DesignTokens.border)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      decoration: InputDecoration(
                        hintText: 'Write a message...',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SendActionButton(
                    label: 'Send',
                    hoverLabel: 'Send Now',
                    onPressed: _send,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// M03: Scoped Broadcast Composer with Live Deduplicated Audience Preview
class BroadcastComposerScreen extends ConsumerStatefulWidget {
  const BroadcastComposerScreen({super.key});

  @override
  ConsumerState<BroadcastComposerScreen> createState() => _BroadcastComposerScreenState();
}

class _BroadcastComposerScreenState extends ConsumerState<BroadcastComposerScreen> {
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  String _audienceType = 'branch';
  Map<String, dynamic>? _preview;
  String? _error;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  List<String> _audienceIds() {
    final session = ref.read(authSessionProvider);
    final branches = session.tenantContext?.branches ?? const [];
    final branchId = session.selectedBranchId ?? (branches.isNotEmpty ? branches.first.id : null);
    if (_audienceType == 'branch' && branchId != null) return [branchId];
    return const [];
  }

  Future<void> _previewAudience() async {
    setState(() { _error = null; });
    try {
      final res = await ref.read(apiClientProvider).postJson(
        '/announcements/preview',
        tenantId: ref.read(authSessionProvider).activeTenantId,
        body: {'audienceType': _audienceType, 'audienceIds': _audienceIds()},
      );
      if (mounted) setState(() => _preview = res);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _send() async {
    setState(() => _error = null);
    try {
      final session = ref.read(authSessionProvider);
      await ref.read(apiClientProvider).postJson(
        '/announcements',
        tenantId: session.activeTenantId,
        body: {
          'audienceType': _audienceType,
          'audienceIds': _audienceIds(),
          'title': _titleCtrl.text.trim(),
          'bodyText': _bodyCtrl.text.trim(),
        },
      );
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Compose Scoped Broadcast')),
      body: ListView(
        padding: const EdgeInsets.all(DesignTokens.space16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _audienceType,
                    decoration: const InputDecoration(labelText: 'Target Audience'),
                    items: const [
                      DropdownMenuItem(value: 'all_church', child: Text('All Church (Senior Pastor Only)')),
                      DropdownMenuItem(value: 'all_pastors', child: Text('All Pastors (Senior Pastor Only)')),
                      DropdownMenuItem(value: 'all_leaders', child: Text('All Leaders')),
                      DropdownMenuItem(value: 'branch', child: Text('Active Branch')),
                      DropdownMenuItem(value: 'assigned_members', child: Text('My Assigned Care Members')),
                    ],
                    onChanged: (v) => setState(() => _audienceType = v ?? 'branch'),
                  ),
                  const SizedBox(height: 12),
                  TextField(controller: _titleCtrl, decoration: const InputDecoration(labelText: 'Announcement Title *')),
                  const SizedBox(height: 12),
                  TextField(controller: _bodyCtrl, maxLines: 4, decoration: const InputDecoration(labelText: 'Message Body *')),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _previewAudience, child: const Text('Preview Deduplicated Recipient Count')),
                  if (_preview != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Unique Recipients: ${_preview!['uniqueRecipientCount']} · In-App Reachable: ${_preview!['inAppReachableCount']} · No Account: ${_preview!['unreachableNoAccountCount']}',
                      style: const TextStyle(fontWeight: FontWeight.w700, color: DesignTokens.primary),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!, style: const TextStyle(color: DesignTokens.danger)),
                  ],
                  const SizedBox(height: 16),
                  SendActionButton(
                    label: 'Send Scoped Announcement',
                    hoverLabel: 'Send Announcement Now',
                    onPressed: _send,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// M04: Announcement Detail, Acknowledge & Private Reply
class AnnouncementDetailScreen extends ConsumerStatefulWidget {
  final String announcementId;
  const AnnouncementDetailScreen({super.key, required this.announcementId});

  @override
  ConsumerState<AnnouncementDetailScreen> createState() => _AnnouncementDetailScreenState();
}

class _AnnouncementDetailScreenState extends ConsumerState<AnnouncementDetailScreen> {
  final _replyCtrl = TextEditingController();
  String? _statusMsg;

  @override
  void dispose() {
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _act(String action) async {
    await ref.read(apiClientProvider).postJson(
      '/announcements/act',
      tenantId: ref.read(authSessionProvider).activeTenantId,
      body: {
        'announcementId': widget.announcementId,
        'action': action,
        if (action == 'private_reply') 'replyText': _replyCtrl.text.trim(),
      },
    );
    _replyCtrl.clear();
    if (mounted) setState(() => _statusMsg = 'Action "$action" recorded.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Announcement')),
      body: ListView(
        padding: const EdgeInsets.all(DesignTokens.space16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Announcement ID: ${widget.announcementId}', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () => _act('acknowledge'),
                    icon: const Icon(LucideIcons.checkCircle, size: 16),
                    label: const Text('Acknowledge Read'),
                  ),
                  const SizedBox(height: 12),
                  TextField(controller: _replyCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Private Reply to Sender')),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: () => _act('private_reply'), child: const Text('Send Private Reply')),
                  if (_statusMsg != null) ...[
                    const SizedBox(height: 12),
                    Text(_statusMsg!, style: const TextStyle(color: DesignTokens.success)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BroadcastFlyoutCard extends ConsumerStatefulWidget {
  final VoidCallback onSent;

  const _BroadcastFlyoutCard({required this.onSent});

  @override
  ConsumerState<_BroadcastFlyoutCard> createState() =>
      _BroadcastFlyoutCardState();
}

class _BroadcastFlyoutCardState extends ConsumerState<_BroadcastFlyoutCard> {
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  String _audienceType = 'branch';
  Map<String, dynamic>? _preview;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  List<String> _audienceIds() {
    final session = ref.read(authSessionProvider);
    final branches = session.tenantContext?.branches ?? const [];
    final branchId = session.selectedBranchId ?? (branches.isNotEmpty ? branches.first.id : null);
    if (_audienceType == 'branch' && branchId != null) return [branchId];
    return const [];
  }

  Future<void> _previewAudience() async {
    setState(() => _error = null);
    try {
      final res = await ref.read(apiClientProvider).postJson(
        '/announcements/preview',
        tenantId: ref.read(authSessionProvider).activeTenantId,
        body: {'audienceType': _audienceType, 'audienceIds': _audienceIds()},
      );
      if (mounted) setState(() => _preview = res);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _send() async {
    final title = _titleCtrl.text.trim();
    final body = _bodyCtrl.text.trim();
    if (title.isEmpty || body.isEmpty) {
      setState(() => _error = 'Please enter both an announcement title and message body.');
      return;
    }

    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      final session = ref.read(authSessionProvider);
      await ref.read(apiClientProvider).postJson(
        '/announcements',
        tenantId: session.activeTenantId,
        body: {
          'audienceType': _audienceType,
          'audienceIds': _audienceIds(),
          'title': title,
          'bodyText': body,
        },
      );
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Broadcast "$title" sent')),
        );
      }
      widget.onSent();
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = 'Could not send broadcast: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF141824),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.65),
                blurRadius: 32,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: DesignTokens.primary.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(LucideIcons.megaphone, size: 17, color: DesignTokens.primary),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'New Broadcast',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(LucideIcons.x, size: 18, color: DesignTokens.inkSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (_error != null) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: DesignTokens.danger.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: DesignTokens.danger.withValues(alpha: 0.45)),
                    ),
                    child: Text(_error!, style: const TextStyle(fontSize: 12, color: Colors.white)),
                  ),
                ],
                const Text(
                  'Target Audience',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: DesignTokens.inkSecondary),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final item in const [
                      ('all_church', 'All Church'),
                      ('all_pastors', 'All Pastors'),
                      ('all_leaders', 'All Leaders'),
                      ('branch', 'Active Branch'),
                      ('assigned_members', 'My Care Members'),
                    ])
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(item.$2, style: const TextStyle(fontSize: 11.5)),
                        selected: _audienceType == item.$1,
                        onSelected: (_) => setState(() => _audienceType = item.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _titleCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Announcement Title *',
                    hintText: 'e.g. Midweek Prayer & Fasting',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _bodyCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Message Body *',
                    hintText: 'Write your announcement message...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _previewAudience,
                    icon: const Icon(LucideIcons.users, size: 14),
                    label: const Text('Preview Recipients'),
                  ),
                ),
                if (_preview != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Unique Recipients: ${_preview!['uniqueRecipientCount']} · In-App: ${_preview!['inAppReachableCount']} · No Account: ${_preview!['unreachableNoAccountCount']}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: DesignTokens.primary,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _sending ? null : _send,
                      icon: const Icon(LucideIcons.send, size: 15),
                      label: Text(_sending ? 'Sending...' : 'Send Broadcast'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
