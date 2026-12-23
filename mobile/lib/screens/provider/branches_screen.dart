import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Organization management + branch information.
class BranchesScreen extends StatelessWidget {
  const BranchesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Organizations & branches'))),
      body: AsyncView<List<Json>>(
        load: () => Repo.organizations(all: Repo.isAdminCached),
        builder: (context, orgs, reload) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final o in orgs)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ExpansionTile(
                  shape: const Border(),
                  leading: CircleAvatar(backgroundColor: W2W.surfaceLow, child: Icon(Icons.storefront, color: W2W.primary)),
                  title: Text('${o['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${pretty(o['type'])} · ${o['city'] ?? ''} · ${tf('Reg. {n}', {'n': o['registration_number'] ?? '-'})}'),
                  children: [
                    for (final b in List<Json>.from(o['branch'] ?? []))
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.location_on_outlined),
                        title: Text('${b['name']}'),
                        trailing: StatusChip.forStatus(b['status']),
                        onTap: () => _showBranch(context, b['branch_id'] as int),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showBranch(BuildContext context, int id) async {
    final b = (await Repo.branches(all: Repo.isAdminCached)).firstWhere((x) => x['branch_id'] == id);
    if (!context.mounted) return;
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${b['name']}', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          _row(Icons.store, '${(b['organization'] as Map)['name']}'),
          _row(Icons.place, '${b['street'] ?? ''}, ${b['city'] ?? ''}, ${b['governorate'] ?? ''}'),
          _row(Icons.schedule, tf('Opening hours: {h}', {'h': b['opening_hours'] ?? '-'})),
          _row(Icons.my_location, '${b['latitude']}, ${b['longitude']}'),
          _row(Icons.info_outline, tf('Status: {s}', {'s': pretty(b['status'])})),
        ]),
      ),
    );
  }

  Widget _row(IconData i, String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [Icon(i, size: 18, color: W2W.primary), const SizedBox(width: 10), Expanded(child: Text(t))]),
      );
}
