import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/auth_header.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _email = TextEditingController();
  bool _sent = false;
  bool _busy = false;

  Future<void> _send() async {
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim())) return toast(context, t('Enter a valid email'), error: true);
    setState(() => _busy = true);
    try {
      await Repo.resetPassword(_email.text);
      setState(() => _sent = true);
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          AuthHeader(showBack: true, title: t('Reset your password'),
              subtitle: _sent ? t('Check your inbox – we sent you a link to choose a new password.') : t('Enter the email you registered with and we will send you a reset link.')),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!_sent) ...[
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
            textDirection: TextDirection.ltr,
                  decoration: InputDecoration(labelText: t('Email'), prefixIcon: const Icon(Icons.mail_outline)),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(onPressed: _busy ? null : _send, icon: const Icon(Icons.send_outlined), label: Text(t('Send reset link'))),
              ] else ...[
                Icon(Icons.mark_email_read_outlined, size: 64, color: W2W.primary),
                const SizedBox(height: 16),
                FilledButton(onPressed: () => Navigator.pop(context), child: Text(t('Back to login'))),
              ],
            ]),
          ),
        ],
      ),
    );
  }
}
