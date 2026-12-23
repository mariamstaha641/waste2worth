import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'app_frame.dart' show Net;
import '../l10n.dart';
import 'package:intl/intl.dart';
import '../theme.dart';
import '../data/repo.dart' show n;

final _num = NumberFormat('#,##0.#');
String fmt(num? v) => _num.format(v ?? 0);
final _arMonths = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

/// "12 Dec 2026" in English, "12 ديسمبر 2026" in Arabic (western digits in both, so numbers read the same).
String fmtDate(dynamic v, {bool year = true}) {
  if (v == null) return '-';
  final d = DateTime.tryParse('$v')?.toLocal();
  if (d == null) return '$v';
  if (isAr) return '${d.day} ${_arMonths[d.month - 1]}${year ? ' ${d.year}' : ''}';
  return DateFormat(year ? 'd MMM yyyy' : 'd MMM').format(d);
}

String fmtDateTime(dynamic v) {
  if (v == null) return '-';
  final d = DateTime.tryParse('$v')?.toLocal();
  if (d == null) return '$v';
  final hm = DateFormat('HH:mm').format(d);
  return isAr ? '${d.day} ${_arMonths[d.month - 1]}، $hm' : DateFormat('d MMM, HH:mm').format(d);
}

/// Unit shown to the user: kg → كيلو, meal → وجبة …
String unitLabel(dynamic u) => t('unit:${u ?? ''}') == 'unit:${u ?? ''}' ? '${u ?? ''}' : t('unit:$u');

/// "8 kg" / "8 كيلو"
String qtyText(dynamic q, dynamic unit) => '${fmt(n(q))} ${unitLabel(unit)}';

/// Total of donation items: "76.6 liters" when all items share a unit, "12 kg + 5 l" otherwise.
String itemsTotal(List items) {
  final by = <String, num>{};
  for (final i in items) {
    by.update('${i['unit'] ?? 'kg'}', (v) => v + n(i['quantity']), ifAbsent: () => n(i['quantity']));
  }
  return by.entries.map((e) => qtyText(e.value, e.key)).join(' + ');
}

String pretty(String? s) => s == null || s.isEmpty ? '-' : t((s[0].toUpperCase() + s.substring(1)).replaceAll('_', ' '));

/// Short result message after an action. Green with a tick for success, red with the reason for errors.
/// Success gives a light vibration, errors a stronger one; errors can offer "Try again".
void toast(BuildContext context, String msg, {bool error = false, VoidCallback? onRetry}) {
  error ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: .4, end: 1),
          duration: const Duration(milliseconds: 380),
          curve: Curves.elasticOut,
          builder: (_, v, child) => Transform.scale(scale: v, child: child),
          child: Icon(error ? Icons.error_outline : Icons.check_circle_rounded, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(msg, style: const TextStyle(color: Colors.white))),
      ]),
      // fixed dark-enough colors so white text stays readable in light and dark mode
      backgroundColor: error ? const Color(0xFFB3261E) : const Color(0xFF156A5C),
      duration: Duration(seconds: error ? 6 : 3),
      action: onRetry == null ? null : SnackBarAction(label: t('Try again'), textColor: Colors.white, onPressed: onRetry),
    ));
}

/// True when the error means "no connection" (so the app shows the offline banner instead of a scary message).
bool isNetworkError(Object e) {
  final s = '$e';
  return s.contains('Failed host lookup') || s.contains('SocketException') || s.contains('Failed to fetch') ||
      s.contains('ClientException') || s.contains('Connection closed') || s.contains('Network is unreachable') || s.contains('TimeoutException');
}

