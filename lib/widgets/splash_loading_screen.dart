import 'dart:async' show Timer;
import 'package:material_ui/material_ui.dart';
import 'package:tonecam/theme/tonecam_theme.dart';

class SplashGate extends StatefulWidget {
  const SplashGate({
    super.key,
    required this.child,
    this.holdDuration = const Duration(milliseconds: 750),
  });

  final Widget child;
  final Duration holdDuration;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  Timer? _timer;
  bool _fadingOut = false;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.holdDuration, () {
      if (mounted) {
        setState(() => _fadingOut = true);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (!_dismissed)
          Positioned.fill(
            child: IgnorePointer(
              ignoring: _fadingOut,
              child: AnimatedOpacity(
                opacity: _fadingOut ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOut,
                onEnd: () {
                  if (mounted && _fadingOut) {
                    setState(() => _dismissed = true);
                  }
                },
                child: ColoredBox(
                  color: ToneCamTheme.background,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 132,
                          height: 132,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.white.withValues(alpha: 0.08),
                                blurRadius: 28,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(28),
                            child: Image.asset(
                              'assets/images/tonecam_brand.webp',
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'ToneCam',
                          style: TextStyle(
                            color: ToneCamTheme.textPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 2.6,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: SizedBox(
                            width: 112,
                            child: LinearProgressIndicator(
                              minHeight: 2.0,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.12),
                              color: ToneCamTheme.accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
