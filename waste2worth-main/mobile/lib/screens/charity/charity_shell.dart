import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../common/notifications_screen.dart';
import '../common/chef_screen.dart';
import '../common/donation_tracking_screen.dart';

/// Charity home: donation offers to accept / reject, received history, charity profile.
class CharityShell extends StatefulWidget {
  const CharityShell({super.key, required this.profile});
  final Json profile;

  @override
  State<CharityShell> createState() => _CharityShellState();
}

class _CharityShellState extends State<CharityShell> {
  int _tab = 0;
  Json? _charity;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = await Repo.myCharity();
    setState(() {
      _charity = c;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_charity == null) {
      return Scaffold(
        appBar: AppBar(title: Text(t('Waste2Worth'))),
        body: EmptyState(
          icon: Icons.volunteer_activism,
          title: t('No charity profile'),
          message: t('Your account is not linked to a charity profile yet.'),
          action: TextButton(onPressed: Repo.signOut, child: Text(t('Sign out'))),
        ),
      );
    }
    final pages = [
      _Offers(key: const ValueKey('offers'), charity: _charity!, history: false),
      _Offers(key: const ValueKey('history'), charity: _charity!, history: true),
      _CharityProfile(charity: _charity!, profile: widget.profile, onSaved: _load),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [Image.asset('assets/logo_mark.png', height: 32), const SizedBox(width: 8), Expanded(child: Text('${_charity!['name']}', overflow: TextOverflow.ellipsis))]),
        actions: [
          IconButton(
            tooltip: t('Ask the chef'),
            icon: const Icon(Icons.soup_kitchen_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChefScreen())),
          ),
          IconButton(
            tooltip: t('Notifications'),
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
          ),
        ],
      ),
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          HapticFeedback.selectionClick();
          setState(() => _tab = i);
        },
        destinations: [
          NavigationDestination(icon: Icon(Icons.inbox_outlined), selectedIcon: Icon(Icons.inbox, color: W2W.primary), label: t('Offers')),
          NavigationDestination(icon: Icon(Icons.history), label: t('Received')),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person, color: W2W.primary), label: t('Profile')),
        ],
      ),
    );
  }
}

class _Offers extends StatelessWidget {
  const _Offers({super.key, required this.charity, required this.history});
  final Json charity;
  final bool history;

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<Json>>(
      load: () => Repo.allocationsFor(charity['charity_id'] as int),
      builder: (context, all, reload) {
        final rows = all.where((a) => history ? a['status'] != 'proposed' : a['status'] == 'proposed').toList();
        final received = all.where((a) => a['status'] == 'completed').fold<num>(0, (s, a) => s + n(a['quantity']));
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!history) ...[
              Text(t('Food offers'), style: Theme.of(context).textTheme.headlineMedium),
              Text(t('Accept a donation and a driver will deliver it to you.'), style: TextStyle(color: W2W.onSurfaceVariant)),
              if (charity['verification_status'] != 'verified') ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: W2W.errorContainer, borderRadius: BorderRadius.circular(12)),
                  child: Text(t('Your charity is waiting for admin verification. You can see offers but cannot accept them yet.')),
                ),
              ],
            ] else ...[
              Row(children: [
                Expanded(child: StatCard(icon: Icons.inventory, value: '${all.where((a) => a['status'] == 'completed').length}', label: t('Donations received'))),
                const SizedBox(width: 12),
                Expanded(child: StatCard(icon: Icons.scale, value: '${fmt(received)} ${t('kg')}', label: t('Food received'), color: W2W.tertiary)),
              ]),
            ],
            const SizedBox(height: 12),
            if (rows.isEmpty)
              EmptyHint(
                icon: history ? Icons.inventory_2_outlined : Icons.inbox_outlined,
                title: history ? t('Nothing received yet') : t('No new offers right now'),
                message: history ? t('Donations you accept and receive are listed here.') : t('You will get a notification when a restaurant offers you food.'),
              ),
            for (final a in rows) _OfferCard(a: a, onChanged: reload),
          ],
        );
      },
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.a, required this.onChanged});
  final Json a;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final d = (a['donation'] ?? {}) as Map;
    final b = (d['branch'] ?? {}) as Map;
    final items = List<Json>.from(d['donation_item'] ?? []);
    final delivery = (a['delivery'] is List) ? ((a['delivery'] as List).isEmpty ? null : (a['delivery'] as List).first) : a['delivery'];
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.storefront, color: W2W.primary),
            const SizedBox(width: 8),
            Expanded(child: Text('${b['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
            StatusChip.forStatus(a['status']),
          ]),
          Text('${b['street'] ?? ''}, ${b['city'] ?? ''}', style: TextStyle(color: W2W.onSurfaceVariant)),
          const SizedBox(height: 8),
          for (final i in items)
            Text('• ${((i['inventory'] as Map?)?['food_item'] as Map?)?['name'] ?? ''} — ${qtyText(i['quantity'], i['unit'])}'),
          const SizedBox(height: 6),
          Text(tf('Total {qty} kg · pickup by {date}', {'qty': fmt(n(a['quantity'])), 'date': fmtDateTime(d['pickup_deadline'])}), style: const TextStyle(fontWeight: FontWeight.w600)),
          if (a['match_score'] != null) Text(tf('Match score {n}%', {'n': fmt(n(a['match_score']))}), style: TextStyle(color: W2W.primary, fontSize: 13)),
          if (delivery != null) ...[
            const SizedBox(height: 6),
            Row(children: [
              Icon(Icons.local_shipping, size: 16, color: W2W.tertiary),
              Text(' ${pretty(delivery['status'])} · ${delivery['driver_name'] ?? t('driver not assigned yet')} · ${delivery['tracking_number'] ?? ''}',
                  style: const TextStyle(fontSize: 13)),
            ]),
          ],
          if (a['status'] != 'proposed') ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DonationTrackingScreen(donationId: a['donation_id'] as int))),
                icon: const Icon(Icons.timeline, size: 18),
                label: Text(t('Track donation')),
              ),
            ),
          ],
          if (a['status'] == 'proposed') ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () async {
                    await Repo.respondAllocation(a['allocation_id'] as int, 'rejected');
                    onChanged();
                  },
                  child: Text(t('Decline')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: () async {
                    try {
                      await Repo.respondAllocation(a['allocation_id'] as int, 'accepted');
                      if (context.mounted) toast(context, t('Accepted – a driver will be assigned'));
                      onChanged();
                    } catch (e) {
                      if (context.mounted) {
                        toast(context, '$e'.contains('NOT_VERIFIED') ? t('Your charity is waiting for admin verification. You can see offers but cannot accept them yet.') : errorText(e), error: true);
                      }
                    }
                  },
                  child: Text(t('Accept')),
                ),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _CharityProfile extends StatefulWidget {
  const _CharityProfile({required this.charity, required this.profile, required this.onSaved});
  final Json charity;
  final Json profile;
  final Future<void> Function() onSaved;

  @override
  State<_CharityProfile> createState() => _CharityProfileState();
}

