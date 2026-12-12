import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../home/home_extra_sections.dart';
import '../../core/api/dio_client.dart';
import '../../core/security/protected_screen.dart';
import '../auth/auth_provider.dart';

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _oldController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    void refresh() => setState(() {});
    _oldController.addListener(refresh);
    _newController.addListener(refresh);
    _confirmController.addListener(refresh);
  }

  @override
  void dispose() {
    _oldController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  bool get _canSave =>
      _oldController.text.isNotEmpty &&
      _newController.text.length >= 8 &&
      _confirmController.text.isNotEmpty &&
      !_busy;

  Future<void> _submit() async {
    if (!_canSave) return;
    final auth = ref.read(authProvider.notifier);
    setState(() => _busy = true);
    try {
      final dio = ref.read(dioProvider);
      await dio.post(
        '/auth/reset-password/',
        data: {
          'old_password': _oldController.text,
          'new_password': _newController.text,
          'confirm_password': _confirmController.text,
        },
      );
      if (mounted) {
        _oldController.clear();
        _newController.clear();
        _confirmController.clear();
      }
      await auth.signOutLocal();
    } on DioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(messageFromDio(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ProtectedScreen(
      blockWhenCompromised: true,
      child: Scaffold(
        backgroundColor: homeCanvas,
        appBar: AppBar(
          backgroundColor: homeCanvas,
          elevation: 0,
          leading: IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          ),
          title: const Text(
            'Change Password',
            style: TextStyle(color: homePrimary, fontWeight: FontWeight.w800),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          children: [
            const Text(
              'Create a new password',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 22,
                color: homeBlack,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Enter your current password and choose a new one.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: homeGrey,
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 28),
            _PasswordField(
              label: 'Current Password',
              controller: _oldController,
              obscure: _obscureOld,
              onToggle: () => setState(() => _obscureOld = !_obscureOld),
            ),
            const SizedBox(height: 14),
            _PasswordField(
              label: 'New Password',
              controller: _newController,
              obscure: _obscureNew,
              onToggle: () => setState(() => _obscureNew = !_obscureNew),
              helper: 'At least 8 characters',
            ),
            const SizedBox(height: 14),
            _PasswordField(
              label: 'Confirm Password',
              controller: _confirmController,
              obscure: _obscureConfirm,
              onToggle: () =>
                  setState(() => _obscureConfirm = !_obscureConfirm),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _canSave ? _submit : null,
                style: FilledButton.styleFrom(
                  backgroundColor: homePrimary,
                  disabledBackgroundColor: homePrimary.withValues(alpha: 0.35),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Save',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PasswordField extends StatelessWidget {
  const _PasswordField({
    required this.label,
    required this.controller,
    required this.obscure,
    required this.onToggle,
    this.helper,
  });

  final String label;
  final TextEditingController controller;
  final bool obscure;
  final VoidCallback onToggle;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: homeBlack,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          obscureText: obscure,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: TextInputType.visiblePassword,
          spellCheckConfiguration: SpellCheckConfiguration.disabled(),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            helperText: helper,
            suffixIcon: IconButton(
              onPressed: onToggle,
              icon: Icon(
                obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: homeGrey,
              ),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
          ),
        ),
      ],
    );
  }
}
