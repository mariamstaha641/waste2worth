import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/auth_header.dart';
import 'check_email_screen.dart';

/// Step 1: choose account type, Step 2: account details (matches the Stitch "Choose account type" + "Create account" screens)
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  int _step = 0;
  String _role = 'food_provider';
  final _form = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _org = TextEditingController();
  final _password = TextEditingController();
  final _password2 = TextEditingController();
  bool _busy = false;
  bool _hide = true;

  static List<(String, IconData, String, String, List<String>)> get _types => [
    ('food_provider', Icons.storefront, t('Food Provider'), t('Track inventory and surplus, forecast demand and donate before food goes to waste.'),
        [t('Restaurants'), t('Supermarkets'), t('Hotels & Cafes'), t('Homes')]),
    ('charity', Icons.volunteer_activism, t('Charity Organization'), t('Receive ready-to-pickup food donations and support people in need.'),
        [t('Food banks'), t('Shelters'), t('NGOs')]),
    ('driver', Icons.local_shipping, t('Delivery Driver'), t('Pick up surplus food and deliver it safely to charities.'), [t('Volunteers'), t('Couriers')]),
  ];

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final signedIn = await Repo.signUp(
        email: _email.text,
        password: _password.text,
        firstName: _first.text,
        lastName: _last.text,
        role: _role,
        phone: _phone.text,
        orgName: _org.text,
      );
      if (!mounted) return;
      if (signedIn) {
        Navigator.popUntil(context, (r) => r.isFirst);
      } else {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => CheckEmailScreen(email: _email.text.trim())));
      }
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _step = 0);
      },
      child: Scaffold(
        body: Column(children: [
          AuthHeader(
            showBack: true,
            title: _step == 0 ? t('Join Waste2Worth') : t('Create your account'),
            subtitle: _step == 0 ? t('Choose how you want to make an impact') : tf('Signing up as: {role}', {'role': _types.firstWhere((x) => x.$1 == _role).$3}),
            step: Row(children: [
              for (var i = 0; i < 2; i++) ...[
                Expanded(
                  child: Container(height: 5, decoration: BoxDecoration(color: i <= _step ? Colors.white : Colors.white30, borderRadius: BorderRadius.circular(3))),
                ),
                if (i == 0) const SizedBox(width: 6),
              ],
              const SizedBox(width: 10),
              Text(tf('Step {n} of 2', {'n': _step + 1}), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
            ]),
          ),
          Expanded(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: _step == 0 ? _chooseType() : _details()))),
        ]),
      ),
    );
  }

  Widget _chooseType() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        for (final ty in _types) ...[
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _role = ty.$1),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: W2W.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _role == ty.$1 ? W2W.primary : W2W.outline, width: _role == ty.$1 ? 2 : 1),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  CircleAvatar(backgroundColor: W2W.surfaceLow, child: Icon(ty.$2, color: W2W.primary)),
                  const Spacer(),
                  Icon(_role == ty.$1 ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: _role == ty.$1 ? W2W.primary : W2W.outline),
                ]),
                const SizedBox(height: 12),
                Text(ty.$3, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(ty.$4, style: TextStyle(color: W2W.onSurfaceVariant)),
                const SizedBox(height: 10),
                Wrap(spacing: 6, runSpacing: 6, children: [for (final tag in ty.$5) StatusChip(tag)]),
              ]),
            ),
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () => setState(() => _step = 1),
          icon: const Icon(Icons.arrow_forward),
          label: Text(t('Continue')),
        ),
      ],
    );
  }

  Widget _details() {
    final isCharity = _role == 'charity';
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(children: [
            Expanded(child: _field(_first, t('First name'), Icons.person_outline)),
            const SizedBox(width: 12),
            Expanded(child: _field(_last, t('Last name'), null)),
          ]),
          if (isCharity) ...[const SizedBox(height: 14), _field(_org, t('Charity name'), Icons.volunteer_activism_outlined)],
          const SizedBox(height: 14),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(labelText: t('Email'), prefixIcon: Icon(Icons.mail_outline)),
            validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch((v ?? '').trim()) ? null : t('Enter a valid email'),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(labelText: t('Phone (e.g. +201012345678)'), prefixIcon: Icon(Icons.phone_outlined)),
            validator: (v) => (v == null || v.isEmpty || RegExp(r'^\+?[0-9]{8,15}$').hasMatch(v)) ? null : t('Digits only, 8–15'),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _password,
            obscureText: _hide,
            textDirection: TextDirection.ltr,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: t('Password'),
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(tooltip: _hide ? t('Show password') : t('Hide password'), icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => _hide = !_hide)),
            ),
            validator: (v) => (v == null || v.length < 8) ? t('At least 8 characters') : null,
          ),
          const SizedBox(height: 8),
          _strength(_password.text),
          const SizedBox(height: 14),
          TextFormField(
            controller: _password2,
            obscureText: _hide,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(labelText: t('Confirm password'), prefixIcon: const Icon(Icons.lock_reset)),
            validator: (v) => v != _password.text ? t('The passwords do not match') : null,
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: W2W.onPrimary))
                : Text(t('Create account')),
          ),
        ],
      ),
    );
  }

  /// Simple password strength meter: length, numbers, letters and symbols.
  Widget _strength(String p) {
    var score = 0;
    if (p.length >= 8) score++;
    if (p.length >= 12) score++;
    if (RegExp(r'[0-9]').hasMatch(p) && RegExp(r'[A-Za-z]').hasMatch(p)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) score++;
    final (label, color) = switch (score) {
      0 || 1 => (t('Weak'), W2W.error),
      2 => (t('Fair'), W2W.tertiary),
      3 => (t('Good'), W2W.primary),
      _ => (t('Strong'), W2W.dark ? const Color(0xFF7DE3C3) : const Color(0xFF0B5D3B)),
    };
    if (p.isEmpty) return Text(t('Use 8+ characters with letters and numbers'), style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant));
    return Row(children: [
      for (var i = 0; i < 4; i++)
        Expanded(child: Container(height: 5, margin: const EdgeInsetsDirectional.only(end: 4), decoration: BoxDecoration(color: i < score ? color : W2W.surfaceLow, borderRadius: BorderRadius.circular(3)))),
      const SizedBox(width: 6),
      Text(label, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w700)),
    ]);
  }

  Widget _field(TextEditingController c, String label, IconData? icon) => TextFormField(
        controller: c,
        decoration: InputDecoration(labelText: label, prefixIcon: icon == null ? null : Icon(icon)),
        validator: (v) => (v == null || v.trim().isEmpty) ? t('Required') : null,
      );
}
