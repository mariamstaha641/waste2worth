import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Food safety checklist done by the driver at pickup (FR 6).
/// Every item must be ticked and the temperature must be safe, otherwise the check is saved as "failed"
/// and the database refuses the pickup (trigger trg_require_safety_check).
class SafetyCheckScreen extends StatefulWidget {
  const SafetyCheckScreen({super.key, required this.deliveryId, required this.categories});
  final int deliveryId;
  final Set<String> categories;

  @override
  State<SafetyCheckScreen> createState() => _SafetyCheckScreenState();
}

class _SafetyCheckScreenState extends State<SafetyCheckScreen> {
  final _temp = TextEditingController();
  String _packaging = 'good';
  String _food = 'fresh';
  final Set<int> _ticked = {};
  bool _busy = false;

  /// Hot or room-temperature food (bakery, prepared meals) is checked differently from chilled food.
  bool get _chilled => widget.categories.any((c) => ['Dairy', 'Meat', 'Vegetables', 'Fruits'].contains(c)) || widget.categories.isEmpty;

  List<(IconData, String)> get _items => [
        (Icons.event_available_outlined, t('Every item is within its expiry date')),
        (Icons.inventory_2_outlined, t('Containers are closed and labelled')),
        (Icons.visibility_outlined, t('No bad smell, mould or change in colour')),
        (Icons.ac_unit, _chilled ? t('Chilled food was kept in the fridge (0–5 °C)') : t('Hot food is above 60 °C or cooled safely')),
        (Icons.local_shipping_outlined, t('The vehicle box is clean and ready')),
        (Icons.clean_hands_outlined, t('I washed my hands / I am wearing gloves')),
      ];

  num? get _tempValue => num.tryParse(_temp.text.replaceAll(',', '.'));

  /// Live result with the reasons, so the driver knows exactly what is wrong before saving.
  List<String> get _problems {
    final p = <String>[];
    final tv = _tempValue;
    if (tv == null) {
      p.add(t('Enter the temperature'));
    } else if (_chilled && tv > 8) {
      p.add(tf('Too warm: {t} °C (chilled food must be 8 °C or less)', {'t': fmt(tv)}));
    } else if (tv > 100 || tv < -30) {
      p.add(t('The temperature is not realistic'));
    }
    if (_packaging == 'damaged') p.add(t('Packaging is damaged'));
    if (_food == 'unsafe') p.add(t('Food looks unsafe'));
    final missing = _items.length - _ticked.length;
    if (missing > 0) p.add(tf('{n} checklist items not ticked', {'n': missing}));
    return p;
  }

  Future<void> _save() async {
    final tv = _tempValue;
    if (tv == null || tv > 100 || tv < -30) return toast(context, t('Enter a valid temperature'), error: true);
    final passed = _problems.isEmpty;
    if (!passed) {
      final ok = await confirm(context, t('Save as failed?'),
          t('The food did not pass. It will be recorded as failed and must not be picked up.'), ok: t('Save as failed'));
      if (!ok) return;
    }
    setState(() => _busy = true);
    try {
      await Repo.addSafetyCheck({
        'delivery_id': widget.deliveryId,
        'temperature_c': tv,
        'packaging_condition': _packaging,
        'food_condition': _food,
        'compliance_status': passed ? 'passed' : 'failed',
      });
      if (mounted) Navigator.pop(context, passed);
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final problems = _problems;
    final ok = problems.isEmpty;
    final tv = _tempValue;
    final tempColor = tv == null ? W2W.onSurfaceVariant : (_chilled ? (tv <= 5 ? W2W.primary : (tv <= 8 ? W2W.tertiary : W2W.error)) : W2W.primary);
    return Scaffold(
      appBar: AppBar(title: Text(t('Food safety check'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          Text(t('Check the food before loading it. All items must be OK to pick up.'), style: TextStyle(color: W2W.onSurfaceVariant)),
          const SizedBox(height: 16),
          // 1. temperature
          _title('1', t('Temperature')),
          TextField(
            controller: _temp,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: tempColor),
            decoration: InputDecoration(
              hintText: _chilled ? '4' : '22',
              suffixText: '°C',
              prefixIcon: Icon(Icons.thermostat, color: tempColor),
              helperText: _chilled ? t('Chilled: 0–5 °C is good, up to 8 °C is acceptable') : t('Bakery / room-temperature food'),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 18),
          // 2. packaging + food
          _title('2', t('Condition')),
          Text(t('Packaging'), style: TextStyle(fontSize: 13, color: W2W.onSurfaceVariant)),
          const SizedBox(height: 6),
          _choices(['good', 'acceptable', 'damaged'], _packaging, (v) => setState(() => _packaging = v)),
          const SizedBox(height: 12),
          Text(t('Food condition'), style: TextStyle(fontSize: 13, color: W2W.onSurfaceVariant)),
          const SizedBox(height: 6),
          _choices(['fresh', 'acceptable', 'unsafe'], _food, (v) => setState(() => _food = v)),
          const SizedBox(height: 18),
          // 3. checklist
          _title('3', tf('Checklist ({a}/{b})', {'a': _ticked.length, 'b': _items.length})),
          Card(
            child: Column(children: [
              for (final (i, it) in _items.indexed)
                CheckboxListTile(
                  value: _ticked.contains(i),
                  onChanged: (v) => setState(() => v == true ? _ticked.add(i) : _ticked.remove(i)),
                  secondary: Icon(it.$1, color: _ticked.contains(i) ? W2W.primary : W2W.onSurfaceVariant),
                  title: Text(it.$2, style: const TextStyle(fontSize: 14)),
                  controlAffinity: ListTileControlAffinity.trailing,
                ),
            ]),
          ),
          TextButton(
            onPressed: () => setState(() => _ticked.length == _items.length ? _ticked.clear() : _ticked.addAll(List.generate(_items.length, (i) => i))),
            child: Text(_ticked.length == _items.length ? t('Untick all') : t('Tick all')),
          ),
        ],
      ),
      bottomSheet: Container(
        color: W2W.card,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: ok ? W2W.surfaceLow : W2W.errorContainer, borderRadius: BorderRadius.circular(12)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(ok ? Icons.verified_outlined : Icons.report_gmailerrorred, color: ok ? W2W.primary : W2W.error),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(ok ? t('Safe to pick up') : problems.join('\n'),
                      style: TextStyle(fontWeight: FontWeight.w600, color: ok ? W2W.primary : W2W.error, fontSize: 13)),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              style: ok ? null : FilledButton.styleFrom(backgroundColor: W2W.error),
              onPressed: _busy ? null : _save,
              icon: Icon(ok ? Icons.check : Icons.close),
              label: Text(ok ? t('Save – passed') : t('Save – failed')),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _title(String n, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          CircleAvatar(radius: 12, backgroundColor: W2W.primary, child: Text(n, style: TextStyle(color: W2W.onPrimary, fontSize: 12, fontWeight: FontWeight.w700))),
          const SizedBox(width: 8),
          Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _choices(List<String> values, String selected, ValueChanged<String> onSelect) => SegmentedButton<String>(
        showSelectedIcon: false,
        segments: [
          for (final v in values)
            ButtonSegment(
              value: v,
              label: Text(pretty(v)),
              icon: Icon(v == values.last ? Icons.warning_amber_rounded : (v == values.first ? Icons.check_circle_outline : Icons.remove_circle_outline), size: 18),
            ),
        ],
        selected: {selected},
        style: SegmentedButton.styleFrom(selectedBackgroundColor: selected == values.last ? W2W.errorContainer : W2W.secondaryContainer),
        onSelectionChanged: (s) => onSelect(s.first),
      );
}
