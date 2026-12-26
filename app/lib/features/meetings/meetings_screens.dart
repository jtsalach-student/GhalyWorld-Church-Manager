import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/design_tokens.dart';
import '../../shared/widgets/common_widgets.dart';

/// V01: Online Meeting Pre-Join Lobby
class PreJoinLobbyScreen extends ConsumerStatefulWidget {
  final String activityId;
  const PreJoinLobbyScreen({super.key, required this.activityId});

  @override
  ConsumerState<PreJoinLobbyScreen> createState() => _PreJoinLobbyScreenState();
}

class _PreJoinLobbyScreenState extends ConsumerState<PreJoinLobbyScreen> {
  String _joinMode = 'audio_only'; // audio_video | audio_only | listen_only
  bool _micAllowed = false;
  bool _camAllowed = false;
  bool _joining = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_checkPermissions);
  }

  Future<void> _checkPermissions() async {
    try {
      final devices = await lk.Hardware.instance.enumerateDevices();
      final hasAudio = devices.any((d) => d.kind == 'audioinput');
      final hasVideo = devices.any((d) => d.kind == 'videoinput');
      if (mounted) {
        setState(() {
          _micAllowed = hasAudio;
          _camAllowed = hasVideo;
        });
      }
    } catch (_) {
      // Browser/desktop permission denied or unavailable; Listen-Only remains selectable.
    }
  }

  Future<void> _join() async {
    setState(() { _joining = true; _error = null; });
    try {
      final res = await ref.read(apiClientProvider).postJson(
        '/meetings/token',
        tenantId: ref.read(authSessionProvider).activeTenantId,
        body: {
          'activityId': widget.activityId,
          'listenOnly': _joinMode == 'listen_only',
        },
      );
      if (!mounted) return;
      context.push(
        '/meetings/${widget.activityId}/live',
        extra: {
          'serverUrl': res['serverUrl'],
          'token': res['token'],
          'roomName': res['roomName'],
          'listenOnly': _joinMode == 'listen_only',
          'enableVideo': _joinMode == 'audio_video',
        },
      );
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = '${e.code}: ${e.message}'; _joining = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _joining = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pre-Join Meeting Lobby')),
      body: ListView(
        padding: const EdgeInsets.all(DesignTokens.space16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Device & Permission Readiness', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text('Microphone: ${_micAllowed ? "Ready" : "Not granted — Listen-Only remains available"}'),
                  Text('Camera: ${_camAllowed ? "Ready" : "Off / Denied"}'),
                  if (!_micAllowed)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(onPressed: _checkPermissions, child: const Text('Re-check Device Permissions')),
                    ),
                  const Divider(),
                  Container(
                    padding: const EdgeInsets.all(DesignTokens.space12),
                    decoration: BoxDecoration(
                      color: DesignTokens.softSurface,
                      borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
                    ),
                    child: const Text(
                      'Attendance Interval & Recording Notice: Joining this session records verified room join/leave durations for Church Metrics online attendance. If recording is enabled by the church host, participants are notified on join.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: DesignTokens.space16),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'audio_only', label: Text('Audio')),
                      ButtonSegment(value: 'audio_video', label: Text('Video')),
                      ButtonSegment(value: 'listen_only', label: Text('Listen Only')),
                    ],
                    selected: {_joinMode},
                    onSelectionChanged: (s) => setState(() => _joinMode = s.first),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: const TextStyle(color: DesignTokens.danger)),
                  ],
                  const SizedBox(height: DesignTokens.space16),
                  ElevatedButton.icon(
                    onPressed: _joining ? null : _join,
                    icon: const Icon(LucideIcons.video, size: 18),
                    label: Text(_joining ? 'Requesting Token...' : 'Join Meeting Room'),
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

/// V02: Live Voice/Video Room (Hides Bottom Capsule Navigation)
class LiveMeetingRoomScreen extends ConsumerStatefulWidget {
  final String activityId;
  final Map<String, dynamic>? connectionExtra;

  const LiveMeetingRoomScreen({
    super.key,
    required this.activityId,
    this.connectionExtra,
  });

  @override
  ConsumerState<LiveMeetingRoomScreen> createState() => _LiveMeetingRoomScreenState();
}

class _LiveMeetingRoomScreenState extends ConsumerState<LiveMeetingRoomScreen> {
  lk.Room? _room;
  bool _micMuted = false;
  bool _camEnabled = false;
  String? _status;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(hideBottomNavProvider.notifier).setHidden(true);
      _connect();
    });
  }

  Future<void> _connect() async {
    final extra = widget.connectionExtra ?? const {};
    final url = extra['serverUrl'] as String?;
    final token = extra['token'] as String?;
    final listenOnly = extra['listenOnly'] == true;
    final enableVideo = extra['enableVideo'] == true;
    if (url == null || token == null) {
      setState(() => _error = 'Missing LiveKit token or server URL. Start from Pre-Join Lobby.');
      return;
    }

    final room = lk.Room();
    room.addListener(() {
      if (mounted) setState(() {});
    });
    try {
      await room.connect(url, token);
      if (!listenOnly) {
        await room.localParticipant?.setMicrophoneEnabled(true);
        if (enableVideo) {
          await room.localParticipant?.setCameraEnabled(true);
        }
      }
      if (mounted) {
        setState(() {
          _room = room;
          _micMuted = listenOnly;
          _camEnabled = enableVideo && !listenOnly;
          _status = 'Connected (${room.name ?? extra['roomName']})';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'LiveKit connection failed: $e');
    }
  }

  Future<void> _leave() async {
    await _room?.disconnect();
    ref.read(hideBottomNavProvider.notifier).setHidden(false);
    if (mounted) context.go('/meetings/${widget.activityId}/summary');
  }

  @override
  void dispose() {
    _room?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remotes = _room?.remoteParticipants.values.toList() ?? const [];

    return PopScope(
      onPopInvokedWithResult: (_, _) => ref.read(hideBottomNavProvider.notifier).setHidden(false),
      child: Scaffold(
        appBar: AppBar(title: Text(_status ?? 'Live Meeting Room')),
        body: Padding(
          padding: const EdgeInsets.all(DesignTokens.space16),
          child: _error != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ErrorRetryView(message: _error!, onRetry: _connect),
                    const SizedBox(height: 12),
                    ElevatedButton(onPressed: _leave, child: const Text('Exit Room')),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(DesignTokens.space16),
                        child: Text(
                          'Participants connected: ${remotes.length + (_room != null ? 1 : 0)}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView.builder(
                        itemCount: remotes.length,
                        itemBuilder: (_, i) {
                          final p = remotes[i];
                          return Card(
                            child: ListTile(
                              leading: const Icon(LucideIcons.users, color: DesignTokens.primary),
                              title: Text(p.name.isNotEmpty ? p.name : p.identity),
                              subtitle: Text(p.isMuted ? 'Muted' : 'Speaking / Unmuted'),
                            ),
                          );
                        },
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () async {
                            final next = !_micMuted;
                            await _room?.localParticipant?.setMicrophoneEnabled(!next);
                            setState(() => _micMuted = next);
                          },
                          icon: Icon(_micMuted ? LucideIcons.micOff : LucideIcons.mic),
                          label: Text(_micMuted ? 'Unmute' : 'Mute'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final next = !_camEnabled;
                            await _room?.localParticipant?.setCameraEnabled(next);
                            setState(() => _camEnabled = next);
                          },
                          icon: const Icon(LucideIcons.video),
                          label: Text(_camEnabled ? 'Stop Cam' : 'Start Cam'),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: DesignTokens.danger),
                          onPressed: _leave,
                          child: const Text('Leave Meeting'),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// V03: Post-Meeting Attendance & Verified Interval Summary
class MeetingSummaryScreen extends ConsumerStatefulWidget {
  final String activityId;
  const MeetingSummaryScreen({super.key, required this.activityId});

  @override
  ConsumerState<MeetingSummaryScreen> createState() => _MeetingSummaryScreenState();
}

class _MeetingSummaryScreenState extends ConsumerState<MeetingSummaryScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _summary;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    try {
      final res = await ref.read(apiClientProvider).getJson(
        '/meetings/summary/${widget.activityId}',
        tenantId: ref.read(authSessionProvider).activeTenantId,
      );
      if (mounted) setState(() { _summary = res; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final intervals = _summary?['intervals'] as List<dynamic>? ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Post-Meeting Attendance Summary')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Padding(padding: const EdgeInsets.all(16), child: ErrorRetryView(message: _error!, onRetry: _load))
              : ListView(
                  padding: const EdgeInsets.all(DesignTokens.space16),
                  children: [
                    Card(
                      child: ListTile(
                        title: const Text('Verified Online Attendance Intervals'),
                        subtitle: Text('Recorded intervals: ${intervals.length}'),
                      ),
                    ),
                    ...intervals.map((x) {
                      final m = x as Map<String, dynamic>;
                      return Card(
                        child: ListTile(
                          title: Text('${m['userUid'] ?? m['participantSid']}'),
                          subtitle: Text('Joined ${m['joinedAtUtc']} · Duration ${m['durationSeconds'] ?? 0}s'),
                        ),
                      );
                    }),
                  ],
                ),
    );
  }
}
