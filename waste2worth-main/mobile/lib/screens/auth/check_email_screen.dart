import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/auth_header.dart';

/// After sign-up (or a login with an unconfirmed email): explains the confirmation email and lets the user resend it.
class CheckEmailScreen extends StatefulWidget {
  const CheckEmailScreen({super.key, required this.email});
  final String email;

  @override
  State<CheckEmailScreen> createState() => _CheckEmailScreenState();
}

class _CheckEmailScreenState extends State<CheckEmailScreen> {
  int _wait = 60;
  Timer? _timer;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _timer?.cancel();
    setState(() => _wait = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _wait <= 1) {
        t.cancel();
        if (mounted) setState(() => _wait = 0);
        return;
      }
      setState(() => _wait--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _resend() async {
    setState(() => _busy = true);
    try {
      await Repo.resendConfirmation(widget.email);
      if (mounted) toast(context, t('Sent again – check your inbox and spam folder.'));
      _start();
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
          AuthHeader(showBack: true, title: t('Confirm your email'), subtitle: t('One last step to activate your account')),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              EmptyHint(
                icon: Icons.mark_email_unread_outlined,
                title: t('Check your inbox'),
                message: tf('We sent a confirmation link to {email}. Open it on this phone or any device – it signs you in.', {'email': widget.email}),
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: W2W.surfaceLow, borderRadius: BorderRadius.circular(12)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final s in [t('Not there? Look in Spam or Promotions.'), t('The link works once and expires after 24 hours.'), t('Charity accounts also need the admin to verify them before receiving food.')])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Icon(Icons.check_circle_outline, size: 18, color: W2W.primary),
                        const SizedBox(width: 8),
                        Expanded(child: Text(s, style: const TextStyle(fontSize: 13))),
                      ]),
                    ),
                ]),
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: _busy || _wait > 0 ? null : _resend,
                icon: const Icon(Icons.refresh),
                label: Text(_wait > 0 ? tf('Send again in {s} s', {'s': _wait}) : t('Send the link again')),
              ),
              const SizedBox(height: 8),
              FilledButton(onPressed: () => Navigator.popUntil(context, (r) => r.isFirst), child: Text(t('Back to login'))),
            ]),
          ),
        ],
      ),
    );
  }
}