/// Turns database / network errors into a sentence that says what went wrong and how to fix it.
String errorText(Object e) {
  final s = e.toString();
  final raw = RegExp(r'message: ([^,]+(?:,[^:]+)?)(?:, code|, details|\)$)').firstMatch(s)?.group(1) ??
      RegExp(r'message: ([^,]+)').firstMatch(s)?.group(1) ??
      s.replaceFirst('Exception: ', '');
  RegExpMatch? m;
  if ((m = RegExp(r'Only ([\d.]+) left in this batch').firstMatch(raw)) != null) {
    return tf('Only {n} left in this batch – the rest is already in other donations. Lower the quantity.', {'n': fmt(num.parse(m!.group(1)!))});
  }
  if (raw.contains('Expired food cannot be donated')) return t('This food has expired, so it cannot be donated. Record it as waste instead.');
  if (raw.contains('before the pickup deadline')) return t('This batch expires before the pickup time. Choose a shorter pickup time.');
  if (raw.contains('more than the stock')) return t('The quantity is more than what is in stock. Lower it.');
  if (raw.contains('Pickup needs a passed food safety check')) return t('Record a food-safety check that passes before pickup.');
  if (raw.contains('Invalid login credentials')) return t('Wrong email or password. Check them and try again.');
  if (raw.contains('Email not confirmed')) return t('Your email is not confirmed yet. Open the link we sent you, or send it again.');
  if (raw.contains('User already registered') || raw.contains('already been registered')) return t('This email already has an account. Log in or reset the password.');
  if (raw.contains('rate limit') || raw.contains('For security purposes')) return t('Too many emails in a short time. Wait a minute and try again.');
  if (raw.contains('should be different from the old')) return t('The new password must be different from the old one.');
  if (raw.contains('Password should be at least')) return t('The password is too short.');
  if (raw.contains('Email address') && raw.contains('invalid')) return t('This email address is not accepted. Check it and try again.');
  if (raw.contains('otp_expired') || raw.contains('invalid or has expired')) return t('This link has expired. Ask for a new one.');
  if (isNetworkError(e)) {
    Net.reportOffline();
    return t('No internet connection. Check your connection and try again.');
  }
  if (raw.contains('JWT expired') || raw.contains('invalid JWT') || raw.contains('refresh_token')) return t('Your session has ended. Log in again.');
  if (raw.contains('row-level security') || raw.contains('42501') || raw.contains('permission denied')) {
    return t('Your account is not allowed to do this. Ask your manager or the admin.');
  }
  if (raw.contains('violates foreign key')) return t('This item is linked to other records, so it cannot be changed this way.');
  if (raw.contains('500') && raw.contains('Internal')) return t('The server had a problem. Try again in a minute.');
  if (raw.contains('duplicate key') && raw.contains('batch')) return t('This batch number already exists in this branch. Use another number.');
  if (raw.contains('violates check constraint')) return t('Some values are not valid. Check the numbers and dates.');
  return raw;
}

/// Loads data and shows: a skeleton the first time, the content (fading in), or a clear error with "Try again".
/// While refreshing, the old content stays on screen with a thin progress bar.
/// Performance: a refresh asked while the screen is hidden (another tab) is postponed until it is shown again.
class AsyncView<T> extends StatefulWidget {
  const AsyncView({super.key, required this.load, required this.builder, this.empty, this.skeleton});
  final Future<T> Function() load;
  final Widget Function(BuildContext, T data, Future<void> Function() reload) builder;
  final bool Function(T data)? empty;
  /// Placeholder shown on the first load (defaults to a list of grey cards).
  final Widget? skeleton;

  @override
  State<AsyncView<T>> createState() => AsyncViewState<T>();
}

class AsyncViewState<T> extends State<AsyncView<T>> {
  late Future<T> _future = _run();
  T? _last;
  bool _hasLast = false;
  bool _dirty = false;
  bool _visible = true;

  Future<T> _run() => widget.load().then((v) {
        Net.reportOnline();
        return v;
      });

  bool get _isVisible => TickerMode.valuesOf(context).enabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final v = _isVisible;
    if (v && !_visible && _dirty) {
      _dirty = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) reload();
      });
    }
    _visible = v;
  }

  Future<void> reload() async {
    if (!mounted) return;
    if (!_isVisible) {
      _dirty = true; // hidden tab: refresh when it is opened again
      return;
    }
    final f = _run();
    setState(() => _future = f);
    await f.catchError((_) => null as T);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snap) {
        final loading = snap.connectionState != ConnectionState.done;
        if (!loading && snap.hasData) {
          _last = snap.data;
          _hasLast = true;
        }
        if (loading && !_hasLast) return widget.skeleton ?? const SkeletonList();
        if (!loading && snap.hasError && !_hasLast) {
          final offline = isNetworkError(snap.error!);
          return EmptyState(
            icon: offline ? Icons.wifi_off_rounded : Icons.cloud_off,
            title: offline ? t('No internet connection') : t('Could not load data'),
            message: errorText(snap.error!),
            action: FilledButton.icon(onPressed: reload, icon: const Icon(Icons.refresh), label: Text(t('Try again'))),
          );
        }
        return Stack(children: [
          FadeSlideIn(
            child: RefreshIndicator(onRefresh: reload, child: widget.builder(context, _last as T, reload)),
          ),
          if (loading) const Positioned(left: 0, right: 0, top: 0, child: LinearProgressIndicator(minHeight: 2)),
          // a refresh failed but old data is still shown: say so, with a retry
          if (!loading && snap.hasError && _hasLast)
            PositionedDirectional(
              start: 12, end: 12, bottom: 12,
              child: Material(
                color: W2W.errorContainer,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 4),
                  child: Row(children: [
                    Icon(Icons.error_outline, color: W2W.error, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(errorText(snap.error!), style: TextStyle(color: W2W.onSurface, fontSize: 13))),
                    TextButton(onPressed: reload, child: Text(t('Try again'))),
                  ]),
                ),
              ),
            ),
        ]);
      },
    );
  }
}

