import 'dart:math';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/design_tokens.dart';

/// Generates a cryptographically secure 20-character password using Random.secure().
String generateCryptographicPassword({int length = 20}) {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#\$%^&*-_';
  final rng = Random.secure();
  return List.generate(length, (_) => chars[rng.nextInt(chars.length)]).join();
}

enum PasswordStrengthTier { empty, weak, fair, strong }

PasswordStrengthTier evaluateClientPasswordTier(String value) {
  if (value.isEmpty) return PasswordStrengthTier.empty;
  if (value.length < 8 || value.runes.toSet().length < 4) return PasswordStrengthTier.weak;
  if (value.length >= 20) return PasswordStrengthTier.strong;
  return PasswordStrengthTier.fair;
}

/// Restrained companion badge that turns away when the password field has focus (unrelated to camera access).
class AuthPrivacyCompanion extends StatelessWidget {
  final bool lookingAway;
  final bool reducedMotion;

  const AuthPrivacyCompanion({
    super.key,
    required this.lookingAway,
    this.reducedMotion = false,
  });

  @override
  Widget build(BuildContext context) {
    final duration = reducedMotion ? Duration.zero : const Duration(milliseconds: 180);
    return Semantics(
      label: lookingAway ? 'Privacy shield active' : 'Sign-in companion',
      child: AnimatedContainer(
        duration: duration,
        curve: MotionTokens.enterCurve,
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: lookingAway ? const Color(0x3322C55E) : const Color(0x28FFFFFF),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: lookingAway ? DesignTokens.success.withValues(alpha: 0.65) : Colors.white24,
          ),
        ),
        child: AnimatedSwitcher(
          duration: duration,
          child: Icon(
            lookingAway ? LucideIcons.eyeOff : LucideIcons.shieldCheck,
            key: ValueKey(lookingAway),
            size: 18,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

/// Single real secure password input with consistent character widths, accessible eye toggle,
/// restrained outline strength indicator, and optional cryptographic generator.
class SecurePasswordField extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String label;
  final bool showStrengthAndSuggest;
  final bool reducedMotion;
  final VoidCallback? onSubmitted;
  final ValueChanged<String>? onChanged;

  const SecurePasswordField({
    super.key,
    required this.controller,
    this.focusNode,
    this.label = 'Password',
    this.showStrengthAndSuggest = false,
    this.reducedMotion = false,
    this.onSubmitted,
    this.onChanged,
  });

  @override
  State<SecurePasswordField> createState() => _SecurePasswordFieldState();
}

class _SecurePasswordFieldState extends State<SecurePasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    final tier = evaluateClientPasswordTier(widget.controller.text);
    final outlineColor = !widget.showStrengthAndSuggest || tier == PasswordStrengthTier.empty
        ? const Color(0x55FFFFFF)
        : tier == PasswordStrengthTier.weak
            ? DesignTokens.warning
            : tier == PasswordStrengthTier.fair
                ? DesignTokens.primary
                : DesignTokens.success;

    final strengthText = switch (tier) {
      PasswordStrengthTier.empty => 'Use at least 8 characters; password managers & paste supported',
      PasswordStrengthTier.weak => 'Too short (${widget.controller.text.length}/8 characters minimum)',
      PasswordStrengthTier.fair => 'Fair length (8+ characters)',
      PasswordStrengthTier.strong => 'Strong length (20+ characters)',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: widget.controller,
          focusNode: widget.focusNode,
          obscureText: _obscure,
          maxLength: 128,
          autofillHints: widget.showStrengthAndSuggest
              ? const [AutofillHints.newPassword]
              : const [AutofillHints.password],
          style: const TextStyle(
            color: Colors.white,
            letterSpacing: 0.4,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
          onChanged: (v) {
            setState(() {});
            widget.onChanged?.call(v);
          },
          onSubmitted: (_) => widget.onSubmitted?.call(),
          decoration: InputDecoration(
            labelText: widget.label,
            counterText: '',
            labelStyle: const TextStyle(color: Color(0xE6FFFFFF)),
            prefixIcon: const Icon(LucideIcons.lock, size: 18, color: Color(0xE6FFFFFF)),
            suffixIcon: SizedBox(
              width: 48,
              height: 48,
              child: IconButton(
                tooltip: _obscure ? 'Show password' : 'Hide password',
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: AnimatedSwitcher(
                  duration: widget.reducedMotion ? Duration.zero : MotionTokens.buttonPress,
                  transitionBuilder: (child, anim) => ScaleTransition(
                    scale: Tween<double>(begin: 0.97, end: 1.0).animate(anim),
                    child: FadeTransition(opacity: anim, child: child),
                  ),
                  child: Icon(
                    _obscure ? LucideIcons.eye : LucideIcons.eyeOff,
                    key: ValueKey(_obscure),
                    size: 18,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            filled: true,
            fillColor: const Color(0x28FFFFFF),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: outlineColor, width: 1.2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: outlineColor == const Color(0x55FFFFFF) ? Colors.white : outlineColor, width: 1.8),
            ),
          ),
        ),
        if (widget.showStrengthAndSuggest) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  strengthText,
                  style: TextStyle(
                    fontSize: 12,
                    color: tier == PasswordStrengthTier.weak ? DesignTokens.warning : const Color(0xD9FFFFFF),
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  final generated = generateCryptographicPassword();
                  widget.controller.text = generated;
                  setState(() {});
                  widget.onChanged?.call(generated);
                },
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  minimumSize: const Size(48, 36),
                ),
                icon: const Icon(LucideIcons.wandSparkles, size: 14),
                label: const Text('Suggest password', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
