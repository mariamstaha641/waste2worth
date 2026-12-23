import 'package:material_ui/material_ui.dart';
import '../../l10n.dart';
import '../../data/repo.dart';
import '../../data/ingredients.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// "Ask the Chef" chatbot: the user says what food they have, the bot suggests recipes
/// from the recipe knowledge base (database function suggest_recipes).
class ChefScreen extends StatefulWidget {
  const ChefScreen({super.key, this.canUseInventory = false, this.startWith});
  final bool canUseInventory;
  /// Food item name to ask about right away (from the inventory card).
  final String? startWith;

  @override
  State<ChefScreen> createState() => _ChefScreenState();
}

class _Msg {
  _Msg.user(this.text) : fromUser = true, recipes = const [], have = const [];
  _Msg.bot(this.text, {this.recipes = const [], this.have = const []}) : fromUser = false;
  final bool fromUser;
  final String text;
  final List<Json> recipes;
  final List<String> have;
}

class _ChefScreenState extends State<ChefScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _msgs = [];
  bool _busy = false;
  bool _quick = false;
  String? _tag;

  static const _tags = [('breakfast', 'Breakfast'), ('main-dish', 'Main dish'), ('desserts', 'Desserts'), ('vegetarian', 'Vegetarian')];

  @override
  void initState() {
    super.initState();
    _msgs.add(_Msg.bot(t("Hi! I'm your Waste2Worth chef Tell me what food you have and I'll suggest what you can cook with it, so nothing goes to waste.")));
    _msgs.add(_Msg.bot(t('Recipes with pork or alcohol are hidden, and you can filter by breakfast, main dish, desserts or vegetarian below.')));
    final start = widget.startWith;
    if (start != null) {
      final key = keywordForFoodItem(start);
      WidgetsBinding.instance.addPostFrameCallback((_) => _ask(tf('What can I cook with {item}?', {'item': start}), have: key == null ? null : [key]));
    }
  }

  String _label(String en) => isAr ? arabicLabel(en) : en;

  Future<void> _ask(String text, {List<String>? have}) async {
    final items = have ?? parseIngredients(text);
    final unknown = have == null ? unsupportedIn(text) : <String>[];
    setState(() {
      _msgs.add(_Msg.user(text));
      if (unknown.isNotEmpty) {
        _msgs.add(_Msg.bot(tf("I don't have recipes with {items} yet – my recipe book is international, so I'll suggest using the rest.", {'items': unknown.join('، ')})));
      }
      _busy = true;
    });
    _toBottom();
    if (items.isEmpty) {
      setState(() {
        if (unknown.isEmpty) _msgs.add(_Msg.bot(t("I didn't recognise any ingredients Try something like: eggs, tomatoes and cheese.")));
        _busy = false;
      });
      _toBottom();
      return;
    }
    try {
      final recipes = await Repo.suggestRecipes(items, maxMinutes: _quick ? 30 : null, tag: _tag);
      final list = items.map(_label).join('، ');
      setState(() {
        _msgs.add(recipes.isEmpty
            ? _Msg.bot(tf("I couldn't find a recipe with {items} Add one or two more ingredients.", {'items': list}))
            : _Msg.bot(tf('Here is what you can cook with {items}:', {'items': list}), recipes: recipes, have: items));
      });
    } catch (e) {
      setState(() => _msgs.add(_Msg.bot(errorText(e))));
    } finally {
      setState(() => _busy = false);
      _toBottom();
    }
  }

  Future<void> _useExpiring() async {
    try {
      final names = await Repo.expiringItemNames();
      final keys = names.map(keywordForFoodItem).whereType<String>().toSet().toList();
      if (keys.isEmpty) {
        setState(() => _msgs.add(_Msg.bot(t('Nothing is close to expiry'))));
        return;
      }
      await _ask(tf('Use what is expiring soon: {items}', {'items': keys.map(_label).join('، ')}), have: keys);
      setState(() => _msgs.add(_Msg.bot(t('Check the food is still good (smell, look, storage) before cooking. Expired food is never suggested.'))));
      _toBottom();
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    }
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      });

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty || _busy) return;
    _input.clear();
    _ask(text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          CircleAvatar(backgroundColor: W2W.surfaceLow, child: Icon(Icons.soup_kitchen_outlined, color: W2W.primary, size: 20)),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('Ask the Chef')),
            Text(t('Recipes from what you have'), style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant)),
          ]),
        ]),
      ),
      body: Column(children: [
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.all(12),
            itemCount: _msgs.length + (_busy ? 1 : 0),
            itemBuilder: (context, i) {
              if (i == _msgs.length) return const _Typing();
              final m = _msgs[i];
              // the avatar only on the first of several bot messages in a row
              final firstOfGroup = i == 0 || _msgs[i - 1].fromUser != m.fromUser;
              return Column(
                crossAxisAlignment: m.fromUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  _Bubble(text: m.text, fromUser: m.fromUser, showAvatar: firstOfGroup),
                  if (m.recipes.isNotEmpty)
                    SizedBox(
                      height: 236,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsetsDirectional.only(start: 40, top: 4, bottom: 8),
                        itemCount: m.recipes.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (_, k) => _RecipeCard(r: m.recipes[k], have: m.have, label: _label),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        const Divider(height: 1),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            if (widget.canUseInventory)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ActionChip(avatar: const Icon(Icons.timer_outlined, size: 18), label: Text(t('Use what is expiring')), onPressed: _busy ? null : _useExpiring),
              ),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: FilterChip(label: Text(t('Quick (≤ 30 min)')), selected: _quick, onSelected: (v) => setState(() => _quick = v)),
            ),
            for (final tg in _tags)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: FilterChip(label: Text(t(tg.$2)), selected: _tag == tg.$1, onSelected: (v) => setState(() => _tag = v ? tg.$1 : null)),
              ),
            for (final ex in [t('Eggs, tomatoes, cheese'), t('Chicken, rice, onion'), t('Bananas, milk')])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ActionChip(label: Text(ex), onPressed: _busy ? null : () => _ask(ex)),
              ),
          ]),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Container(
              padding: const EdgeInsetsDirectional.only(start: 16, end: 6),
              decoration: BoxDecoration(
                color: W2W.card,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: W2W.line),
                boxShadow: [BoxShadow(color: W2W.primary.withValues(alpha: .06), blurRadius: 12, offset: const Offset(0, 4))],
              ),
              child: Row(children: [
                Icon(Icons.restaurant_menu, color: W2W.onSurfaceVariant, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _input,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: t('e.g. I have eggs, potatoes and onion'),
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
                IconButton.filled(tooltip: t('Send'), onPressed: _busy ? null : _send, icon: const Icon(Icons.arrow_upward_rounded)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, required this.fromUser, this.showAvatar = true});
  final String text;
  final bool fromUser;
  final bool showAvatar;

  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(18), small = Radius.circular(4);
    final bubble = Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .75),
      decoration: BoxDecoration(
        color: fromUser ? W2W.primary : W2W.card,
        border: fromUser ? null : Border.all(color: W2W.line),
        borderRadius: BorderRadiusDirectional.only(
          topStart: fromUser ? r : (showAvatar ? small : r),
          topEnd: fromUser ? (showAvatar ? small : r) : r,
          bottomStart: r,
          bottomEnd: r,
        ),
      ),
      child: Text(text, style: TextStyle(color: fromUser ? W2W.onPrimary : W2W.onSurface, fontSize: 15, height: 1.4)),
    );
    if (fromUser) return bubble;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        width: 32,
        child: showAvatar
            ? CircleAvatar(radius: 14, backgroundColor: W2W.surfaceLow, child: Icon(Icons.soup_kitchen_outlined, size: 16, color: W2W.primary))
            : null,
      ),
      const SizedBox(width: 6),
      Flexible(child: bubble),
    ]);
  }
}