/// Content fades and slides in a little the first time it appears (no flash of a blank screen).
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({super.key, required this.child, this.delay = 0});
  final Widget child;
  final int delay;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 320 + delay),
      curve: Curves.easeOutCubic,
      builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 12 * (1 - v)), child: c)),
      child: child,
    );
  }
}

/// Shrinks slightly while pressed – used on cards and tiles so taps feel responsive.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child});
  final Widget child;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => setState(() => _down = true),
        onPointerUp: (_) => setState(() => _down = false),
        onPointerCancel: (_) => setState(() => _down = false),
        child: AnimatedScale(scale: _down ? .97 : 1, duration: const Duration(milliseconds: 120), child: widget.child),
      );
}

/// Grey placeholder block with a moving shine (skeleton loading).
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.height = 14, this.width, this.radius = 8});
  final double height;
  final double? width;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = W2W.surfaceLow.withValues(alpha: W2W.dark ? .9 : .6);
    final shine = W2W.card;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          gradient: LinearGradient(
            begin: Alignment(-1 + 3 * _c.value - 1, 0),
            end: Alignment(-1 + 3 * _c.value, 0),
            colors: [base, shine, base],
          ),
        ),
      ),
    );
  }
}

/// Default first-load placeholder: a header, two stat boxes and a few cards – the shape of most screens.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.cards = 4, this.stats = true});
  final int cards;
  final bool stats;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: t('Loading…'),
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(W2W.page),
        children: [
          const Skeleton(height: 26, width: 180),
          const SizedBox(height: 8),
          const Skeleton(height: 12, width: 240),
          if (stats) ...[
            const SizedBox(height: 18),
            const Row(children: [Expanded(child: Skeleton(height: 92, radius: 16)), SizedBox(width: 12), Expanded(child: Skeleton(height: 92, radius: 16))]),
          ],
          for (var i = 0; i < cards; i++) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: W2W.card, borderRadius: BorderRadius.circular(W2W.radius), border: Border.all(color: W2W.line)),
              child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Skeleton(height: 40, width: 40, radius: 20), SizedBox(width: 12), Expanded(child: Skeleton(height: 16)), SizedBox(width: 40), Skeleton(height: 22, width: 70, radius: 11)]),
                SizedBox(height: 14),
                Skeleton(height: 12, width: 200),
                SizedBox(height: 8),
                Skeleton(height: 12, width: 140),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

/// Full-screen "nothing here" / error page: soft illustration circle, title, explanation and one action.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(32, 56, 32, 32),
      children: [EmptyHint(icon: icon, title: title, message: message, action: action, big: true)],
    );
  }
}

/// The same empty design, for use inside a list (no scrolling of its own).
class EmptyHint extends StatelessWidget {
  const EmptyHint({super.key, required this.icon, required this.title, this.message, this.action, this.big = false});
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final size = big ? 120.0 : 84.0;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: big ? 0 : 24),
      child: FadeSlideIn(
        child: Column(children: [
          Stack(alignment: Alignment.center, children: [
            Container(width: size, height: size, decoration: BoxDecoration(color: W2W.surfaceLow, shape: BoxShape.circle)),
            Container(
              width: size * .62,
              height: size * .62,
              decoration: BoxDecoration(color: W2W.card, shape: BoxShape.circle, border: Border.all(color: W2W.line)),
              child: Icon(icon, size: size * .32, color: W2W.primary),
            ),
            PositionedDirectional(top: size * .08, end: size * .1, child: Icon(Icons.auto_awesome, size: size * .16, color: W2W.tertiary)),
          ]),
          SizedBox(height: big ? 18 : 12),
          Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!, textAlign: TextAlign.center, style: TextStyle(color: W2W.onSurfaceVariant, height: 1.4)),
          ],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ]),
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.icon, required this.value, required this.label, this.badge, this.color});
  final IconData icon;
  final String value;
  final String label;
  final String? badge;
  final Color? color;
  Color get _c => color ?? W2W.primary;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(color: _c.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: _c, size: 20),
              ),
              Spacer(),
              if (badge != null) StatusChip(badge!, color: _c),
            ]),
            SizedBox(height: 12),
            Text(value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            Text(label, style: TextStyle(color: W2W.onSurfaceVariant, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.text, {super.key, this.color, this.icon});
  final String text;
  final IconData? icon;
  final Color? color;
  Color get _c => color ?? W2W.primary;

  factory StatusChip.forStatus(String? status) {
    final s = status ?? '';
    final c = switch (s) {
      'expired' || 'critical' || 'rejected' || 'failed' || 'cancelled' || 'unsafe' => W2W.error,
      'warning' || 'proposed' || 'suggested' || 'scheduled' || 'available' || 'pending' => W2W.tertiary,
      _ => W2W.primary,
    };
    return StatusChip(pretty(s), color: c);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: _c.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
      child: icon == null
          ? Text(text, style: TextStyle(color: _c, fontWeight: FontWeight.w700, fontSize: 12))
          : Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 14, color: _c),
              const SizedBox(width: 4),
              Text(text, style: TextStyle(color: _c, fontWeight: FontWeight.w700, fontSize: 12)),
            ]),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
      child: Row(children: [
        Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
        ?trailing,
      ]),
    );
  }
}

