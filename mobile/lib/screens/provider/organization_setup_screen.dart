import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/auth_header.dart';

/// First screen of a new food provider: name the organization and its first branch.
/// The branch location (for charity matching and the driver's trip) comes from the chosen city.
class OrganizationSetupScreen extends StatefulWidget {
  const OrganizationSetupScreen({super.key, required this.profile, required this.onDone});
  final Json profile;
  final Future<void> Function() onDone;

  @override
  State<OrganizationSetupScreen> createState() => _OrganizationSetupScreenState();
}

class _OrganizationSetupScreenState extends State<OrganizationSetupScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _branch = TextEditingController();
  final _street = TextEditingController();
  final _phone = TextEditingController();
  String _type = 'restaurant';
  String? _city;
  List<String> _cities = [];
  bool _busy = false;

  static const _types = [
    ('restaurant', Icons.restaurant),
    ('cafeteria', Icons.local_cafe_outlined),
    ('hotel', Icons.hotel_outlined),
    ('supermarket', Icons.storefront_outlined),
    ('cloud_kitchen', Icons.soup_kitchen_outlined),
    ('household', Icons.home_outlined),
    ('other', Icons.more_horiz),
  ];

  @override
  void initState() {
    super.initState();
    Repo.cities().then((c) {
      // the table holds Arabic and English spellings of each city: show the ones in the app's language
      final arabic = RegExp(r'[\u0600-\u06FF]');
      final mine = c.where((x) => arabic.hasMatch(x) == isAr).toList();
      // drop spelling variants that differ only by ة/ه or أ/ا
      String norm(String x) => x.replaceAll('ة', 'ه').replaceAll(RegExp('[أإآ]'), 'ا').toLowerCase();
      final seen = <String>{};
      if (mounted) setState(() => _cities = [for (final x in (mine.isEmpty ? c : mine)) if (seen.add(norm(x))) x]);
    }).catchError((_) {});
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await Repo.setupOrganization(
        name: _name.text.trim(),
        type: _type,
        branch: _branch.text.trim().isEmpty ? _name.text.trim() : _branch.text.trim(),
        city: _city!,
        street: _street.text.trim(),
        phone: _phone.text.trim(),
      );
      if (!mounted) return;
      toast(context, t('Your organization is ready – add your first stock'));
      await widget.onDone();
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
          AuthHeader(
            title: tf('Welcome, {name}', {'name': widget.profile['first_name'] ?? ''}),
            subtitle: t('Set up your place in one step – you can add more branches later.'),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _form,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(t('What kind of place is it?'), style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final (v, icon) in _types)
                    ChoiceChip(
                      avatar: Icon(icon, size: 18),
                      label: Text(pretty(v)),
                      selected: _type == v,
                      onSelected: (_) => setState(() => _type = v),
                    ),
                ]),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _name,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(labelText: t('Organization name'), hintText: t('e.g. Nile Bites'), prefixIcon: const Icon(Icons.business_outlined)),
                  validator: (v) => (v ?? '').trim().length < 2 ? t('Required') : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _branch,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(labelText: t('First branch name'), hintText: t('e.g. Smouha branch'), helperText: t('Leave empty to use the organization name'),
                      prefixIcon: const Icon(Icons.store_mall_directory_outlined)),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: _city,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: t('City / area'), prefixIcon: const Icon(Icons.location_city_outlined),
                      helperText: t('Used to find the nearest charities')),
                  items: [for (final c in _cities) DropdownMenuItem(value: c, child: Text(c))],
                  onChanged: (v) => setState(() => _city = v),
                  validator: (v) => v == null ? t('Choose the city') : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _street,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(labelText: t('Street address (optional)'), prefixIcon: const Icon(Icons.signpost_outlined)),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(labelText: t('Branch phone (optional)'), prefixIcon: const Icon(Icons.phone_outlined)),
                  validator: (v) => (v ?? '').trim().isEmpty || RegExp(r'^\+?[0-9]{8,15}$').hasMatch(v!.trim()) ? null : t('Digits only, 8–15'),
                ),
                const SizedBox(height: 22),
                FilledButton.icon(
                  onPressed: _busy ? null : _save,
                  icon: _busy
                      ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: W2W.onPrimary))
                      : const Icon(Icons.check),
                  label: Text(t('Create and start')),
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: Repo.signOut, child: Text(t('Sign out'))),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
