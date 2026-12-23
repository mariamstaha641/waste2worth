import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/timeline.dart';
import '../provider/donation_matching_screen.dart';

/// Where is my donation? One screen for the provider and the charity: summary + step-by-step timeline.
class DonationTrackingScreen extends StatefulWidget {
  const DonationTrackingScreen({super.key, required this.donationId, this.canMatch = false});
  final int donationId;
  final bool canMatch;

  @override
  State<DonationTrackingScreen> createState() => _DonationTrackingScreenState();
}

class _DonationTrackingScreenState extends State<DonationTrackingScreen> {
  final _key = GlobalKey<AsyncViewState<Json?>>();

  @override
  void initState() {
    super.initState();
    Repo.changes.addListener(_reload);
  }

  void _reload() => _key.currentState?.reload();

  @override
  void dispose() {
    Repo.changes.removeListener(_reload);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tf('Track #DON-{id}', {'id': widget.donationId}))),
      body: AsyncView<Json?>(
        key: _key,
        load: () => Repo.donationById(widget.donationId),
        builder: (context, d, reload) {
          if (d == null) return EmptyState(icon: Icons.search_off, title: t('Donation not found'));
          final steps = donationSteps(d, t: t, tf: tf, when: (v) => v == null ? null : fmtDateTime(v));
          final done = steps.where((s) => s.state == StepState2.done).length;
          final current = steps.where((s) => s.state == StepState2.current).firstOrNull;
          final items = List<Json>.from(d['donation_item'] ?? const []);
          final branch = (d['branch'] ?? {}) as Map;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // summary
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: W2W.surfaceLow, borderRadius: BorderRadius.circular(12)),
                        child: Icon(Icons.volunteer_activism, color: W2W.primary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('#DON-${d['donation_id']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                          Text('${branch['name'] ?? ''}', style: TextStyle(color: W2W.onSurfaceVariant, fontSize: 13)),
                        ]),
                      ),
                      StatusChip.forStatus(d['status']),
                    ]),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: steps.isEmpty ? 0 : done / steps.length,
                        minHeight: 8,
                        backgroundColor: W2W.surfaceLow,
                        color: d['status'] == 'cancelled' || d['status'] == 'expired' ? W2W.error : W2W.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      current == null
                          ? (d['status'] == 'delivered' ? t('Delivered – thank you for saving this food') : t('This donation has ended'))
                          : tf('Now: {step}', {'step': current.title}),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const Divider(height: 24),
                    for (final i in items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(children: [
                          CategoryIcon((((i['inventory'] as Map?)?['food_item'] as Map?)?['food_category'] as Map?)?['name']),
                          const SizedBox(width: 10),
                          Expanded(child: Text('${((i['inventory'] as Map?)?['food_item'] as Map?)?['name'] ?? ''}')),
                          Text(qtyText(i['quantity'], i['unit']), style: const TextStyle(fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    const SizedBox(height: 6),
                    Text(tf('Total: {qty}', {'qty': itemsTotal(items)}), style: TextStyle(color: W2W.onSurfaceVariant, fontSize: 13)),
                  ]),
                ),
              ),
              SectionTitle(t('Donation journey')),
              Card(child: Padding(padding: const EdgeInsets.all(16), child: TrackTimeline(steps: steps))),
              if (widget.canMatch && d['status'] == 'available') ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => DonationMatchingScreen(donation: d)));
                    reload();
                  },
                  icon: const Icon(Icons.auto_awesome),
                  label: Text(t('Find the best charity')),
                ),
              ],
              if ((d['notes'] ?? '').toString().isNotEmpty) ...[
                SectionTitle(t('Notes')),
                Text('${d['notes']}'),
              ],
            ],
          );
        },
      ),
    );
  }
}