class CategoryIcon extends StatelessWidget {
  const CategoryIcon(this.category, {super.key});
  final String? category;

  static IconData iconFor(String? c) => switch (c) {
        'Bakery' => Icons.bakery_dining,
        'Dairy' => Icons.water_drop,
        'Fruits' => Icons.apple,
        'Meat' => Icons.set_meal,
        'Vegetables' => Icons.eco,
        'Prepared Food' => Icons.ramen_dining,
        _ => Icons.inventory_2,
      };

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      backgroundColor: W2W.surfaceLow,
      foregroundColor: W2W.primary,
      child: Icon(iconFor(category), size: 20),
    );
  }
}

/// Branch dropdown shown in the app bar of provider screens.
class BranchPicker extends StatelessWidget {
  const BranchPicker({super.key, required this.branches, required this.selected, required this.onChanged});
  final List<Map<String, dynamic>> branches;
  final int? selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<int>(
        value: selected,
        isExpanded: true,
        icon: Icon(Icons.expand_more),
        items: [
          for (final b in branches)
            DropdownMenuItem(
              value: b['branch_id'] as int,
              child: Text(b['name'] as String, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w600)),
            ),
        ],
        onChanged: (v) => v == null ? null : onChanged(v),
      ),
    );
  }
}

Future<bool> confirm(BuildContext context, String title, String message, {String? ok}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('Cancel'))),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(90, 44)),
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok ?? t('Confirm')),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// One field of an [inputSheet].
class SheetField {
  const SheetField(this.label, {this.initial = '', this.keyboard, this.suffix, this.icon, this.validator});
  final String label;
  final String initial;
  final TextInputType? keyboard;
  final String? suffix;
  final IconData? icon;
  /// Returns an error message, or null when the value is fine.
  final String? Function(String)? validator;
}

/// Quick edit in a bottom sheet instead of a new page or a dialog: title, fields with inline errors, one save button.
/// Returns the entered values, or null when closed.
Future<List<String>?> inputSheet(BuildContext context,
    {required String title, String? subtitle, required List<SheetField> fields, String? help, String? ok}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (c) => _InputSheet(title: title, subtitle: subtitle, fields: fields, help: help, ok: ok),
  );
}

class _InputSheet extends StatefulWidget {
  const _InputSheet({required this.title, this.subtitle, required this.fields, this.help, this.ok});
  final String title;
  final String? subtitle;
  final List<SheetField> fields;
  final String? help;
  final String? ok;

  @override
  State<_InputSheet> createState() => _InputSheetState();
}

class _InputSheetState extends State<_InputSheet> {
  late final _c = [for (final f in widget.fields) TextEditingController(text: f.initial)];
  final _errors = <int, String?>{};

  void _save() {
    setState(() {
      for (final (i, f) in widget.fields.indexed) {
        _errors[i] = f.validator?.call(_c[i].text.trim());
      }
    });
    if (_errors.values.any((e) => e != null)) {
      HapticFeedback.heavyImpact();
      return;
    }
    Navigator.pop(context, [for (final c in _c) c.text.trim()]);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.title, style: Theme.of(context).textTheme.headlineSmall),
        if (widget.subtitle != null) Text(widget.subtitle!, style: TextStyle(color: W2W.onSurfaceVariant)),
        const SizedBox(height: 16),
        for (final (i, f) in widget.fields.indexed) ...[
          TextField(
            controller: _c[i],
            autofocus: i == 0,
            keyboardType: f.keyboard,
            textInputAction: i == widget.fields.length - 1 ? TextInputAction.done : TextInputAction.next,
            onSubmitted: i == widget.fields.length - 1 ? (_) => _save() : null,
            decoration: InputDecoration(labelText: f.label, suffixText: f.suffix, prefixIcon: f.icon == null ? null : Icon(f.icon), errorText: _errors[i]),
          ),
          const SizedBox(height: 12),
        ],
        if (widget.help != null) ...[
          Text(widget.help!, style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant)),
          const SizedBox(height: 12),
        ],
        FilledButton.icon(onPressed: _save, icon: const Icon(Icons.check), label: Text(widget.ok ?? t('Save'))),
      ]),
    );
  }
}
