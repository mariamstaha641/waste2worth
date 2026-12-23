import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../provider/branches_screen.dart';
import '../provider/staff_screen.dart';
import '../provider/charity_discovery_screen.dart';
import 'notifications_screen.dart';
import '../../settings.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.profile, this.embedded = false});
  final Json profile;
  final bool embedded;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Json get profile => widget.profile;
  String? _phone;

  @override
  void initState() {
    super.initState();
    Repo.myPhones().then((p) {
      if (mounted && p.isNotEmpty) setState(() => _phone = '${p.first['phone_number']}');
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final role = Repo.roleOf(profile);
    final isProvider = ['admin', 'food_provider', 'staff'].contains(role);
    final name = '${profile['first_name']} ${profile['last_name']}';
    final body = ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // header
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: W2W.brandGradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: Colors.white,
              child: Text(_initials(name), style: TextStyle(color: W2W.primary, fontSize: 22, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                Text('${profile['email']}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  _pill(_roleIcon(role), pretty(role)),
                  _pill(profile['account_status'] == 'active' ? Icons.verified_outlined : Icons.hourglass_top, pretty(profile['account_status'])),
                ]),
              ]),
            ),
          ]),
        ),
        _section(t('Account')),
        _group([
          _tile(Icons.person_outline, t('Name'), name, () => _edit(context)),
          _tile(Icons.mail_outline, t('Email'), '${profile['email']}', null),
          _tile(Icons.phone_outlined, t('Phone'), _phone ?? t('Not added'), _editPhone),
        ]),
        _section(t('Preferences')),
        _group([
          ListTile(
            leading: Icon(Icons.translate, color: W2W.primary),
            title: Text(t('Language')),
            trailing: SegmentedButton<String>(
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: const [ButtonSegment(value: 'ar', label: Text('عربي')), ButtonSegment(value: 'en', label: Text('EN'))],
              selected: {isAr ? 'ar' : 'en'},
              onSelectionChanged: (v) => setLanguage(v.first),
            ),
          ),
          ValueListenableBuilder<double>(
            valueListenable: appTextScale,
            builder: (context, scale, _) => ListTile(
              leading: Icon(Icons.format_size, color: W2W.primary),
              title: Text(t('Text size')),
              subtitle: Text(t('Appearance'), style: const TextStyle(fontSize: 12)),
              trailing: SegmentedButton<double>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment(value: .9, label: Text('A', style: TextStyle(fontSize: 12))),
                  ButtonSegment(value: 1.0, label: Text('A', style: TextStyle(fontSize: 15))),
                  ButtonSegment(value: 1.15, label: Text('A', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
                ],
                selected: {scale},
                onSelectionChanged: (v) => setTextScale(v.first),
              ),
            ),
          ),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: appThemeMode,
            builder: (context, mode, _) => ListTile(
              leading: Icon(mode == ThemeMode.dark ? Icons.dark_mode_outlined : (mode == ThemeMode.light ? Icons.light_mode_outlined : Icons.brightness_auto_outlined), color: W2W.primary),
              title: Text(t('Theme')),
              subtitle: Text(switch (mode) { ThemeMode.dark => t('Dark'), ThemeMode.light => t('Light'), _ => t('Same as the phone') }, style: const TextStyle(fontSize: 12)),
              trailing: SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: [
                  ButtonSegment(value: ThemeMode.light, icon: const Icon(Icons.light_mode_outlined, size: 18), tooltip: t('Light')),
                  ButtonSegment(value: ThemeMode.system, icon: const Icon(Icons.brightness_auto_outlined, size: 18), tooltip: t('Same as the phone')),
                  ButtonSegment(value: ThemeMode.dark, icon: const Icon(Icons.dark_mode_outlined, size: 18), tooltip: t('Dark')),
                ],
                selected: {mode},
                onSelectionChanged: (v) => setThemeMode(v.first),
              ),
            ),
          ),
          _tile(Icons.notifications_outlined, t('Notifications'), t('Expiry, waste and donation alerts'),
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()))),
        ]),
        if (isProvider) ...[
          _section(t('Organization')),
          _group([
            _tile(Icons.store_outlined, t('Organizations & branches'), null,
                () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BranchesScreen()))),
            _tile(Icons.badge_outlined, t('Staff management'), null,
                () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StaffScreen()))),
            _tile(Icons.travel_explore, t('Charity directory'), null,
                () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CharityDiscoveryScreen()))),
          ]),
        ],
        _section(t('About')),
        _group([
          _tile(Icons.info_outline, t('Version'), t('Waste2Worth v1.0 · Phase 3'), null),
          _tile(Icons.shield_outlined, t('Your data'), t('Only your organization and the admin can change your data.'), null),
        ]),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: W2W.error, side: BorderSide(color: W2W.error), minimumSize: const Size.fromHeight(48)),
          onPressed: () async {
            if (await confirm(context, t('Sign out?'), t('You will need to log in again.'), ok: t('Sign out'))) {
              await Repo.signOut();
            }
          },
          icon: const Icon(Icons.logout),
          label: Text(t('Sign out')),
        ),
        const SizedBox(height: 24),
      ],
    );
    return widget.embedded ? body : Scaffold(appBar: AppBar(title: Text(t('Profile'))), body: body);
  }

  static String _initials(String name) =>
      name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2).map((w) => w[0].toUpperCase()).join();

  static IconData _roleIcon(String role) => switch (role) {
        'charity' => Icons.volunteer_activism_outlined,
        'driver' => Icons.local_shipping_outlined,
        'admin' => Icons.admin_panel_settings_outlined,
        _ => Icons.storefront_outlined,
      };

  Widget _pill(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(12)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Text(title, style: TextStyle(fontWeight: FontWeight.w800, color: W2W.onSurfaceVariant, fontSize: 13)),
      );

  Widget _group(List<Widget> tiles) => Card(
        child: Column(children: [
          for (final (i, w) in tiles.indexed) ...[
            w,
            if (i < tiles.length - 1) const Divider(indent: 56),
          ],
        ]),
      );

  Widget _tile(IconData icon, String title, String? value, VoidCallback? onTap) => ListTile(
        leading: Icon(icon, color: W2W.primary),
        title: Text(title),
        subtitle: value == null ? null : Text(value, style: const TextStyle(fontSize: 13)),
        trailing: onTap == null ? null : const Icon(Icons.chevron_right),
        onTap: onTap,
      );

  Future<void> _editPhone() async {
    final r = await inputSheet(context, title: t('Phone'), fields: [
      SheetField(t('Phone (e.g. +201012345678)'),
          initial: _phone ?? '',
          keyboard: TextInputType.phone,
          icon: Icons.phone_outlined,
          validator: (v) => v.isEmpty || RegExp(r'^\+?[0-9]{8,15}$').hasMatch(v) ? null : t('Digits only, 8–15')),
    ]);
    final v = r?.first;
    if (v == null) return;
    if (v.isNotEmpty && !RegExp(r'^\+?[0-9]{8,15}$').hasMatch(v)) {
      if (mounted) toast(context, t('Digits only, 8–15'), error: true);
      return;
    }
    try {
      await Repo.setPhone(v);
      setState(() => _phone = v.isEmpty ? null : v);
      if (mounted) toast(context, t('Profile updated'));
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    }
  }

  Future<void> _edit(BuildContext context) async {
    final r = await inputSheet(context, title: t('Edit profile'), fields: [
      SheetField(t('First name'), initial: '${profile['first_name'] ?? ''}', icon: Icons.person_outline, validator: (v) => v.isEmpty ? t('Required') : null),
      SheetField(t('Last name'), initial: '${profile['last_name'] ?? ''}', validator: (v) => v.isEmpty ? t('Required') : null),
    ]);
    if (r == null) return;
    final first = TextEditingController(text: r[0]), last = TextEditingController(text: r[1]);
    try {
      await Repo.updateProfile({'first_name': first.text.trim(), 'last_name': last.text.trim()});
      setState(() {
        profile['first_name'] = first.text.trim();
        profile['last_name'] = last.text.trim();
      });
      if (context.mounted) toast(context, t('Profile updated'));
    } catch (e) {
      if (context.mounted) toast(context, errorText(e), error: true);
    }
  }
}
