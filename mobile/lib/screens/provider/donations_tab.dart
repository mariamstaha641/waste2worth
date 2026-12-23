import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'create_donation_screen.dart';
import '../../widgets/timeline.dart';
import '../common/donation_tracking_screen.dart';

/// Donations overview + history for the selected branch.
class DonationsTab extends StatefulWidget {
  const DonationsTab({super.key, required this.branch});
  final Json branch;

  @override
  State<DonationsTab> createState() => _DonationsTabState();
}

class _DonationsTabState extends State<DonationsTab> {
  final _key = GlobalKey<AsyncViewState<List<Json>>>();
  String _filter = 'active';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => CreateDonationScreen(branch: widget.branch)));
          _key.currentState?.reload();
        },
        icon: const Icon(Icons.add),
        label: Text(t('New donation')),
      ),
      body: AsyncView<List<Json>>(
        key: _key,
        load: () => Repo.donations(widget.branch['branch_id'] as int),
        builder: (context, all, reload) {
          bool active(Json d) => ['available', 'matched', 'picked_up'].contains(d['status']);
          bool match(Json d, String f) => switch (f) {
                'active' => active(d),
                'needs' => d['status'] == 'available',
                'way' => d['status'] == 'matched' || d['status'] == 'picked_up',
                'done' => d['status'] == 'delivered',
                _ => !active(d),
              };
          final list = all.where((d) => match(d, _filter)).toList();
          final delivered = all.where((d) => d['status'] == 'delivered');
          final kg = delivered.fold<num>(0, (s, d) => s + _qty(d));
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              Text(t('Donations'), style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: StatCard(icon: Icons.volunteer_activism, value: '${delivered.length}', label: t('Delivered'))),
                const SizedBox(width: 12),
                Expanded(child: StatCard(icon: Icons.scale, value: '${fmt(kg)} ${t('kg')}', label: t('Food rescued'), color: W2W.tertiary)),
              ]),
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final f in [('active', t('Active')), ('needs', t('Needs a charity')), ('way', t('In progress')), ('done', t('Delivered')), ('history', t('History'))])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        label: Text('${f.$2} (${all.where((d) => match(d, f.$1)).length})'),
                        selected: _filter == f.$1,
                        onSelected: (_) => setState(() => _filter = f.$1),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                EmptyHint(icon: Icons.volunteer_activism_outlined, title: t('No donations here yet'), message: t('Surplus food you donate shows here with its journey to the charity.'))
              else
                for (final d in list) _DonationCard(d: d, onChanged: reload),
            ],
          );
        },
      ),
    );
  }

  static num _qty(Json d) => (d['donation_item'] as List).fold<num>(0, (s, i) => s + n(i['quantity']));
}

class _DonationCard extends StatelessWidget {
  const _DonationCard({required this.d, required this.onChanged});
  final Json d;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final items = List<Json>.from(d['donation_item']);
    final names = items.map((i) => ((i['inventory'] as Map?)?['food_item'] as Map?)?['name'] ?? '').toSet().join('، ');
    final steps = donationSteps(d, t: t, tf: tf, when: (v) => v == null ? null : fmtDateTime(v));
    final current = steps.where((s) => s.state == StepState2.current).firstOrNull;
    // 5 milestones shown on the card; the full journey is one tap away
    final milestones = [t('Created'), t('Matched'), t('Accepted'), t('Picked up'), t('Delivered')];
    final reached = _reached(d);
    final ended = d['status'] == 'cancelled' || d['status'] == 'expired';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PressScale(child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            await Navigator.push(context, MaterialPageRoute(
                builder: (_) => DonationTrackingScreen(donationId: d['donation_id'] as int, canMatch: true)));
            onChanged();
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('#DON-${d['donation_id']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(width: 8),
                Text(fmtDate(d['donation_date'], year: false), style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant)),
                const Spacer(),
                StatusChip.forStatus(d['status']),
              ]),
              const SizedBox(height: 6),
              Text(names, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 4),
              Text('${itemsTotal(items)} · ${tf('Pickup by {date}', {'date': fmtDateTime(d['pickup_deadline'])})}',
                  style: TextStyle(fontSize: 13, color: W2W.onSurfaceVariant)),
              const SizedBox(height: 14),
              // mini progress: each milestone is a dot with its label right under it, joined by a line
              LayoutBuilder(builder: (context, c) {
                final seg = c.maxWidth / milestones.length;
                return Stack(children: [
                  PositionedDirectional(
                    start: seg / 2, end: seg / 2, top: 8,
                    child: Container(height: 2, color: W2W.line),
                  ),
                  if (reached > 1)
                    PositionedDirectional(
                      start: seg / 2, top: 8,
                      child: Container(height: 2, width: seg * (reached - 1).clamp(0, milestones.length - 1), color: W2W.primary),
                    ),
                  Row(children: [
                    for (var i = 0; i < milestones.length; i++)
                      Expanded(
                        child: Column(children: [
                          Container(
                            color: W2W.card,
                            child: Icon(i < reached ? Icons.check_circle : (i == reached && !ended ? Icons.radio_button_checked : Icons.circle_outlined),
                                size: 18, color: i < reached ? W2W.primary : (i == reached && !ended ? W2W.tertiary : W2W.outline)),
                          ),
                          const SizedBox(height: 4),
                          Text(milestones[i], textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 10, color: i < reached ? W2W.primary : W2W.onSurfaceVariant, fontWeight: i == reached ? FontWeight.w700 : FontWeight.w500)),
                        ]),
                      ),
                  ]),
                ]);
              }),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(color: ended ? W2W.errorContainer : W2W.surfaceLow, borderRadius: BorderRadius.circular(10)),
                child: Row(children: [
                  Icon(d['status'] == 'available' ? Icons.auto_awesome : (ended ? Icons.info_outline : Icons.near_me_outlined),
                      size: 16, color: ended ? W2W.error : W2W.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      d['status'] == 'available'
                          ? t('Tap to find the best charity')
                          : (current == null ? (ended ? pretty(d['status']) : t('Delivered – thank you for saving this food')) : tf('Now: {step}', {'step': current.title})),
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ended ? W2W.error : W2W.primary),
                    ),
                  ),
                  Icon(Icons.chevron_right, size: 18, color: ended ? W2W.error : W2W.primary),
                ]),
              ),
            ]),
          ),
        ),
      )),
    );
  }

  /// How many of the 5 milestones are done.
  static int _reached(Json d) {
    final allocs = List<Json>.from(d['donation_allocation'] ?? const []).where((a) => a['status'] != 'rejected').toList();
    final a = allocs.lastOrNull;
    final dl = a?['delivery'];
    final delivery = dl is List ? (dl.isEmpty ? null : dl.first as Map) : dl as Map?;
    final ds = '${delivery?['status'] ?? ''}';
    if (d['status'] == 'delivered' || ds == 'delivered') return 5;
    if (ds == 'picked_up' || ds == 'in_transit' || d['status'] == 'picked_up') return 4;
    if (a != null && (a['status'] == 'accepted' || a['status'] == 'completed')) return 3;
    if (a != null) return 2;
    return 1;
  }
}
