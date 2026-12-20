import 'dart:ui' show ImageFilter;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'catalog.dart';
import 'dock.dart';
import 'hermes.dart';
import 'pet.dart';
import 'scene.dart';
part 'controls.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  runApp(const Pacai());
}

const _port = MethodChannel('pacai');
typedef Values = Map<String, dynamic>;

Future<Values> dispatch(String action, [Values values = const {}]) async {
  final data = await _port.invokeMapMethod<String, dynamic>('dispatch', {
    'action': action,
    ...values,
  });
  return data ?? {};
}

class Pacai extends StatelessWidget {
  final Widget? content;
  const Pacai({super.key, this.content});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Color>(
    valueListenable: accent,
    builder: (context, color, _) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: '小趴菜',
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: ink,
        colorScheme: ColorScheme.fromSeed(
          seedColor: color,
          primary: color,
          brightness: Brightness.dark,
          surface: panel,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white.withValues(alpha: .06),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      home: _Shell(content),
    ),
  );
}

class _Shell extends StatefulWidget {
  final Widget? content;
  const _Shell(this.content);
  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> with SingleTickerProviderStateMixin {
  int page = 0, direction = 1;
  bool hidden = false,
      side = false,
      studio = false,
      conserve = false,
      legacy = false,
      editing = false;
  Values prefs = {};
  late final AnimationController entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 235),
    value: 1,
  );
  bool get motion =>
      prefs['motion'] != false &&
      !conserve &&
      !MediaQuery.disableAnimationsOf(context);
  bool get haptics => prefs['haptics'] != false;
  double get diameter =>
      (prefs['petSize'] as num? ?? 66).toDouble().clamp(44, 94);
  int get skin => (prefs['skin'] as int? ?? 0).clamp(0, 2);
  String get name => prefs['petName'] as String? ?? '小趴菜';
  @override
  void initState() {
    super.initState();
    _port.setMethodCallHandler((call) async {
      if (!mounted) return;
      if (call.method == 'conserve')
        setState(() => conserve = call.arguments == true);
      if (call.method == 'state')
        accept(Map<String, dynamic>.from(call.arguments));
    });
    load();
  }

  Future<void> load() async {
    final state = await dispatch('load');
    if (mounted) accept(state);
  }

  void applyPreferences(Values result) => setState(() => prefs = result);

  void accept(Values state) {
    final next = nativeRooms.indexOf(state['room']);
    if (next < 0) return;
    if (next != page) {
      direction = next > page ? 1 : -1;
      if (motion) {
        entrance.forward(from: 0);
      } else {
        entrance.value = 1;
      }
    }
    setState(() {
      page = next;
      hidden = state['hidden'] == true;
      side = state['side'] == true;
      studio = state['studio'] == true;
      legacy = state['legacy'] == true;
      if (state['prefs'] is Map && !editing)
        prefs = Map<String, dynamic>.from(state['prefs']);
    });
    accent.value = Color(prefs['accent'] as int? ?? 0xffd8fc88);
    if (state['command'] == 'settings') settings();
  }

  @override
  void dispose() {
    _port.setMethodCallHandler(null);
    entrance.dispose();
    super.dispose();
  }

  Future<void> select(int index) async {
    if (hidden || editing) return;
    if (index != page && haptics) HapticFeedback.selectionClick();
    await dispatch('select', {'room': nativeRooms[index]});
    // Only the committed native selection can move the page.
  }

  Future<void> open(String route) => dispatch('open', {'route': route});
  Widget glass(Widget child, {double radius = 30}) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: BackdropFilter(
      enabled: !conserve,
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0x38ffffff), width: .75),
          borderRadius: BorderRadius.circular(radius),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: conserve
                ? const [Color(0xff292c30), Color(0xff15171a)]
                : const [Color(0xb337393b), Color(0xaa141719)],
          ),
        ),
        child: child,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    final keys = MediaQuery.viewInsetsOf(context).bottom > 0;
    final show = !(hidden || keys || side);
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: entrance,
            child:
                widget.content ??
                UiKitView(
                  key: const ValueKey('nanoMuse'),
                  viewType: 'pacai/content',
                  gestureRecognizers: {
                    Factory<EagerGestureRecognizer>(EagerGestureRecognizer.new),
                  },
                  onPlatformViewCreated: (_) => load(),
                ),
            builder: (_, child) => Transform.translate(
              key: const ValueKey('room-motion'),
              offset: Offset(
                22 *
                    direction *
                    (1 - Curves.easeOutCubic.transform(entrance.value)),
                0,
              ),
              child: child,
            ),
          ),
          if (show)
            Positioned(
              top: MediaQuery.viewPaddingOf(context).top + 4,
              left: 0,
              right: 0,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (prefs['showPet'] != false)
                      if (studio)
                        SizedBox(height: diameter)
                      else
                        Sprout(
                          size: diameter,
                          skin: skin,
                          motion: motion,
                          haptics: haptics,
                          onPlay: () {},
                          onHold: () => dispatch('agent'),
                        ),
                    GestureDetector(
                      onTap: settings,
                      onLongPress: () => dispatch('agent'),
                      child: glass(
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          constraints: BoxConstraints(
                            maxWidth: (MediaQuery.sizeOf(context).width - 205)
                                .clamp(80, 220),
                          ),
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: style(15, Colors.white, FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (!hidden && !keys)
            Positioned(
              bottom: bottom + 2,
              left: 0,
              right: 0,
              child: Center(
                child: SizedBox(
                  width: (MediaQuery.sizeOf(context).width - 36).clamp(0, 430),
                  child: glass(PacaiDock(page, motion, false, select)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
