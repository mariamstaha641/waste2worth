import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Charity discovery + charity profile.
class CharityDiscoveryScreen extends StatefulWidget {
  const CharityDiscoveryScreen({super.key});

  @override
  State<CharityDiscoveryScreen> createState() => _CharityDiscoveryScreenState();
}

class _CharityDiscoveryScreenState extends State<CharityDiscoveryScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Charity directory'))),
      body: AsyncView<List<Json>>(
        load: Repo.charities,
        builder: (context, rows, reload) {
          final list = rows.where((c) => '${c['name']} ${c['city']} ${(c['needed_categories'] ?? []).join(' ')}'.toLowerCase().contains(_q.toLowerCase())).toList();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                decoration: InputDecoration(hintText: t('Search by name, city or food type'), prefixIcon: Icon(Icons.search), isDense: true),
                onChanged: (v) => setState(() => _q = v),
              ),
              const SizedBox(height: 12),
              for (final c in list)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(backgroundColor: W2W.surfaceLow, child: Icon(Icons.volunteer_activism, color: W2W.primary)),
                    title: Text('${c['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${c['city'] ?? ''} · ${tf('{n} beneficiaries\nNeeds: {needs}', {'n': c['beneficiary_capacity'] ?? 0, 'needs': (c['needed_categories'] ?? []).map((x) => t('$x')).join('، ')})}'),
                    isThreeLine: true,
                    trailing: Icon(c['verification_status'] == 'verified' ? Icons.verified : Icons.hourglass_top,
                        color: c['verification_status'] == 'verified' ? W2W.primary : W2W.tertiary),
                    onTap: () => _details(c),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  void _details(Json c) => showModalBottomSheet(
        context: context,
        builder: (_) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('${c['name']}', style: Theme.of(context).textTheme.headlineSmall)),
              StatusChip.forStatus(c['verification_status']),
            ]),
            const SizedBox(height: 12),
            Text(tf('Registration: {n}', {'n': c['registration_number'] ?? '-'})),
            Text(tf('Contact: {n}', {'n': c['contact_email'] ?? '-'})),
            Text(tf('Address: {n}', {'n': '${c['street'] ?? ''}, ${c['city'] ?? ''}'})),
            Text(tf('Capacity: {n} beneficiaries', {'n': c['beneficiary_capacity'] ?? 0})),
            const SizedBox(height: 10),
            Wrap(spacing: 6, children: [for (final n in (c['needed_categories'] ?? [])) StatusChip(t('$n'))]),
          ]),
        ),
      );
}
