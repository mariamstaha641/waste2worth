import 'package:material_ui/material_ui.dart';
import '../l10n.dart';
import '../theme.dart';

/// Green brand header used by login, register and forgot password, so all entry screens look the same.
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key, required this.title, required this.subtitle, this.showBack = false, this.step});
  final String title;
  final String subtitle;
  final bool showBack;
  final Widget? step;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 8, 20, 28),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: W2W.brandGradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (showBack)
            IconButton(tooltip: MaterialLocalizations.of(context).backButtonTooltip, onPressed: () => Navigator.maybePop(context), icon: const BackButtonIcon(), color: Colors.white)
          else
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: Image.asset('assets/logo_mark.png', height: 30),
            ),
          const SizedBox(width: 10),
          const Text('Waste2Worth', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
          const Spacer(),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: () => setLanguage(isAr ? 'en' : 'ar'),
            icon: const Icon(Icons.translate, size: 18),
            label: Text(isAr ? 'English' : 'العربية'),
          ),
        ]),
        const SizedBox(height: 22),
        Text(title, style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 14)),
        if (step != null) ...[const SizedBox(height: 16), step!],
      ]),
    );
  }
}

/// Three small facts under the login form – the app's promise in one line each.
class ValueStrip extends StatelessWidget {
  const ValueStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final items = [(Icons.inventory_2_outlined, t('Track stock')), (Icons.auto_awesome, t('AI forecasts')), (Icons.volunteer_activism_outlined, t('Donate surplus'))];
    return Row(children: [
      for (final i in items)
        Expanded(
          child: Column(children: [
            CircleAvatar(radius: 20, backgroundColor: W2W.surfaceLow, child: Icon(i.$1, size: 20, color: W2W.primary)),
            const SizedBox(height: 6),
            Text(i.$2, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: W2W.onSurfaceVariant, fontWeight: FontWeight.w600)),
          ]),
        ),
    ]);
  }
}
