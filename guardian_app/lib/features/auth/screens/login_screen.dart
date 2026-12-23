import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:guardian_app/l10n/app_localizations.dart';
import '../../../core/utils/launch_url.dart';
import '../../../core/widgets/web_install_hint.dart';
import '../providers/auth_provider.dart';
import '../../../core/theme/app_theme.dart';

enum _Mode { main, otpPending }

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  _Mode _mode = _Mode.main;
  bool _loading = false;
  String _sentEmail = '';
  String _pendingUserId = '';

  final _emailController = TextEditingController();
  final _otpController = TextEditingController();

  static final _emailRegex = RegExp(r'^[\w.+\-]+@[\w\-]+\.[\w.\-]+$');

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp({String? overrideEmail}) async {
    final email = overrideEmail ?? _emailController.text.trim();
    if (!_emailRegex.hasMatch(email)) {
      _showError(AppLocalizations.of(context).invalidEmailAddress);
      return;
    }
    setState(() => _loading = true);
    try {
      final userId = await ref.read(authServiceProvider).sendEmailOtp(email);
      if (mounted) {
        setState(() {
          _sentEmail = email;
          _pendingUserId = userId;
          _otpController.clear();
          _mode = _Mode.otpPending;
        });
      }
    } catch (e) {
      if (mounted) _showError(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirmOtp() async {
    final code = _otpController.text.trim();
    if (code.length != 6) {
      _showError(AppLocalizations.of(context).invalidCode);
      return;
    }
    setState(() => _loading = true);
    try {
      await ref
          .read(authStateProvider.notifier)
          .confirmMagicLink(_pendingUserId, code);
    } catch (e) {
      if (mounted) _showError(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // iPhone/iPad-Browser: Hinweis „Zum Home-Bildschirm“.
                const WebInstallHint(),
                Icon(Icons.chat_bubble_outline, size: 80, color: context.colors.primary),
                const SizedBox(height: 24),
                Text(l.appTitle,
                    style: const TextStyle(
                        fontSize: 32, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(l.appSubtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.colors.onSurfaceVariant)),
                const SizedBox(height: 48),
                if (_loading)
                  const CircularProgressIndicator()
                else
                  _buildBody(l),
                // Öffentliche Website: Kurzanleitungen für Eltern und
                // Datenschutzerklärung vor dem Login erreichbar (Letztere
                // steht in der App unter Einstellungen).
                if (kIsWeb) ...[
                  const SizedBox(height: 32),
                  Text(l.parentGuidesTitle,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => openExternalUrl(parentGuideAndroidUrl),
                        icon: const Icon(Icons.picture_as_pdf_outlined),
                        label: Text(l.parentGuideAndroid),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => openExternalUrl(parentGuideAppleUrl),
                        icon: const Icon(Icons.picture_as_pdf_outlined),
                        label: Text(l.parentGuideApple),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () => openExternalUrl(privacyPolicyUrl),
                    child: Text(l.privacyPolicy),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(AppLocalizations l) => switch (_mode) {
        _Mode.main => _buildMain(l),
        _Mode.otpPending => _buildOtpPending(l),
      };

  Widget _buildMain(AppLocalizations l) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _sendOtp(),
          decoration: InputDecoration(
            labelText: l.emailAddress,
            hintText: l.emailHint,
            prefixIcon: const Icon(Icons.email_outlined),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l.emailLinkHint,
          style: TextStyle(color: context.colors.onSurfaceVariant, fontSize: 12),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _sendOtp,
          child: Text(l.sendSignInLink),
        ),
      ],
    );
  }

  Widget _buildOtpPending(AppLocalizations l) {
    return Column(
      children: [
        Icon(Icons.mark_email_read_outlined, size: 64, color: context.appColors.success),
        const SizedBox(height: 16),
        Text(l.linkSent,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Text(
          l.linkSentDescription(_sentEmail),
          textAlign: TextAlign.center,
          style: TextStyle(color: context.colors.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _otpController,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(fontSize: 28, letterSpacing: 8),
          onSubmitted: (_) => _confirmOtp(),
          decoration: InputDecoration(
            hintText: '------',
            hintStyle: TextStyle(
                color: Theme.of(context).colorScheme.outlineVariant,
                letterSpacing: 8,
                fontSize: 28),
            counterText: '',
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _confirmOtp,
            child: Text(l.verifyCode),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => _sendOtp(overrideEmail: _sentEmail),
          child: Text(l.resend),
        ),
        TextButton(
          onPressed: () => setState(() {
            _mode = _Mode.main;
            _sentEmail = '';
            _pendingUserId = '';
          }),
          child: Text(l.useOtherEmail),
        ),
      ],
    );
  }
}
