import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import 'hte_shell.dart';
import 'hte_theme.dart';

class HteApp extends StatelessWidget {
  const HteApp({required this.backendConfigured, this.textScaler, super.key});

  final bool backendConfigured;
  final TextScaler? textScaler;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HTE Universe',
      debugShowCheckedModeBanner: false,
      theme: HteTheme.dark,
      builder: (context, child) {
        final content = child ?? const SizedBox.shrink();
        final scaler = textScaler;
        if (scaler == null) return content;
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: content,
        );
      },
      home: HteStartupGate(
        child: HteShell(backendConfigured: backendConfigured),
      ),
    );
  }
}

/// Displays one branded Flutter splash while the application shell and native
/// audio service initialise underneath it. The splash never delays shell startup.
class HteStartupGate extends StatefulWidget {
  const HteStartupGate({required this.child, super.key});

  final Widget child;

  @override
  State<HteStartupGate> createState() => _HteStartupGateState();
}

class _HteStartupGateState extends State<HteStartupGate> {
  static const MethodChannel _startupChannel = MethodChannel(
    'hte.universe/startup',
  );
  Timer? _finishTimer;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    unawaited(
      _startupChannel
          .invokeMethod<void>('startIntro')
          .catchError((Object _) {}),
    );
    _finishTimer = Timer(const Duration(seconds: 15), _finish);
  }

  void _finish() {
    if (!mounted || !_visible) return;
    setState(() => _visible = false);
    unawaited(
      _startupChannel.invokeMethod<void>('stopIntro').catchError((Object _) {}),
    );
  }

  @override
  void dispose() {
    _finishTimer?.cancel();
    unawaited(
      _startupChannel.invokeMethod<void>('stopIntro').catchError((Object _) {}),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_visible)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0, -0.12),
                    radius: 1.15,
                    colors: [Color(0xFF17191B), Color(0xFF050607)],
                  ),
                ),
                child: SafeArea(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SvgPicture.asset(
                        'assets/brand/high-tech-logo.svg',
                        height: 142,
                        fit: BoxFit.contain,
                        semanticsLabel: 'High-Tech Entertainment',
                      ),
                      const SizedBox(height: 22),
                      const Text(
                        'HTE UNIVERSE',
                        style: TextStyle(
                          color: Color(0xFFF5E7BF),
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 4.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'MUSIC. CREATIVITY. CONNECTION.',
                        style: TextStyle(
                          color: Color(0xFFBFC3C7),
                          fontSize: 10,
                          letterSpacing: 2.1,
                        ),
                      ),
                      const SizedBox(height: 38),
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: 1),
                        duration: const Duration(seconds: 15),
                        builder: (context, value, _) => SizedBox(
                          width: 176,
                          child: LinearProgressIndicator(
                            value: value,
                            minHeight: 3,
                            backgroundColor: const Color(0x33BFC3C7),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFFC5A45A),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
