import 'package:material_ui/material_ui.dart';
import '../theme.dart';

enum StepState2 { done, current, todo, failed }

class TimelineStep {
  const TimelineStep({required this.icon, required this.title, this.subtitle, this.time, this.state = StepState2.todo});
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? time;
  final StepState2 state;
}

/// Vertical tracking timeline: done steps green with a tick, the current step highlighted, the rest grey.
class TrackTimeline extends StatelessWidget {
  const TrackTimeline({super.key, required this.steps});
  final List<TimelineStep> steps;

  static Color colorOf(StepState2 s) => switch (s) {
        StepState2.done => W2W.primary,
        StepState2.current => W2W.tertiary,
        StepState2.failed => W2W.error,
        StepState2.todo => W2W.outline,
      };

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      for (final (i, s) in steps.indexed)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              width: 36,
              child: Column(children: [
                _Dot(step: s),
                if (i < steps.length - 1)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: s.state == StepState2.done ? W2W.primary : W2W.line,
                    ),
                  ),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: i < steps.length - 1 ? 18 : 0, top: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(s.title,
                          style: TextStyle(
                            fontWeight: s.state == StepState2.todo ? FontWeight.w500 : FontWeight.w700,
                            color: s.state == StepState2.todo ? W2W.onSurfaceVariant : (s.state == StepState2.failed ? W2W.error : W2W.onSurface),
                          )),
                    ),
                    if (s.time != null) Text(s.time!, style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant)),
                  ]),
                  if (s.subtitle != null && s.subtitle!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(s.subtitle!, style: TextStyle(fontSize: 13, color: W2W.onSurfaceVariant)),
                    ),
                ]),
              ),
            ),
          ]),
        ),
    ]);
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.step});
  final TimelineStep step;

  @override
  Widget build(BuildContext context) {
    final c = TrackTimeline.colorOf(step.state);
    final filled = step.state == StepState2.done || step.state == StepState2.failed;
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? c : (step.state == StepState2.current ? W2W.tertiaryContainer.withValues(alpha: .45) : W2W.card),
        border: Border.all(color: c, width: 2),
      ),
      child: Icon(
        step.state == StepState2.done ? Icons.check_rounded : (step.state == StepState2.failed ? Icons.close_rounded : step.icon),
        size: 18,
        color: filled ? W2W.card : c,
      ),
    );
  }
}

/// Builds the donation journey from the database rows (same steps for the provider, the charity and the admin).
/// [d] is a donation with donation_allocation(..., charity_profile(name), delivery(..., food_safety_check(...))).
List<TimelineStep> donationSteps(Map d, {required String Function(String) t, required String Function(String, Map<String, Object?>) tf,
    required String? Function(dynamic) when}) {
  final allocs = List<Map>.from(d['donation_allocation'] ?? const [])
    ..sort((a, b) => '${a['allocation_date']}'.compareTo('${b['allocation_date']}'));
  final current = allocs.where((a) => a['status'] != 'rejected').lastOrNull;
  final declined = allocs.where((a) => a['status'] == 'rejected').toList();
  Map? delivery;
  final dl = current?['delivery'];
  if (dl is List && dl.isNotEmpty) delivery = dl.first as Map;
  if (dl is Map) delivery = dl;
  final checks = List<Map>.from(delivery?['food_safety_check'] ?? const [])
    ..sort((a, b) => '${a['check_time']}'.compareTo('${b['check_time']}'));
  final passed = checks.where((c) => c['compliance_status'] == 'passed').lastOrNull;
  final failed = checks.isNotEmpty && passed == null;
  final ds = '${delivery?['status'] ?? ''}';
  final status = '${d['status']}';
  final charity = (current?['charity_profile'] as Map?)?['name'];

  final done = <bool>[
    true,
    current != null,
    current != null && (current['status'] == 'accepted' || current['status'] == 'completed'),
    delivery?['driver_name'] != null,
    passed != null,
    ['picked_up', 'in_transit', 'delivered'].contains(ds),
    ['in_transit', 'delivered'].contains(ds),
    ds == 'delivered' || status == 'delivered',
  ];
  final firstOpen = done.indexOf(false);
  StepState2 st(int i) => done[i] ? StepState2.done : (i == firstOpen ? StepState2.current : StepState2.todo);

  final steps = <TimelineStep>[
    TimelineStep(icon: Icons.add_box_outlined, title: t('Donation created'), time: when(d['donation_date']),
        subtitle: tf('Pickup by {date}', {'date': when(d['pickup_deadline'])}), state: st(0)),
    for (final r in declined)
      TimelineStep(icon: Icons.block, title: tf('Declined by {name}', {'name': (r['charity_profile'] as Map?)?['name'] ?? ''}),
          time: when(r['allocation_date']), state: StepState2.failed),
    TimelineStep(icon: Icons.handshake_outlined, title: t('Offered to a charity'), time: current == null ? null : when(current['allocation_date']),
        subtitle: charity == null ? t('Choose the best charity from the suggestions')
            : '$charity${current?['match_score'] != null ? ' · ${tf('{n}% match', {'n': (current!['match_score'] as num).round()})}' : ''}',
        state: st(1)),
    TimelineStep(icon: Icons.thumb_up_alt_outlined, title: t('Charity accepted'),
        subtitle: done[2] ? t('A delivery job was created for drivers') : (current != null ? t('Waiting for the charity to answer') : null), state: st(2)),
    TimelineStep(icon: Icons.person_pin_circle_outlined, title: t('Driver assigned'),
        subtitle: delivery?['driver_name'] != null ? '${delivery!['driver_name']} · ${delivery['tracking_number'] ?? ''}' : null, state: st(3)),
    TimelineStep(icon: Icons.health_and_safety_outlined, title: t('Food safety check'),
        time: passed != null ? when(passed['check_time']) : null,
        subtitle: passed != null
            ? tf('Passed · {temp} °C', {'temp': passed['temperature_c']})
            : (failed ? t('Last check failed – the food must not be delivered') : null),
        state: failed && !done[4] ? StepState2.failed : st(4)),
    TimelineStep(icon: Icons.inventory_2_outlined, title: t('Picked up'), time: when(delivery?['pickup_time']), state: st(5)),
    TimelineStep(icon: Icons.local_shipping_outlined, title: t('On the way'), state: st(6)),
    TimelineStep(icon: Icons.flag_outlined, title: t('Delivered'), time: when(delivery?['delivery_time']),
        subtitle: done[7] && charity != null ? tf('Received by {name}', {'name': charity}) : null, state: st(7)),
  ];
  if (status == 'cancelled' || status == 'expired') {
    // stop the journey where it ended
    final keep = steps.where((s) => s.state == StepState2.done || s.state == StepState2.failed).toList();
    return [
      ...keep,
      TimelineStep(icon: Icons.cancel_outlined, title: status == 'cancelled' ? t('Donation cancelled') : t('Donation expired before pickup'),
          state: StepState2.failed),
    ];
  }
  return steps;
}
