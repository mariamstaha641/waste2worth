import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../widgets/common.dart';
import '../../widgets/auth_header.dart';

/// Opened from the "reset password" email: the user is signed in by the link and chooses a new password.
class SetNewPasswordScreen extends StatefulWidget {
  const SetNewPasswordScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<SetNewPasswordScreen> createState() => _SetNewPasswordScreenState();
}

class _SetNewPasswordScreenState extends State<SetNewPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _p1 = TextEditingController();
  final _p2 = TextEditingController();
  bool _hide = true;
  bool _busy = false;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await Repo.setNewPassword(_p1.text);
      if (!mounted) return;
      toast(context, t('Password changed. You are signed in.'));
      widget.onDone();
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true, onRetry: _save);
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
          AuthHeader(title: t('Choose a new password'), subtitle: tf('For {email}', {'email': db.auth.currentUser?.email ?? ''})),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _form,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextFormField(
                  controller: _p1,
                  obscureText: _hide,
                  textDirection: TextDirection.ltr,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: t('New password'),
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: _hide ? t('Show password') : t('Hide password'),
                      icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                  ),
                  validator: (v) => (v == null || v.length < 8) ? t('At least 8 characters') : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _p2,
                  obscureText: _hide,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(labelText: t('Confirm password'), prefixIcon: const Icon(Icons.lock_reset)),
                  validator: (v) => v != _p1.text ? t('The passwords do not match') : null,
                  onFieldSubmitted: (_) => _save(),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(onPressed: _busy ? null : _save, icon: const Icon(Icons.check), label: Text(t('Save new password'))),
                const SizedBox(height: 8),
                TextButton(onPressed: Repo.signOut, child: Text(t('Cancel'))),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
