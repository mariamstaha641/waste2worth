import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';
import '../l10n.dart';
import '../data/repo.dart';

/// Connection state for the whole app. It goes offline when the device loses the network
/// or a request fails with a network error, and back online when the network returns or a request works.
class Net {
  static final online = ValueNotifier<bool>(true);

  static void reportOffline() => online.value = false;
  static void reportOnline() {
    if (!online.value) {
      online.value = true;
      Repo.changed(); // refresh what is on screen with fresh data
    }
  }
}

/// Wraps every screen: shows a banner at the top while offline, and a short "back online" message after.
class AppFrame extends StatefulWidget {
  const AppFrame({super.key, required this.child});
  final Widget child;

  @override
  State<AppFrame> createState() => _AppFrameState();
}

class _AppFrameState extends State<AppFrame> {
  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _showBack = false;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    try {
      Connectivity().checkConnectivity().then(_apply).catchError((_) {});
      _sub = Connectivity().onConnectivityChanged.listen(_apply, onError: (_) {});
    } catch (_) {}
    Net.online.addListener(_changed);
  }

  void _apply(List<ConnectivityResult> r) {
    if (r.isEmpty || r.every((x) => x == ConnectivityResult.none)) {
      Net.reportOffline();
    } else {
      Net.reportOnline();
    }
  }

  bool _was = true;
  void _changed() {
    final now = Net.online.value;
    if (now && !_was) {
      setState(() => _showBack = true);
      _hide?.cancel();
      _hide = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _showBack = false);
      });
    } else {
      setState(() {});
    }
    _was = now;
  }

  @override
  void dispose() {
    _sub?.cancel();
    _hide?.cancel();
    Net.online.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final offline = !Net.online.value;
    final show = offline || _showBack;
    final top = MediaQuery.of(context).padding.top;
    return Stack(children: [
      widget.child,
      AnimatedPositioned(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        left: 0,
        right: 0,
        top: show ? 0 : -(top + 60),
        child: Semantics(
          liveRegion: true,
          child: Material(
            color: offline ? const Color(0xFF3B3F3E) : const Color(0xFF156A5C),
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, top + 8, 16, 10),
              child: Row(children: [
                Icon(offline ? Icons.cloud_off_rounded : Icons.cloud_done_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    offline ? t("You're offline – showing the last saved data. Changes need a connection.") : t('Back online – data refreshed'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
                if (offline)
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(48, 40)),
                    onPressed: () async {
                      try {
                        await db.from('food_category').select('category_id').limit(1);
                        Net.reportOnline();
                      } catch (_) {}
                    },
                    child: Text(t('Retry')),
                  ),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}
