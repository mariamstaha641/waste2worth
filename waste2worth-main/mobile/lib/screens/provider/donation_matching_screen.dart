import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// FR 5: rank charities by need, distance and capacity (database function match_charities) and allocate.
class DonationMatchingScreen extends StatelessWidget {
  const DonationMatchingScreen({super.key, required this.donation});
  final Json donation;

  num get _qty => (donation['donation_item'] as List).fold<num>(0, (s, i) => s + n(i['quantity']));

  Future<List<Json>> _load() async {
    final matches = await Repo.matchCharities(donation['donation_id'] as int);
    final charities = {for (final c in await Repo.charities()) c['charity_id']: c};
    return [for (final m in matches) {...m, 'profile': charities[m['charity_id']]}];
  }

  @override
  Widget build(BuildContext context) {
    final cats = (donation['donation_item'] as List)
        .map((i) => (((i['inventory'] as Map?)?['food_item'] as Map?)?['food_category'] as Map?)?['name'])
        .whereType<String>()
        .toSet();
    return Scaffold(
      appBar: AppBar(title: Text(t('Donation matching'))),
      body: AsyncView<List<Json>>(
        load: _load,
        builder: (context, matches, reload) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(children: [
              Icon(Icons.auto_awesome, color: W2W.primary, size: 18),
              Text(' ${t('ACTIVE MATCHMAKING')}', style: TextStyle(color: W2W.primary, fontWeight: FontWeight.w700, letterSpacing: .5)),
            ]),
            Text(t('The most suitable charities for this surplus batch'), style: TextStyle(color: W2W.onSurfaceVariant)),
            const SizedBox(height: 12),
            Card(
              color: W2W.surfaceLow,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                  _info(t('Batch'), '#DON-${donation['donation_id']}'),
                  _info(t('Category'), cats.map(t).join('، ')),
                  _info(t('Quantity'), '${fmt(_qty)} ${t('kg')}'),
                ]),
              ),
            ),
            SectionTitle(tf('Top recommended ({n})', {'n': matches.length})),
            Text(t('Score out of 100 = food need (40) + distance (35) + capacity (25).'), style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant)),
            const SizedBox(height: 10),
            if (matches.isEmpty) EmptyHint(icon: Icons.travel_explore, title: t('No verified charities with a location yet.'), message: t('Charities appear here after the admin verifies them.')),
            for (final (i, m) in matches.indexed) _MatchCard(m: m, rank: i + 1, donation: donation, qty: _qty, cats: cats),
          ],
        ),
      ),
    );
  }

  Widget _info(String label, String value) => Column(children: [
        Text(label, style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
      ]);
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({required this.m, required this.rank, required this.donation, required this.qty, required this.cats});
  final Json m;
  final int rank;
  final Json donation;
  final num qty;
  final Set<String> cats;

  @override
  Widget build(BuildContext context) {
    final p = (m['profile'] ?? {}) as Map;
    final needs = List<String>.from(p['needed_categories'] ?? const []);
    final overlap = needs.where(cats.contains).toList();
    final score = n(m['score']);
    final km = n(m['distance_km']);
    final cap = n(p['beneficiary_capacity']);
    // the same three parts the database uses for the score (need 40 · distance 35 · capacity 25)
    final needPts = cats.isEmpty ? 0.0 : 40 * overlap.length / cats.length;
    final distPts = 35 * (1 - km / 30).clamp(0, 1);
    final capPts = 25 * (cap / (qty < 1 ? 1 : qty)).clamp(0, 1);
    final best = rank == 1;
    final reasons = <(IconData, String)>[
      if (overlap.isNotEmpty) (Icons.check_circle_outline, tf('Needs {cats} – exactly what you are donating', {'cats': overlap.map(t).join('، ')}))
      else (Icons.info_outline, t('Did not ask for these categories, but can still use them')),
      (Icons.near_me_outlined, km <= 5 ? tf('Very close: {km} km from the branch', {'km': fmt(km)}) : tf('{km} km from the branch', {'km': fmt(km)})),
      (Icons.groups_outlined, cap >= qty ? tf('Serves {n} people – enough to use all {q} kg', {'n': fmt(cap), 'q': fmt(qty)})
          : tf('Serves {n} people', {'n': fmt(cap)})),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: best ? W2W.primary : W2W.line, width: best ? 2 : 1),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (best)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: StatusChip(t('Best match'), icon: Icons.workspace_premium_outlined),
              ),
            Row(children: [
              CircleAvatar(
                backgroundColor: best ? W2W.primary : W2W.surfaceLow,
                child: Text('$rank', style: TextStyle(color: best ? W2W.onPrimary : W2W.primary, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${m['charity']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  Text('${p['city'] ?? ''} · ${tf('{km} km away', {'km': fmt(km)})}', style: TextStyle(color: W2W.onSurfaceVariant, fontSize: 13)),
                ]),
              ),
              _ScoreRing(score: score),
            ]),
            const SizedBox(height: 14),
            Text(t('Why this charity?'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            for (final r in reasons)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(r.$1, size: 18, color: W2W.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(r.$2, style: const TextStyle(fontSize: 13))),
                ]),
              ),
            const SizedBox(height: 10),
            _part(t('Food need'), needPts, 40),
            _part(t('Distance'), distPts.toDouble(), 35),
            _part(t('Capacity'), capPts.toDouble(), 25),
            if (needs.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final c in needs) StatusChip(t(c), color: overlap.contains(c) ? W2W.primary : W2W.onSurfaceVariant,
                    icon: overlap.contains(c) ? Icons.check : null),
              ]),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: (best ? FilledButton.icon : OutlinedButton.icon)(
                onPressed: () async {
                  final ok = await confirm(context, tf('Offer to {name}?', {'name': m['charity']}),
                      tf('{qty} kg will be offered. The charity confirms and a driver is assigned.', {'qty': fmt(qty)}), ok: t('Offer'));
                  if (!ok) return;
                  try {
                    await Repo.allocate(donationId: donation['donation_id'] as int, charityId: m['charity_id'] as int, quantity: qty, score: score);
                    if (context.mounted) {
                      toast(context, tf('Donation offered to {name}', {'name': m['charity']}));
                      Navigator.pop(context);
                    }
                  } catch (e) {
                    if (context.mounted) toast(context, errorText(e), error: true);
                  }
                },
                icon: const Icon(Icons.send_outlined, size: 18),
                label: Text(tf('Offer to {name}', {'name': m['charity']}), overflow: TextOverflow.ellipsis),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _part(String label, double pts, int max) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          SizedBox(width: 78, child: Text(label, style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant))),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: pts / max, minHeight: 7, backgroundColor: W2W.surfaceLow, color: W2W.primary),
            ),
          ),
          SizedBox(width: 48, child: Text('${pts.round()}/$max', textAlign: TextAlign.end, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
        ]),
      );
}

class _ScoreRing extends StatelessWidget {
  const _ScoreRing({required this.score});
  final num score;

  @override
  Widget build(BuildContext context) {
    final c = score >= 70 ? W2W.primary : (score >= 50 ? W2W.tertiary : W2W.error);
    return SizedBox(
      width: 54,
      height: 54,
      child: Stack(alignment: Alignment.center, children: [
        SizedBox(
          width: 54,
          height: 54,
          child: CircularProgressIndicator(value: score / 100, strokeWidth: 5, backgroundColor: W2W.surfaceLow, color: c),
        ),
        Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${score.round()}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: c)),
          Text(t('match'), style: TextStyle(fontSize: 10.5, color: W2W.onSurfaceVariant)),
        ]),
      ]),
    );
  }
}
