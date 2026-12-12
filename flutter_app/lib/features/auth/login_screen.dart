import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/api/dio_client.dart';
import '../../core/branding.dart';
import '../../core/security/protected_screen.dart';
import '../../core/config.dart';
import '../../core/server_url_provider.dart';
import '../../core/theme.dart';
import '../home/home_typography.dart';
import 'auth_provider.dart';
import 'forgot_password_screen.dart';
import 'login_ui.dart';
import 'server_url_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _submitting = false;

  late final AnimationController _enter;
  late final Animation<double> _brandFade;
  late final Animation<Offset> _brandSlide;
  late final Animation<double> _cardFade;
  late final Animation<Offset> _cardSlide;

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    );
    _brandFade = CurvedAnimation(
      parent: _enter,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
    );
    _brandSlide = Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _enter,
            curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
          ),
        );
    _cardFade = CurvedAnimation(
      parent: _enter,
      curve: const Interval(0.22, 1.0, curve: Curves.easeOutCubic),
    );
    _cardSlide = Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _enter,
            curve: const Interval(0.22, 1.0, curve: Curves.easeOutCubic),
          ),
        );
    _enter.forward();
  }

  @override
  void dispose() {
    _enter.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    final ok = await ref
        .read(authProvider.notifier)
        .login(
          _username.text.trim(),
          _password.text,
          onAttemptFinished: () {
            if (mounted) _password.clear();
          },
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) return;
  }

  void _openServerUrl() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ServerUrlScreen(editing: true),
      ),
    );
  }

  void _openForgotPassword() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ForgotPasswordScreen(initialIdentifier: _username.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final error = ref.watch(authProvider).error;
    final serverHost = ServerUrl.display(
      ref.watch(serverUrlProvider).apiBaseUrl,
    );
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return ProtectedScreen(
      blockWhenCompromised: true,
      child: Theme(
        data: HomeType.of(context),
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.dark.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: LoginUi.washBottom,
            systemNavigationBarIconBrightness: Brightness.dark,
          ),
          child: Scaffold(
            backgroundColor: LoginUi.canvas,
            body: DecoratedBox(
              decoration: const BoxDecoration(gradient: LoginUi.wash),
              child: SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(24, 8, 24, 28 + bottomInset),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight - 8,
                        ),
                        child: Column(
                          children: [
                            const SizedBox(height: 28),
                            FadeTransition(
                              opacity: _brandFade,
                              child: SlideTransition(
                                position: _brandSlide,
                                child: const _BrandBlock(),
                              ),
                            ),
                            if (serverHost.isNotEmpty) ...[
                              const SizedBox(height: 20),
                              FadeTransition(
                                opacity: _brandFade,
                                child: _ServerPill(
                                  host: serverHost,
                                  onTap: _openServerUrl,
                                ),
                              ),
                            ],
                            const SizedBox(height: 28),
                            FadeTransition(
                              opacity: _cardFade,
                              child: SlideTransition(
                                position: _cardSlide,
                                child: _LoginCard(
                                  formKey: _formKey,
                                  username: _username,
                                  password: _password,
                                  obscure: _obscure,
                                  submitting: _submitting,
                                  error: error,
                                  onToggleObscure: () =>
                                      setState(() => _obscure = !_obscure),
                                  onSubmit: _submit,
                                  onForgotPassword: _openForgotPassword,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandBlock extends StatelessWidget {
  const _BrandBlock();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const _BrandMark(),
        const SizedBox(height: 28),
        Text(
          'Sign in to ClockMe',
          textAlign: TextAlign.center,
          style: HomeType.headline(
            fontSize: 26,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.45,
            height: 1.15,
            color: LoginUi.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Check in. Check out. Stay on time.',
          textAlign: TextAlign.center,
          style: HomeType.body(
            fontSize: 13,
            height: 1.45,
            color: LoginUi.onVariant,
          ),
        ),
      ],
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.navBlue.withValues(alpha: 0.14),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.8),
            blurRadius: 0,
            spreadRadius: 1,
          ),
        ],
      ),
      child: const ClockMeLogo(size: 92, elevated: false),
    );
  }
}

class _ServerPill extends StatelessWidget {
  const _ServerPill({required this.host, required this.onTap});

  final String host;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.78),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: LoginUi.live,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Text(
                  host.replaceFirst(RegExp(r'^https?://'), ''),
                  overflow: TextOverflow.ellipsis,
                  style: HomeType.body(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: LoginUi.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const HugeIcon(
                icon: HugeIcons.strokeRoundedArrowReloadHorizontal,
                size: 15,
                color: LoginUi.onVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoginCard extends StatelessWidget {
  const _LoginCard({
    required this.formKey,
    required this.username,
    required this.password,
    required this.obscure,
    required this.submitting,
    required this.error,
    required this.onToggleObscure,
    required this.onSubmit,
    required this.onForgotPassword,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController username;
  final TextEditingController password;
  final bool obscure;
  final bool submitting;
  final String? error;
  final VoidCallback onToggleObscure;
  final VoidCallback onSubmit;
  final VoidCallback onForgotPassword;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: LoginUi.card,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF24334A).withValues(alpha: 0.06),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: AppColors.navBlue.withValues(alpha: 0.05),
            blurRadius: 40,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
        child: AutofillGroup(
          child: Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const LoginFieldLabel('Username'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: username,
                  enabled: !submitting,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.username],
                  textCapitalization: TextCapitalization.none,
                  autocorrect: false,
                  style: HomeType.body(fontSize: 14, color: LoginUi.onSurface),
                  decoration: loginFieldDecoration(
                    hint: 'your.username',
                    prefix: HugeIcons.strokeRoundedUser,
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 14),
                const LoginFieldLabel('Password'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: password,
                  enabled: !submitting,
                  obscureText: obscure,
                  autocorrect: false,
                  enableSuggestions: false,
                  keyboardType: TextInputType.visiblePassword,
                  spellCheckConfiguration: SpellCheckConfiguration.disabled(),
                  autofillHints: const [AutofillHints.password],
                  onFieldSubmitted: (_) => onSubmit(),
                  style: HomeType.body(
                    fontSize: 14,
                    color: LoginUi.onSurface,
                    letterSpacing: obscure ? 1.4 : 0,
                  ),
                  decoration: loginFieldDecoration(
                    hint: 'Enter your password',
                    prefix: HugeIcons.strokeRoundedSquareLockPassword,
                    suffix: IconButton(
                      onPressed: onToggleObscure,
                      tooltip: obscure ? 'Show password' : 'Hide password',
                      icon: HugeIcon(
                        icon: obscure
                            ? HugeIcons.strokeRoundedView
                            : HugeIcons.strokeRoundedViewOff,
                        size: 20,
                        color: LoginUi.outline,
                      ),
                    ),
                  ),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Required' : null,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const Key('forgot-password'),
                    onPressed: submitting ? null : onForgotPassword,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.navBlue,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Forgot password?',
                      style: HomeType.body(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.navBlue,
                      ),
                    ),
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 14),
                  LoginErrorBanner(message: userFacingError(error!)),
                ],
                const SizedBox(height: 16),
                Semantics(
                  button: true,
                  enabled: !submitting,
                  label: submitting ? 'Signing in, please wait' : 'Sign in',
                  child: FilledButton(
                    onPressed: submitting ? null : onSubmit,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.navBlue,
                      disabledBackgroundColor: AppColors.navBlue.withValues(
                        alpha: 0.55,
                      ),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    child: submitting
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Sign In',
                                style: HomeType.body(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const HugeIcon(
                                icon: HugeIcons.strokeRoundedArrowRight01,
                                size: 18,
                                color: Colors.white,
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