class _Typing extends StatefulWidget {
  const _Typing();

  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 38, top: 4, bottom: 4),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: W2W.card, border: Border.all(color: W2W.line), borderRadius: BorderRadius.circular(18)),
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, _) => Row(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < 3; i++)
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: W2W.primary.withValues(alpha: (((_c.value * 3 - i) % 3) < 1 ? 1.0 : .3)),
                    ),
                  ),
                const SizedBox(width: 8),
                Text(t('The chef is thinking…'), style: TextStyle(color: W2W.onSurfaceVariant, fontSize: 13)),
              ]),
            ),
          ),
        ),
      );
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({required this.r, required this.have, required this.label});
  final Json r;
  final List<String> have;
  final String Function(String) label;

  static const _bands = [Color(0xFF156A5C), Color(0xFF8E4E18), Color(0xFF2E7D6B), Color(0xFFB0642A), Color(0xFF3F6F63)];

  @override
  Widget build(BuildContext context) {
    final missing = List<String>.from(r['missing'] ?? const []);
    final pct = n(r['match_pct']);
    final band = _bands[(r['recipe_id'] as int? ?? 0) % _bands.length];
    return SizedBox(
      width: 230,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecipeScreen(id: r['recipe_id'] as int, have: have))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              height: 64,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(gradient: LinearGradient(colors: [band, band.withValues(alpha: .7)])),
              child: Row(children: [
                const Icon(Icons.restaurant, color: Colors.white, size: 26),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(12)),
                  child: Text(tf('{n}% you have', {'n': pct.round()}), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_title(r['name']), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, height: 1.25)),
                const SizedBox(height: 8),
                Row(children: [
                  Icon(Icons.schedule_rounded, size: 14, color: W2W.tertiary),
                  Text(' ${r['minutes']} ${t('min')}', style: TextStyle(fontSize: 12, color: W2W.tertiary, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 10),
                  if (r['rating_avg'] != null) ...[
                    Icon(Icons.star_rounded, size: 15, color: W2W.warning),
                    Text(' ${n(r['rating_avg']).toStringAsFixed(1)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ]),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(value: pct / 100, minHeight: 5, backgroundColor: W2W.surfaceLow, color: W2W.primary),
                ),
                const SizedBox(height: 6),
                Text(
                  missing.isEmpty ? t('You have everything you need') : tf('You still need: {items}', {'items': missing.take(3).join('، ')}),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: missing.isEmpty ? W2W.primary : W2W.onSurfaceVariant, fontWeight: missing.isEmpty ? FontWeight.w700 : FontWeight.w400),
                ),
              ]),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Row(children: [
                Text(t('View recipe'), style: TextStyle(color: W2W.primary, fontWeight: FontWeight.w700, fontSize: 13)),
                Icon(Icons.chevron_right, size: 18, color: W2W.primary),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

String _title(dynamic s) {
  final v = '${s ?? ''}'.trim();
  return v.split(' ').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');
}

/// Recipe details: ingredients (✓ have / ○ need) and numbered steps.
class RecipeScreen extends StatelessWidget {
  const RecipeScreen({super.key, required this.id, required this.have});
  final int id;
  final List<String> have;

  bool _has(String ing) => have.any((h) => RegExp('\\b${RegExp.escape(h)}(s|es)?\\b', caseSensitive: false).hasMatch(ing));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Recipe'))),
      body: AsyncView<Json?>(
        load: () => Repo.recipe(id),
        builder: (context, r, reload) {
          if (r == null) return EmptyState(icon: Icons.no_food, title: t('Recipe not found'));
          final ings = List<String>.from(r['ingredients'] ?? const []);
          // the Arabic version has the same ingredient order, so the "you have it" tick still matches
          final arabic = isAr && r['name_ar'] != null;
          final ingsAr = arabic ? List<String>.from(r['ingredients_ar'] ?? const []) : const <String>[];
          final steps = List<String>.from((arabic ? r['steps_ar'] : r['steps']) ?? const []);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(arabic ? '${r['name_ar']}' : _title(r['name']), style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              Wrap(spacing: 6, children: [
                StatusChip('${r['minutes']} ${t('min')}', color: W2W.tertiary, icon: Icons.schedule_rounded),
                if (r['rating_avg'] != null) StatusChip('${n(r['rating_avg']).toStringAsFixed(1)} (${r['rating_count']})', color: W2W.warning, icon: Icons.star_rounded),
              ]),
              if (!arabic && (r['description'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text('${r['description']}', style: TextStyle(color: W2W.onSurfaceVariant)),
              ],
              SectionTitle(t('Ingredients')),
              Card(
                child: Column(children: [
                  for (final (k, i) in ings.indexed)
                    ListTile(
                      dense: true,
                      leading: Icon(_has(i) ? Icons.check_circle : Icons.radio_button_unchecked, color: _has(i) ? W2W.primary : W2W.outline),
                      title: Text(arabic && k < ingsAr.length ? ingsAr[k] : i),
                    ),
                ]),
              ),
              SectionTitle(t('Steps')),
              for (final (k, s) in steps.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    CircleAvatar(radius: 13, backgroundColor: W2W.primary, child: Text('${k + 1}', style: TextStyle(color: W2W.onPrimary, fontSize: 12))),
                    const SizedBox(width: 10),
                    Expanded(child: Text(s.isEmpty || arabic ? s : s[0].toUpperCase() + s.substring(1))),
                  ]),
                ),
            ],
          );
        },
      ),
    );
  }
}
