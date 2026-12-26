import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../../core/providers/app_providers.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/design_tokens.dart';
import '../../shared/widgets/error_handling.dart';
import '../../shared/widgets/motion_widgets.dart';
import '../../shared/widgets/spatial_widgets.dart';
import 'secure_password_field.dart';

/// A01: Sign In / Create Account
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen>
    with SingleTickerProviderStateMixin {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _passFocus = FocusNode();
  late final AnimationController _flyController;
  late final Animation<double> _flyFade;
  late final Animation<Offset> _flySlide;
  bool _busy = false;
  bool _confirmedSuccess = false;
  bool _passFocused = false;
  String? _error;
  int _passwordShakeTrigger = 0;

  @override
  void initState() {
    super.initState();
    _passFocus.addListener(() {
      if (mounted && _passFocused != _passFocus.hasFocus) {
        setState(() => _passFocused = _passFocus.hasFocus);
      }
    });
    _flyController = AnimationController(
      vsync: this,
      duration: MotionTokens.loginFlyIn,
    );
    _flyFade = CurvedAnimation(
      parent: _flyController,
      curve: MotionTokens.enterCurve,
    );
    _flySlide = Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _flyController,
            curve: MotionTokens.enterCurve,
          ),
        );
    _flyController.forward();
  }

  @override
  void dispose() {
    _flyController.dispose();
    _passFocus.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim();
    final password = _passCtrl.text;

    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      setState(() {
        _error = 'Please enter a valid email address.';
      });
      return;
    }

    if (password.isEmpty) {
      setState(() {
        _error = 'Please enter your password.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authSessionProvider.notifier)
          .signInUser(email: email, password: password);
      if (!mounted) return;
      setState(() => _confirmedSuccess = true);
      AppFeedbackSound.playConfirmedIfEnabled(ref);
      await Future.delayed(
        MotionTokens.isReducedMotion(
              context,
              appPref: ref.read(appPreferencesProvider).reduceMotion,
            )
            ? Duration.zero
            : MotionTokens.successPulse,
      );
      if (!mounted) return;
      final session = ref.read(authSessionProvider);
      if (session.workspaces.isEmpty) {
        context.go('/setup');
      } else {
        context.go('/today');
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.isNetworkError
              ? 'Could not reach the church server (${e.message}). Please check your internet connection and try again.'
              : 'Sign in error (${e.statusCode}): ${e.message}';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _passwordShakeTrigger++;
          _error = e.toString().replaceFirst('Bad state: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 820;

    final reduced = MotionTokens.isReducedMotion(
      context,
      appPref: ref.watch(appPreferencesProvider).reduceMotion,
    );

    final canSubmit =
        !_busy &&
        _emailCtrl.text.trim().contains('@') &&
        _emailCtrl.text.trim().contains('.') &&
        _passCtrl.text.isNotEmpty;

    final formPane = Container(
      padding: EdgeInsets.all(isWide ? 26 : 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: const Color(0x220B1128),
        border: Border.all(
          color: _passFocused
              ? const Color(0xAA93C5FD)
              : const Color(0x45FFFFFF),
          width: _passFocused ? 1.5 : 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x28050A1F),
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Sign In',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AuthPrivacyCompanion(
                  lookingAway: _passFocused,
                  reducedMotion: reduced,
                ),
              ],
            ),
            const SizedBox(height: DesignTokens.space20),
            TextField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [
                AutofillHints.email,
                AutofillHints.username,
              ],
              style: const TextStyle(color: Colors.white, fontSize: 15),
              onChanged: (_) => setState(() => _error = null),
              decoration:
                  glassInputDecoration(
                    label: 'Email Address',
                    prefixIcon: LucideIcons.mail,
                  ).copyWith(
                    errorText:
                        _emailCtrl.text.trim().isNotEmpty &&
                            (!_emailCtrl.text.contains('@') ||
                                !_emailCtrl.text.contains('.'))
                        ? 'Enter a valid email address'
                        : null,
                  ),
            ),
            const SizedBox(height: 14),
            MotionShake(
              trigger: _passwordShakeTrigger,
              child: SecurePasswordField(
                controller: _passCtrl,
                focusNode: _passFocus,
                showStrengthAndSuggest: false,
                reducedMotion: reduced,
                onChanged: (_) => setState(() => _error = null),
                onSubmitted: _busy ? null : _submit,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: DesignTokens.space12),
              TypedErrorBanner(
                error: _error!,
                darkSurface: true,
                onRetry: _submit,
              ),
            ],
            const SizedBox(height: 18),
            MotionPressScale(
              child: AnimatedContainer(
                duration: reduced
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: canSubmit
                      ? [
                          BoxShadow(
                            color:
                                (_confirmedSuccess
                                        ? DesignTokens.success
                                        : const Color(0xFF93C5FD))
                                    .withValues(alpha: 0.35),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ]
                      : null,
                ),
                child: ElevatedButton(
                  onPressed: canSubmit ? _submit : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _confirmedSuccess
                        ? DesignTokens.success
                        : DesignTokens.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.white.withValues(
                      alpha: 0.25,
                    ),
                    disabledForegroundColor: Colors.white.withValues(
                      alpha: 0.65,
                    ),
                    minimumSize: const Size(double.infinity, 52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: AnimatedSwitcher(
                    duration: reduced
                        ? Duration.zero
                        : MotionTokens.buttonPress,
                    child: _confirmedSuccess
                        ? const Row(
                            key: ValueKey('confirmed'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(LucideIcons.check, size: 18),
                              SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Signed in',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : _busy
                        ? const Row(
                            key: ValueKey('busy'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 10),
                              Flexible(
                                child: Text(
                                  'Signing in...',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : const Row(
                            key: ValueKey('idle'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  'Sign In',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              SizedBox(width: 8),
                              Icon(LucideIcons.arrowRight, size: 17),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    const highlights = [
      (
        LucideIcons.barChart3,
        'Live Attendance & Giving Charts',
        'Track Sunday, midweek & offering momentum in real time',
      ),
      (
        LucideIcons.receiptText,
        'Expenses & Net Balance',
        'Log ministry expenses and monitor church stewardship',
      ),
      (
        LucideIcons.building2,
        'Multi-Branch Oversight',
        'Compare branch health, care follow-ups & pastoral leaders',
      ),
      (
        LucideIcons.wifiOff,
        'Offline-First Sync',
        'Record stats anywhere and sync automatically to Postgres',
      ),
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GlassmorphismBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isWide ? 32 : 16,
                vertical: isWide ? 28 : 16,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isWide ? 980 : 480),
                child: FadeTransition(
                  opacity: reduced
                      ? const AlwaysStoppedAnimation(1.0)
                      : _flyFade,
                  child: SlideTransition(
                    position: reduced
                        ? const AlwaysStoppedAnimation(Offset.zero)
                        : _flySlide,
                    child: GlassmorphismCard(
                      padding: EdgeInsets.all(isWide ? 36 : 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            runSpacing: 10,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      gradient: const LinearGradient(
                                        colors: [
                                          DesignTokens.primary,
                                          DesignTokens.highlight,
                                        ],
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: DesignTokens.spatialGlowBlue,
                                          blurRadius: 12,
                                          offset: Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      LucideIcons.church,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const Flexible(
                                    child: Text(
                                      'GhalyWorld Church Manager',
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  MotionPressScale(
                                    child: TextButton.icon(
                                      onPressed: () => context.push('/setup'),
                                      style: TextButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        backgroundColor: const Color(
                                          0x20FFFFFF,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 10,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                      icon: const Icon(
                                        LucideIcons.building2,
                                        size: 15,
                                      ),
                                      label: const Text(
                                        'Set Up a Church',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                  MotionPressScale(
                                    child: OutlinedButton.icon(
                                      onPressed: () =>
                                          context.push('/accept-invite'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        backgroundColor: const Color(
                                          0x28FFFFFF,
                                        ),
                                        side: const BorderSide(
                                          color: Color(0x99FFFFFF),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 10,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                      icon: const Icon(
                                        LucideIcons.userPlus,
                                        size: 15,
                                      ),
                                      label: const Text(
                                        'Accept Leader Invite',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          SizedBox(height: isWide ? 32 : 20),
                          if (isWide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  flex: 5,
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 32),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Text(
                                          'Shepherd your\nchurch with clarity.',
                                          style: TextStyle(
                                            fontSize: 36,
                                            height: 1.1,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                            letterSpacing: -0.9,
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        Container(
                                          width: 110,
                                          height: 3,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                            gradient: const LinearGradient(
                                              colors: [
                                                DesignTokens.primary,
                                                DesignTokens.highlight,
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 18),
                                        for (
                                          var i = 0;
                                          i < highlights.length;
                                          i++
                                        ) ...[
                                          MotionFadeSlideIn(
                                            delay: Duration(
                                              milliseconds: 60 * (i + 1),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 10,
                                              ),
                                              child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.all(7),
                                                    decoration: BoxDecoration(
                                                      color: const Color(
                                                        0x22FFFFFF,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            10,
                                                          ),
                                                    ),
                                                    child: Icon(
                                                      highlights[i].$1,
                                                      size: 15,
                                                      color: DesignTokens
                                                          .primaryPressed,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 11),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          highlights[i].$2,
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 13.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color: Colors
                                                                    .white,
                                                              ),
                                                        ),
                                                        Text(
                                                          highlights[i].$3,
                                                          style: TextStyle(
                                                            fontSize: 12,
                                                            color: Colors.white
                                                                .withValues(
                                                                  alpha: 0.76,
                                                                ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                                Expanded(flex: 5, child: formPane),
                              ],
                            )
                          else ...[
                            const Text(
                              'Shepherd your church with clarity.',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Live attendance, expenses, pastoral care & branch performance.',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                            const SizedBox(height: 16),
                            formPane,
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A02: Church & Primary Branch Setup Wizard
class ChurchSetupScreen extends ConsumerStatefulWidget {
  const ChurchSetupScreen({super.key});

  @override
  ConsumerState<ChurchSetupScreen> createState() => _ChurchSetupScreenState();
}

class _ChurchPlanOption {
  const _ChurchPlanOption({
    required this.code,
    required this.title,
    required this.subtitle,
    required this.monthlyMinorGhs,
    required this.annualMinorGhs,
    required this.keyFeatures,
    this.isPopular = false,
  });

  final String code;
  final String title;
  final String subtitle;
  final int monthlyMinorGhs;
  final int annualMinorGhs;
  final List<String> keyFeatures;
  final bool isPopular;

  int get annualSavingsMinor => (monthlyMinorGhs * 12) - annualMinorGhs;
}

const List<_ChurchPlanOption> _kChurchPlanOptions = [
  _ChurchPlanOption(
    code: 'starter',
    title: 'Starter',
    subtitle: 'Free for churches with 1 branch & up to 200 members',
    monthlyMinorGhs: 0,
    annualMinorGhs: 0,
    keyFeatures: [
      '1 branch & up to 200 members',
      'Attendance, first-timers & Sunday reports',
      'Offline-first sync for unstable networks',
    ],
  ),
  _ChurchPlanOption(
    code: 'standard',
    title: 'Standard Ministry',
    subtitle: 'Everything growing churches need every week',
    monthlyMinorGhs: 25000,
    annualMinorGhs: 250000,
    isPopular: true,
    keyFeatures: [
      'Up to 3 branches & unlimited members',
      'Live audio/video streaming & recordings',
      'Two-person finance approvals & payroll',
    ],
  ),
  _ChurchPlanOption(
    code: 'network',
    title: 'Multi-Branch Network',
    subtitle: 'Built for denominations & multi-campus churches',
    monthlyMinorGhs: 65000,
    annualMinorGhs: 650000,
    keyFeatures: [
      'Unlimited branches & regional oversight',
      'Cross-campus pastor accountability & KPIs',
      'Dedicated onboarding & priority support',
    ],
  ),
];

class _ChurchSetupScreenState extends ConsumerState<ChurchSetupScreen> {
  final _churchCtrl = TextEditingController();
  final _branchCtrl = TextEditingController(text: 'Main Campus');
  final _codeCtrl = TextEditingController(text: 'MAIN');
  final _leaderCtrl = TextEditingController();
  final _leaderEmailCtrl = TextEditingController();
  final _leaderPhoneCtrl = TextEditingController();
  final _leaderPassCtrl = TextEditingController();
  final _leaderConfirmPassCtrl = TextEditingController();
  final _currencyCtrl = TextEditingController(text: 'GHS');
  final _timezoneCtrl = TextEditingController(text: 'Africa/Accra');
  final _sundayCtrl = TextEditingController();
  final String _idempotencyKey = const Uuid().v4();

  String _selectedPlanCode = 'starter';
  String _billingCycle = 'monthly';
  int _currentStage = 0;
  String? _pendingPaymentReference;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (ref.read(authSessionProvider).isAuthenticated) {
      _currentStage = 1;
    }
  }

  @override
  void dispose() {
    _churchCtrl.dispose();
    _branchCtrl.dispose();
    _codeCtrl.dispose();
    _leaderCtrl.dispose();
    _leaderEmailCtrl.dispose();
    _leaderPhoneCtrl.dispose();
    _leaderPassCtrl.dispose();
    _leaderConfirmPassCtrl.dispose();
    _currencyCtrl.dispose();
    _timezoneCtrl.dispose();
    _sundayCtrl.dispose();
    super.dispose();
  }

  _ChurchPlanOption get _selectedPlan => _kChurchPlanOptions.firstWhere(
    (p) => p.code == _selectedPlanCode,
    orElse: () => _kChurchPlanOptions.first,
  );

  int get _dueAmountMinor {
    final p = _selectedPlan;
    return _billingCycle == 'annual' ? p.annualMinorGhs : p.monthlyMinorGhs;
  }

  String _primaryCtaLabel() {
    if (_dueAmountMinor <= 0) {
      return 'Create Free Church Workspace & Open Dashboard';
    }
    final major = (_dueAmountMinor / 100).toStringAsFixed(2);
    final suffix = _billingCycle == 'annual' ? '/yr' : '/mo';
    return 'Continue to secure Paystack checkout · GHS $major$suffix';
  }

  String? _validateStage0(AuthSessionState session) {
    if (session.isAuthenticated) return null;
    if (_leaderCtrl.text.trim().length < 2) {
      return 'Please enter the Senior Pastor full name (at least 2 characters).';
    }
    final email = _leaderEmailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      return 'Please enter a valid Senior Pastor email address.';
    }
    if (_leaderPhoneCtrl.text.trim().length < 7) {
      return 'Please enter a valid Senior Pastor phone number.';
    }
    if (_leaderPassCtrl.text.length < 8) {
      return 'Please enter a password of at least 8 characters.';
    }
    if (_leaderConfirmPassCtrl.text != _leaderPassCtrl.text) {
      return 'Senior Pastor passwords do not match.';
    }
    return null;
  }

  String? _validateStage1() {
    if (_churchCtrl.text.trim().length < 2) {
      return 'Please enter a church name (at least 2 characters).';
    }
    if (_branchCtrl.text.trim().length < 2) {
      return 'Please enter a primary branch name (at least 2 characters).';
    }
    if (_currencyCtrl.text.trim().length != 3) {
      return 'Currency must be a 3-letter code (e.g. GHS, USD, GBP).';
    }
    if (_timezoneCtrl.text.trim().length < 3) {
      return 'Please enter a valid IANA timezone (e.g. Africa/Accra).';
    }
    final sunday = _sundayCtrl.text.trim();
    if (sunday.isNotEmpty) {
      final m = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(sunday);
      if (m == null) {
        return 'Sunday service time must use HH:MM format (e.g. 09:00).';
      }
      final hh = int.parse(m.group(1)!);
      final mm = int.parse(m.group(2)!);
      if (hh > 23 || mm > 59) {
        return 'Sunday service time must be a valid 24-hour time (00:00–23:59).';
      }
    }
    return null;
  }

  String? _validateInputs(AuthSessionState session) {
    return _validateStage0(session) ?? _validateStage1();
  }

  void _nextStage() {
    final session = ref.read(authSessionProvider);
    final err = _currentStage == 0
        ? _validateStage0(session)
        : _validateStage1();
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _error = null;
      if (_currentStage < 2) _currentStage++;
    });
  }

  void _prevStage() {
    final minStage = ref.read(authSessionProvider).isAuthenticated ? 1 : 0;
    setState(() {
      _error = null;
      if (_currentStage > minStage) _currentStage--;
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    final currentSession = ref.read(authSessionProvider);
    final validationError = _validateInputs(currentSession);
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      // 1. Register / sign up the Senior Pastor account if not already signed in.
      if (!currentSession.isAuthenticated) {
        await ref
            .read(authSessionProvider.notifier)
            .signUpUser(
              displayName: _leaderCtrl.text.trim(),
              email: _leaderEmailCtrl.text.trim(),
              phoneE164: _leaderPhoneCtrl.text.trim(),
              password: _leaderPassCtrl.text,
            );
      }

      String? paymentRef;
      if (_dueAmountMinor > 0) {
        if (_pendingPaymentReference == null) {
          final checkout = await ref
              .read(apiClientProvider)
              .postJson(
                '/billing/checkout',
                body: {
                  'planCode': _selectedPlanCode,
                  'billingCycle': _billingCycle,
                },
              );
          final reference = checkout['referenceCode']?.toString();
          if (reference == null || reference.isEmpty) {
            throw const ApiException(
              statusCode: 502,
              code: 'INVALID_CHECKOUT_RESPONSE',
              message: 'The payment service returned no checkout reference.',
            );
          }
          _pendingPaymentReference = reference;
          if (checkout['status'] != 'paid') {
            final authorizationUrl = checkout['authorizationUrl']?.toString();
            if (authorizationUrl == null || authorizationUrl.isEmpty) {
              throw const ApiException(
                statusCode: 502,
                code: 'INVALID_CHECKOUT_RESPONSE',
                message: 'The payment service returned no checkout URL.',
              );
            }
            final opened = await launchUrl(
              Uri.parse(authorizationUrl),
              mode: LaunchMode.externalApplication,
            );
            if (!opened) {
              throw const ApiException(
                statusCode: 502,
                code: 'CHECKOUT_OPEN_FAILED',
                message: 'Could not open Paystack checkout on this device.',
              );
            }
            if (mounted) {
              setState(() {
                _error = 'Complete checkout in Paystack, return here, then press the button again to verify.';
              });
            }
            return;
          }
        }

        final verification = await ref
            .read(apiClientProvider)
            .postJson(
              '/billing/verify',
              body: {'referenceCode': _pendingPaymentReference},
            );
        if (verification['status'] != 'paid') {
          if (mounted) {
            setState(() {
              _error = 'Paystack has not confirmed this payment yet. Complete checkout and try verification again.';
            });
          }
          return;
        }
        paymentRef = _pendingPaymentReference;
      }

      final res = await ref
          .read(apiClientProvider)
          .postJsonWithHeaders(
            '/tenants/setup',
            extraHeaders: {'x-idempotency-key': _idempotencyKey},
            body: {
              'churchName': _churchCtrl.text.trim(),
              'branchName': _branchCtrl.text.trim(),
              if (_codeCtrl.text.trim().isNotEmpty)
                'branchCode': _codeCtrl.text.trim(),
              'leaderFullName': _leaderCtrl.text.trim().isEmpty
                  ? ref.read(authSessionProvider).displayName
                  : _leaderCtrl.text.trim(),
              if (_leaderPhoneCtrl.text.trim().isNotEmpty)
                'leaderPhone': _leaderPhoneCtrl.text.trim(),
              'currency': _currencyCtrl.text.trim().toUpperCase(),
              'timezone': _timezoneCtrl.text.trim(),
              if (_sundayCtrl.text.trim().isNotEmpty)
                'sundayServiceTime': _sundayCtrl.text.trim(),
              'idempotencyKey': _idempotencyKey,
              'planCode': _selectedPlanCode,
              'billingCycle': _billingCycle,
              'paymentReference': ?paymentRef,
            },
          );
      final createdTenantId = res['tenantId']?.toString();
      final createdBranchId = res['branchId']?.toString();
      await ref
          .read(authSessionProvider.notifier)
          .refreshSession(
            preferredTenantId: createdTenantId,
            preferredBranchId: createdBranchId,
          );
      if (!mounted) return;
      context.go('/today');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.isNetworkError
            ? 'Could not reach the backend database API. Check your connection and try again.'
            : (e.statusCode == 400 || e.statusCode == 409)
            ? e.message
            : 'Database API error (${e.statusCode}): ${e.message}';
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Bad state: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _sectionHeader(String step, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              step,
              style: const TextStyle(
                color: Color(0xFF042F2E),
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authSessionProvider);
    final currency = _currencyCtrl.text.trim().isEmpty
        ? 'GHS'
        : _currencyCtrl.text.trim().toUpperCase();
    final reduced = MotionTokens.isReducedMotion(
      context,
      appPref: ref.watch(appPreferencesProvider).reduceMotion,
    );

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Set Up New Church',
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: GlassmorphismBackdrop(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(DesignTokens.space16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: GlassmorphismCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Church Onboarding & Plan Activation',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Stage ${_currentStage + 1} of 3 — ${switch (_currentStage) {
                          0 => 'Senior Pastor Account & Security',
                          1 => 'Church & Primary Branch Details',
                          _ => 'Subscription Plan & Payment',
                        }}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          for (var i = 0; i < 3; i++) ...[
                            Expanded(
                              child: Container(
                                height: 6,
                                decoration: BoxDecoration(
                                  color: i <= _currentStage
                                      ? const Color(0xFF10B981)
                                      : Colors.white24,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ),
                            if (i < 2) const SizedBox(width: 6),
                          ],
                        ],
                      ),
                      const SizedBox(height: DesignTokens.space20),

                      // STAGE 1: LEADER ACCOUNT & SECURITY
                      if (_currentStage == 0) ...[
                        _sectionHeader(
                          'STEP 1',
                          'Senior Pastor Account & Security',
                        ),
                        if (session.isAuthenticated) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0x3310B981),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFF10B981),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  LucideIcons.shieldCheck,
                                  color: Color(0xFF6EE7B7),
                                  size: 18,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Signed in as ${session.displayName ?? session.email ?? 'Church Leader'}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space12),
                          TextField(
                            controller: _leaderCtrl,
                            style: const TextStyle(color: Colors.white),
                            decoration: glassInputDecoration(
                              label:
                                  'Senior Pastor Full Name (Optional override)',
                              prefixIcon: LucideIcons.user,
                            ),
                          ),
                        ] else ...[
                          TextField(
                            controller: _leaderCtrl,
                            style: const TextStyle(color: Colors.white),
                            decoration: glassInputDecoration(
                              label: 'Senior Pastor Full Name *',
                              prefixIcon: LucideIcons.user,
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space12),
                          TextField(
                            controller: _leaderEmailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            style: const TextStyle(color: Colors.white),
                            decoration: glassInputDecoration(
                              label: 'Leader Email Address *',
                              prefixIcon: LucideIcons.mail,
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space12),
                          TextField(
                            controller: _leaderPhoneCtrl,
                            keyboardType: TextInputType.phone,
                            style: const TextStyle(color: Colors.white),
                            decoration: glassInputDecoration(
                              label:
                                  'Leader Phone Number * (e.g. +233240000000)',
                              prefixIcon: LucideIcons.phone,
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space12),
                          SecurePasswordField(
                            controller: _leaderPassCtrl,
                            label: 'Account Password *',
                            showStrengthAndSuggest: true,
                            reducedMotion: reduced,
                          ),
                          const SizedBox(height: DesignTokens.space12),
                          SecurePasswordField(
                            controller: _leaderConfirmPassCtrl,
                            label: 'Confirm Password *',
                            showStrengthAndSuggest: false,
                            reducedMotion: reduced,
                          ),
                        ],
                      ],

                      // STAGE 2: CHURCH & PRIMARY BRANCH
                      if (_currentStage == 1) ...[
                        _sectionHeader(
                          'STEP 2',
                          'Church & Primary Branch Details',
                        ),
                        TextField(
                          controller: _churchCtrl,
                          style: const TextStyle(color: Colors.white),
                          decoration: glassInputDecoration(
                            label: 'Church Name *',
                            prefixIcon: LucideIcons.church,
                          ),
                        ),
                        const SizedBox(height: DesignTokens.space12),
                        TextField(
                          controller: _branchCtrl,
                          style: const TextStyle(color: Colors.white),
                          decoration: glassInputDecoration(
                            label: 'Primary Branch Name *',
                            prefixIcon: LucideIcons.mapPin,
                          ),
                        ),
                        const SizedBox(height: DesignTokens.space12),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            if (constraints.maxWidth < 360) {
                              return Column(
                                children: [
                                  TextField(
                                    controller: _codeCtrl,
                                    style: const TextStyle(color: Colors.white),
                                    decoration: glassInputDecoration(
                                      label: 'Branch Code',
                                    ),
                                  ),
                                  const SizedBox(height: DesignTokens.space12),
                                  TextField(
                                    controller: _currencyCtrl,
                                    style: const TextStyle(color: Colors.white),
                                    onChanged: (_) => setState(() {}),
                                    decoration: glassInputDecoration(
                                      label: 'Currency (e.g. GHS)',
                                    ),
                                  ),
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _codeCtrl,
                                    style: const TextStyle(color: Colors.white),
                                    decoration: glassInputDecoration(
                                      label: 'Branch Code',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: DesignTokens.space12),
                                Expanded(
                                  child: TextField(
                                    controller: _currencyCtrl,
                                    style: const TextStyle(color: Colors.white),
                                    onChanged: (_) => setState(() {}),
                                    decoration: glassInputDecoration(
                                      label: 'Currency (e.g. GHS)',
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: DesignTokens.space12),
                        TextField(
                          controller: _timezoneCtrl,
                          style: const TextStyle(color: Colors.white),
                          decoration: glassInputDecoration(
                            label: 'Branch Timezone (IANA)',
                          ),
                        ),
                        const SizedBox(height: DesignTokens.space12),
                        TextField(
                          controller: _sundayCtrl,
                          style: const TextStyle(color: Colors.white),
                          decoration: glassInputDecoration(
                            label: 'Sunday Service Time (Optional HH:MM)',
                            hint: 'Leave blank if undecided',
                          ),
                        ),
                      ],

                      // STAGE 3: SUBSCRIPTION PLAN & PAYMENT SYSTEM
                      if (_currentStage == 2) ...[
                        _sectionHeader('STEP 3', 'Choose Your Plan & Activate'),
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: const Color(0x26000000),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () =>
                                      setState(() => _billingCycle = 'monthly'),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _billingCycle == 'monthly'
                                          ? Colors.white
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      'Monthly Billing',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: _billingCycle == 'monthly'
                                            ? const Color(0xFF0F172A)
                                            : Colors.white70,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () =>
                                      setState(() => _billingCycle = 'annual'),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                      horizontal: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _billingCycle == 'annual'
                                          ? const Color(0xFF10B981)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Wrap(
                                      alignment: WrapAlignment.center,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: 6,
                                      runSpacing: 2,
                                      children: [
                                        Text(
                                          'Annual',
                                          style: TextStyle(
                                            color: _billingCycle == 'annual'
                                                ? const Color(0xFF042F2E)
                                                : Colors.white,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _billingCycle == 'annual'
                                                ? const Color(0xFF042F2E)
                                                : const Color(0xFF10B981),
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                          ),
                                          child: Text(
                                            'Save 17% · 2 mos free',
                                            style: TextStyle(
                                              color: _billingCycle == 'annual'
                                                  ? const Color(0xFF6EE7B7)
                                                  : const Color(0xFF042F2E),
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x1F10B981),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0x4D10B981)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.sell_outlined,
                                color: Color(0xFF6EE7B7),
                                size: 15,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _billingCycle == 'annual'
                                      ? 'Annual billing active — you save $currency 500/yr on Standard Ministry and $currency 1,300/yr on Multi-Branch Network.'
                                      : 'Switch to Annual billing to save $currency 500/yr on Standard Ministry (2 months free).',
                                  style: const TextStyle(
                                    color: Color(0xFFD1FAE5),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: DesignTokens.space12),
                        for (final plan in _kChurchPlanOptions) ...[
                          Builder(
                            builder: (context) {
                              final selected = _selectedPlanCode == plan.code;
                              final activeMinor = _billingCycle == 'annual'
                                  ? plan.annualMinorGhs
                                  : plan.monthlyMinorGhs;
                              final isFree = activeMinor <= 0;
                              final monthlyEquivalent = isFree
                                  ? 0
                                  : (_billingCycle == 'annual'
                                        ? (plan.annualMinorGhs / 12).round()
                                        : plan.monthlyMinorGhs);
                              final priceText = isFree
                                  ? '$currency 0'
                                  : '$currency ${(activeMinor / 100).toStringAsFixed(0)}';
                              final periodText = isFree
                                  ? 'Free'
                                  : (_billingCycle == 'annual' ? '/yr' : '/mo');
                              final cardHighlight = selected || plan.isPopular;

                              return InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () => setState(
                                  () => _selectedPlanCode = plan.code,
                                ),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: EdgeInsets.all(
                                    plan.isPopular ? 18 : 15,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: selected
                                        ? const LinearGradient(
                                            colors: [
                                              Color(0x4010B981),
                                              Color(0x1F0F766E),
                                            ],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                          )
                                        : plan.isPopular
                                        ? const LinearGradient(
                                            colors: [
                                              Color(0x2410B981),
                                              Color(0x14FFFFFF),
                                            ],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                          )
                                        : null,
                                    color: cardHighlight
                                        ? null
                                        : const Color(0x1AFFFFFF),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: selected
                                          ? const Color(0xFF10B981)
                                          : plan.isPopular
                                          ? const Color(0x9910B981)
                                          : Colors.white24,
                                      width: selected
                                          ? 2.2
                                          : (plan.isPopular ? 1.6 : 1),
                                    ),
                                  ),
                                  child: AnimatedSize(
                                    duration: const Duration(milliseconds: 200),
                                    curve: Curves.easeOutCubic,
                                    alignment: Alignment.topCenter,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Icon(
                                              selected
                                                  ? LucideIcons.circleCheckBig
                                                  : LucideIcons.circle,
                                              size: 18,
                                              color: selected
                                                  ? const Color(0xFF10B981)
                                                  : Colors.white54,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Flexible(
                                                        child: Text(
                                                          plan.title,
                                                          style:
                                                              const TextStyle(
                                                                color: Colors
                                                                    .white,
                                                                fontSize: 16,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                              ),
                                                        ),
                                                      ),
                                                      if (plan.isPopular) ...[
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        Container(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 8,
                                                                vertical: 2,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color: const Color(
                                                              0xFF10B981,
                                                            ),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  999,
                                                                ),
                                                          ),
                                                          child: const Text(
                                                            'POPULAR',
                                                            style: TextStyle(
                                                              color: Color(
                                                                0xFF042F2E,
                                                              ),
                                                              fontSize: 9.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w900,
                                                              letterSpacing:
                                                                  0.5,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    plan.subtitle,
                                                    style: const TextStyle(
                                                      color: Colors.white70,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.baseline,
                                              textBaseline:
                                                  TextBaseline.alphabetic,
                                              children: [
                                                Text(
                                                  priceText,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 22,
                                                    fontWeight: FontWeight.w900,
                                                    letterSpacing: -0.5,
                                                    fontFeatures: [
                                                      FontFeature.tabularFigures(),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 3),
                                                Text(
                                                  periodText,
                                                  style: const TextStyle(
                                                    color: Colors.white70,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(width: 6),
                                            Icon(
                                              selected
                                                  ? LucideIcons.chevronUp
                                                  : LucideIcons.chevronDown,
                                              size: 16,
                                              color: Colors.white70,
                                            ),
                                          ],
                                        ),
                                        if (selected) ...[
                                          if (!isFree &&
                                              _billingCycle == 'annual') ...[
                                            const SizedBox(height: 8),
                                            Text(
                                              '$currency ${(monthlyEquivalent / 100).toStringAsFixed(0)}/mo · Save $currency ${(plan.annualSavingsMinor / 100).toStringAsFixed(0)}/yr',
                                              style: const TextStyle(
                                                color: Color(0xFF6EE7B7),
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 10),
                                          const Divider(
                                            color: Colors.white12,
                                            height: 1,
                                          ),
                                          const SizedBox(height: 10),
                                          for (final feat in plan.keyFeatures)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 5,
                                              ),
                                              child: Row(
                                                children: [
                                                  const Icon(
                                                    LucideIcons.check,
                                                    size: 14,
                                                    color: Color(0xFF6EE7B7),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Text(
                                                      feat,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 12.5,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                        ],

                        if (_dueAmountMinor > 0) ...[
                          const SizedBox(height: DesignTokens.space12),
                          const Card(
                            color: Color(0x22000000),
                            child: Padding(
                              padding: EdgeInsets.all(12),
                              child: Text(
                                'Payment is processed on Paystack. You will be redirected to their secure checkout; this app never asks for or stores card or Mobile Money credentials.',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],

                      if (_error != null) ...[
                        const SizedBox(height: DesignTokens.space12),
                        TypedErrorBanner(
                          error: _error!,
                          darkSurface: true,
                          onRetry: _currentStage == 2 ? _submit : _nextStage,
                        ),
                      ],
                      const SizedBox(height: DesignTokens.space20),
                      Row(
                        children: [
                          if (_currentStage >
                              (session.isAuthenticated ? 1 : 0)) ...[
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _busy ? null : _prevStage,
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.white.withValues(
                                    alpha: 0.14,
                                  ),
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white54),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                ),
                                child: const Text('Back'),
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                          Expanded(
                            flex: 2,
                            child: _currentStage < 2
                                ? ElevatedButton(
                                    onPressed: _busy ? null : _nextStage,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF10B981),
                                      foregroundColor: const Color(0xFF042F2E),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                    ),
                                    child: const Text(
                                      'Next',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  )
                                : ElevatedButton(
                                    onPressed: _busy ? null : _submit,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF10B981),
                                      foregroundColor: const Color(0xFF042F2E),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                    ),
                                    child: _busy
                                        ? const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              SizedBox(
                                                width: 16,
                                                height: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                              ),
                                              SizedBox(width: 10),
                                              Flexible(
                                                child: Text(
                                                  'Activating your church...',
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          )
                                        : Text(
                                            _primaryCtaLabel(),
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                  ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A03: Accept Invitation
class AcceptInviteScreen extends ConsumerStatefulWidget {
  final String? initialToken;

  const AcceptInviteScreen({super.key, this.initialToken});

  @override
  ConsumerState<AcceptInviteScreen> createState() => _AcceptInviteScreenState();
}

class _AcceptInviteScreenState extends ConsumerState<AcceptInviteScreen> {
  final _tokenCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _passFocus = FocusNode();

  Timer? _previewDebounce;
  Map<String, dynamic>? _preview;
  bool _previewLoading = false;
  String? _previewError;
  bool _existingAccountMode = false;
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    final session = ref.read(authSessionProvider);
    final existingName = session.displayName?.trim() ?? '';
    if (existingName.isNotEmpty) {
      _nameCtrl.text = existingName;
    }
    final initial = widget.initialToken?.trim() ?? '';
    if (initial.isNotEmpty) {
      _tokenCtrl.text = initial.toUpperCase();
      Future.microtask(_lookupInvitePreview);
    }
  }

  @override
  void dispose() {
    _previewDebounce?.cancel();
    _passFocus.dispose();
    _tokenCtrl.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  bool _computeSignedIn(AuthSessionState session) {
    return session.isAuthenticated &&
        (session.neonAuthToken?.isNotEmpty ?? false);
  }

  void _onTokenChanged(String value) {
    _previewDebounce?.cancel();
    final clean = value.trim().toUpperCase();
    setState(() {
      _error = null;
      _previewError = null;
      if (_preview != null &&
          (_preview!['inviteToken']?.toString().toUpperCase() ?? '') != clean) {
        _preview = null;
      }
    });
    if (clean.startsWith('INV-') && clean.length >= 8) {
      _previewDebounce = Timer(
        const Duration(milliseconds: 450),
        _lookupInvitePreview,
      );
    }
  }

  Future<void> _lookupInvitePreview() async {
    final cleanToken = _tokenCtrl.text.trim().toUpperCase();
    if (cleanToken.isEmpty) {
      setState(() {
        _preview = null;
        _previewError = 'Please enter your invitation token first.';
      });
      return;
    }
    setState(() {
      _previewLoading = true;
      _previewError = null;
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .getJson('/invitations/preview', query: {'token': cleanToken});
      if (!mounted || _tokenCtrl.text.trim().toUpperCase() != cleanToken)
        return;
      final invitedEmail = res['email']?.toString().trim() ?? '';
      setState(() {
        _preview = res;
        _previewError = null;
        if (invitedEmail.isNotEmpty) {
          _emailCtrl.text = invitedEmail;
        }
        _existingAccountMode = res['accountExists'] == true;
      });
    } on ApiException catch (e) {
      if (!mounted || _tokenCtrl.text.trim().toUpperCase() != cleanToken)
        return;
      setState(() {
        _preview = null;
        _previewError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _preview = null;
        _previewError = 'Could not verify token right now. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _previewLoading = false);
    }
  }

  Future<void> _accept() async {
    final cleanToken = _tokenCtrl.text.trim().toUpperCase();
    if (cleanToken.isEmpty) {
      setState(() => _error = 'Please enter your invitation token.');
      return;
    }

    final isSignedIn = _computeSignedIn(ref.read(authSessionProvider));
    final cleanName = _nameCtrl.text.trim();
    final cleanEmail = _emailCtrl.text.trim().toLowerCase();
    final password = _passwordCtrl.text;

    if (!isSignedIn) {
      if (!_existingAccountMode && cleanName.isEmpty) {
        setState(() => _error = 'Please enter your full display name.');
        return;
      }
      if (cleanEmail.isEmpty ||
          !cleanEmail.contains('@') ||
          !cleanEmail.contains('.')) {
        setState(() => _error = 'Please enter a valid email address.');
        return;
      }
      if (password.isEmpty) {
        setState(() => _error = 'Please enter a password.');
        return;
      }
      if (!_existingAccountMode && password.length < 8) {
        setState(() => _error = 'Password must be at least 8 characters long.');
        return;
      }
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .postJson(
            '/invitations/accept',
            body: {
              'inviteToken': cleanToken,
              if (cleanName.isNotEmpty) 'displayName': cleanName,
              if (!isSignedIn) ...{
                'email': cleanEmail,
                'password': password,
                'mode': _existingAccountMode ? 'signin' : 'auto',
              },
            },
          );

      final tenantId = res['tenantId']?.toString();
      final branchId = res['branchId']?.toString();
      final token = res['token']?.toString() ?? '';
      final userMap = res['user'] as Map<String, dynamic>?;

      if (token.isNotEmpty && userMap != null) {
        await ref
            .read(authSessionProvider.notifier)
            .applyNeonSessionAndRefresh(
              uid: userMap['uid']?.toString() ?? '',
              email: userMap['email']?.toString() ?? cleanEmail,
              displayName:
                  userMap['displayName']?.toString() ??
                  (cleanName.isNotEmpty ? cleanName : cleanEmail),
              token: token,
              preferredTenantId: tenantId,
              preferredBranchId: branchId,
            );
      } else {
        await ref
            .read(authSessionProvider.notifier)
            .refreshSession(
              preferredTenantId: tenantId,
              preferredBranchId: branchId,
            );
      }
      if (!mounted) return;
      context.go('/today');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is ApiException && e.code == 'ACCOUNT_EXISTS') {
          _existingAccountMode = true;
        }
        _error = e;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _buildPreviewBanner() {
    final churchName =
        _preview!['churchName']?.toString() ?? 'Church Workspace';
    final branchName = _preview!['branchName']?.toString();
    final roleLabel = _preview!['roleLabel']?.toString() ?? 'Leader';
    final invitedEmail = _preview!['email']?.toString() ?? '';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0x3310B981),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x9934D399)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.badgeCheck,
                size: 17,
                color: Color(0xFF6EE7B7),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  branchName != null && branchName.isNotEmpty
                      ? '$churchName · $branchName'
                      : churchName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0x40FFFFFF),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  roleLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
          if (invitedEmail.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Invited: $invitedEmail',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authSessionProvider);
    final isSignedIn = _computeSignedIn(session);
    final reduced = MotionTokens.isReducedMotion(
      context,
      appPref: ref.watch(appPreferencesProvider).reduceMotion,
    );

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Accept Invitation',
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: GlassmorphismBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(DesignTokens.space16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: GlassmorphismCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Join Your Church Team',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Enter the invitation token from your pastor to join your church workspace.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        key: const Key('accept-invite-token-field'),
                        controller: _tokenCtrl,
                        textCapitalization: TextCapitalization.characters,
                        style: const TextStyle(color: Colors.white),
                        onChanged: _onTokenChanged,
                        decoration:
                            glassInputDecoration(
                              label: 'Invitation Token *',
                              prefixIcon: LucideIcons.ticket,
                            ).copyWith(
                              suffixIcon: _previewLoading
                                  ? const Padding(
                                      padding: EdgeInsets.all(12),
                                      child: SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      ),
                                    )
                                  : TextButton(
                                      key: const Key(
                                        'accept-invite-verify-btn',
                                      ),
                                      onPressed: _lookupInvitePreview,
                                      child: const Text(
                                        'Verify',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                            ),
                      ),
                      if (_preview != null) ...[
                        const SizedBox(height: DesignTokens.space12),
                        _buildPreviewBanner(),
                      ],
                      if (_previewError != null) ...[
                        const SizedBox(height: DesignTokens.space8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x4D78350F),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0x99FBBF24)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.triangleAlert,
                                size: 15,
                                color: Color(0xFFFDE68A),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _previewError!,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: DesignTokens.space12),
                      if (isSignedIn) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x28FFFFFF),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.userCheck,
                                size: 15,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Signed in as ${session.email ?? session.displayName ?? "Account"}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: DesignTokens.space12),
                        TextField(
                          key: const Key('accept-invite-name-field'),
                          controller: _nameCtrl,
                          style: const TextStyle(color: Colors.white),
                          onChanged: (_) => setState(() => _error = null),
                          decoration: glassInputDecoration(
                            label: 'Display Name',
                            prefixIcon: LucideIcons.user,
                          ),
                        ),
                      ] else ...[
                        TextField(
                          key: const Key('accept-invite-name-field'),
                          controller: _nameCtrl,
                          textInputAction: TextInputAction.next,
                          style: const TextStyle(color: Colors.white),
                          onChanged: (_) => setState(() => _error = null),
                          decoration: glassInputDecoration(
                            label: _existingAccountMode
                                ? 'Display Name (optional)'
                                : 'Display Name *',
                            prefixIcon: LucideIcons.user,
                          ),
                        ),
                        const SizedBox(height: DesignTokens.space12),
                        TextField(
                          key: const Key('accept-invite-email-field'),
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          style: const TextStyle(color: Colors.white),
                          onChanged: (_) => setState(() => _error = null),
                          decoration: glassInputDecoration(
                            label: 'Email Address *',
                            prefixIcon: LucideIcons.mail,
                          ),
                        ),
                        const SizedBox(height: DesignTokens.space12),
                        SecurePasswordField(
                          key: const Key('accept-invite-password-field'),
                          controller: _passwordCtrl,
                          focusNode: _passFocus,
                          label: _existingAccountMode
                              ? 'Your Password *'
                              : 'Create Password (min 8 chars) *',
                          showStrengthAndSuggest: !_existingAccountMode,
                          reducedMotion: reduced,
                          onChanged: (_) => setState(() => _error = null),
                          onSubmitted: _busy ? null : _accept,
                        ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            key: const Key('accept-invite-mode-toggle'),
                            onPressed: _busy
                                ? null
                                : () => setState(() {
                                    _existingAccountMode =
                                        !_existingAccountMode;
                                    _error = null;
                                  }),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                            ),
                            child: Text(
                              _existingAccountMode
                                  ? 'New here? Create a password instead'
                                  : 'Already have an account? Sign in with your password',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.9),
                                fontSize: 12.5,
                                decoration: TextDecoration.underline,
                                decorationColor: Colors.white70,
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: DesignTokens.space12),
                        TypedErrorBanner(
                          error: _error!,
                          darkSurface: true,
                          onRetry: _accept,
                        ),
                      ],
                      const SizedBox(height: DesignTokens.space20),
                      ElevatedButton(
                        key: const Key('accept-invite-submit-btn'),
                        onPressed: _busy ? null : _accept,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF1E3A8A),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: Text(
                          _busy ? 'Joining...' : 'Join Church Workspace',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A04: Multi-Church Workspace Switcher & Role Summary
class WorkspacesScreen extends ConsumerWidget {
  const WorkspacesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    final ctx = session.tenantContext;

    return Scaffold(
      appBar: AppBar(title: const Text('Workspaces & Role Summary')),
      body: ListView(
        padding: const EdgeInsets.all(DesignTokens.space16),
        children: [
          if (ctx != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(DesignTokens.space16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Active Workspace: ${ctx.name}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Role: ${ctx.primaryRole} · Currency: ${ctx.defaultCurrency} · TZ: ${ctx.defaultTimezone}',
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: DesignTokens.space12),
          ...session.workspaces.map(
            (w) => Padding(
              padding: const EdgeInsets.only(bottom: DesignTokens.space8),
              child: Card(
                child: ListTile(
                  leading: Icon(
                    w.tenantId == session.activeTenantId
                        ? LucideIcons.checkCircle
                        : LucideIcons.building2,
                    color: DesignTokens.primary,
                  ),
                  title: Text(
                    w.tenantName,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text('Roles: ${w.roles.join(', ')}'),
                  trailing: const Icon(LucideIcons.chevronRight),
                  onTap: () async {
                    await ref
                        .read(authSessionProvider.notifier)
                        .selectWorkspace(w.tenantId);
                    if (context.mounted) context.go('/today');
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: DesignTokens.space16),
          OutlinedButton(
            onPressed: () => context.push('/setup'),
            child: const Text('Create Another Church Workspace'),
          ),
          const SizedBox(height: DesignTokens.space8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: DesignTokens.danger,
            ),
            onPressed: () async {
              await ref.read(authSessionProvider.notifier).signOut();
              if (context.mounted) context.go('/');
            },
            child: const Text('Sign Out & Clear Workspace Cache'),
          ),
        ],
      ),
    );
  }
}
