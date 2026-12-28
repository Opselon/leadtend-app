import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/features/auth/domain/usecases/auth_usecases.dart';
import 'package:material_ui/material_ui.dart';

/// Centered auth form shell: brand, title, subtitle, fields. Adaptive —
/// a card on wide screens, plain column on phones; scrolls for small
/// heights and large text scaling instead of overflowing.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.appBarTitle,
  });
  final String title;
  final String subtitle;
  final List<Widget> children;

  /// When set, shows an AppBar with this title (back navigation).
  final String? appBarTitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final form = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FadeSlideIn(
          child: Center(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    theme.colorScheme.primary.withValues(alpha: 0.20),
                    theme.colorScheme.primary.withValues(alpha: 0.05),
                  ],
                ),
                borderRadius: BorderRadius.circular(LtRadius.lg),
                border: Border.all(
                  color: theme.colorScheme.primary.withValues(alpha: 0.30),
                ),
              ),
              child: const LtLogo(height: 46, showWordmark: false),
            ),
          ),
        ),
        const SizedBox(height: 22),
        FadeSlideIn(
          index: 1,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium,
          ),
        ),
        const SizedBox(height: 8),
        FadeSlideIn(
          index: 2,
          child: Text(
            subtitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 26),
        ...children,
      ],
    );
    return Scaffold(
      appBar: appBarTitle == null ? null : AppBar(title: Text(appBarTitle!)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 760;
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: wide
                      ? PremiumCard(
                          hero: true,
                          padding: const EdgeInsets.all(32),
                          child: form,
                        )
                      : form,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Password field with visibility toggle and optional strength meter.
/// Validation timing is owned by the enclosing Form.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    this.validator,
    this.autofillHint = AutofillHints.password,
    this.textInputAction = TextInputAction.done,
    this.onFieldSubmitted,
    this.showStrength = false,
    this.helperText,
    this.fieldKey,
  });
  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final String autofillHint;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final bool showStrength;
  final String? helperText;

  /// Key applied to the inner text field (tests, focus targeting).
  final Key? fieldKey;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (widget.showStrength && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.controller.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          key: widget.fieldKey,
          controller: widget.controller,
          obscureText: _obscure,
          keyboardType: TextInputType.visiblePassword,
          autofillHints: [widget.autofillHint],
          textInputAction: widget.textInputAction,
          onFieldSubmitted: widget.onFieldSubmitted,
          decoration: InputDecoration(
            labelText: widget.label,
            helperText: widget.helperText,
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              tooltip: _obscure ? 'Show password' : 'Hide password',
              onPressed: () => setState(() => _obscure = !_obscure),
              icon: Icon(
                _obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
          validator: widget.validator,
        ),
        if (widget.showStrength) ...[
          const SizedBox(height: 10),
          PasswordStrengthMeter(
            score: PasswordStrength.score(value),
            label: PasswordStrength.label(value),
          ),
        ],
      ],
    );
  }
}

/// Submit button with inline progress; disabled while busy so a double
/// tap can never double-submit.
class AuthSubmitButton extends StatelessWidget {
  const AuthSubmitButton({
    super.key,
    required this.label,
    required this.busy,
    required this.onPressed,
  });
  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: busy ? '$label, working' : label,
      child: FilledButton.icon(
        onPressed: busy ? null : onPressed,
        iconAlignment: IconAlignment.end,
        icon: busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.arrow_forward, size: 19),
        label: Text(label),
      ),
    );
  }
}

/// "or" divider between password sign-in and other options.
class OrDivider extends StatelessWidget {
  const OrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            'or',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

/// Granular legal/marketing consent checkbox. Mandatory documents link
/// to the verbatim published text; nothing is pre-checked.
class ConsentTile extends StatelessWidget {
  const ConsentTile({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.legalKey,
  });
  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;
  final String? legalKey;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      value: value,
      onChanged: (v) => onChanged(v ?? false),
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(label),
      secondary: legalKey == null
          ? null
          : IconButton(
              tooltip: 'Read document',
              icon: const Icon(Icons.open_in_new, size: 18),
              onPressed: () => context.push('/legal/$legalKey'),
            ),
    );
  }
}