class _CharityProfileState extends State<_CharityProfile> {
  static const cats = ['Bakery', 'Dairy', 'Fruits', 'Meat', 'Vegetables', 'Prepared Food'];
  late final Set<String> _needs = Set<String>.from(widget.charity['needed_categories'] ?? const []);
  late final _capacity = TextEditingController(text: '${widget.charity['beneficiary_capacity'] ?? ''}');
  late final _street = TextEditingController(text: widget.charity['street'] ?? '');
  late final _city = TextEditingController(text: widget.charity['city'] ?? '');

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: CircleAvatar(backgroundColor: W2W.primary, child: Icon(Icons.volunteer_activism, color: W2W.onPrimary)),
            title: Text('${widget.charity['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${widget.profile['email']}'),
            trailing: StatusChip.forStatus(widget.charity['verification_status']),
          ),
        ),
        if (widget.charity['verification_status'] != 'verified')
          Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(t('An admin must verify your charity before it appears in donation matching.'), style: TextStyle(color: W2W.tertiary)),
          ),
        SectionTitle(t('What food do you need?')),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final c in cats)
            FilterChip(label: Text(t(c)), selected: _needs.contains(c), onSelected: (v) => setState(() => v ? _needs.add(c) : _needs.remove(c))),
        ]),
        const SizedBox(height: 14),
        TextField(controller: _capacity, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('Beneficiaries served'))),
        const SizedBox(height: 12),
        TextField(controller: _street, decoration: InputDecoration(labelText: t('Street'))),
        const SizedBox(height: 12),
        TextField(controller: _city, decoration: InputDecoration(labelText: t('City'))),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () async {
            try {
              await Repo.updateCharity(widget.charity['charity_id'] as int, {
                'needed_categories': _needs.toList(),
                'beneficiary_capacity': int.tryParse(_capacity.text),
                'street': _street.text,
                'city': _city.text,
              });
              if (context.mounted) toast(context, t('Profile saved'));
              widget.onSaved();
            } catch (e) {
              if (context.mounted) toast(context, errorText(e), error: true);
            }
          },
          child: Text(t('Save')),
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: W2W.error, minimumSize: const Size.fromHeight(48)),
          onPressed: Repo.signOut,
          icon: const Icon(Icons.logout),
          label: Text(t('Sign out')),
        ),
      ],
    );
  }
}
