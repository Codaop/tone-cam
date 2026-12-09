import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:tonecam/models/style_params.dart';
import 'package:tonecam/theme/tonecam_theme.dart';

class MiniToneColorPad extends StatelessWidget {
  const MiniToneColorPad({
    super.key,
    required this.styleNotifier,
    required this.onTap,
  });

  final ValueNotifier<StyleParams> styleNotifier;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ValueListenableBuilder<StyleParams>(
        valueListenable: styleNotifier,
        builder: (context, params, _) {
          final normX = (params.color / 100.0).clamp(-1.0, 1.0);
          final normY = (-params.tone / 100.0).clamp(-1.0, 1.0);
          final isOffCenter = params.tone.round() != 0 || params.color.round() != 0;

          return Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isOffCenter
                    ? ToneCamTheme.accent.withValues(alpha: 0.85)
                    : Colors.white.withValues(alpha: 0.25),
                width: 1.2,
              ),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF4B4E56),
                  Color(0xFF2B2D33),
                  Color(0xFF141218),
                ],
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(11),
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Colors.white.withValues(alpha: 0.08),
                          ToneCamTheme.accent.withValues(alpha: 0.16),
                        ],
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment(normX * 0.72, normY * 0.72),
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isOffCenter ? ToneCamTheme.accent : Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.45),
                          blurRadius: 3,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class ToneColorPad extends StatefulWidget {
  const ToneColorPad({
    super.key,
    required this.styleNotifier,
    required this.onChangeEnd,
    required this.onCollapse,
  });

  final ValueNotifier<StyleParams> styleNotifier;
  final VoidCallback onChangeEnd;
  final VoidCallback onCollapse;

  @override
  State<ToneColorPad> createState() => _ToneColorPadState();
}

class _ToneColorPadState extends State<ToneColorPad> {
  static const double _padSize = 132.0;
  static const double _innerPadding = 12.0;
  static const double _snapThreshold = 3.5;

  bool _wasToneZero = true;
  bool _wasColorZero = true;

  @override
  void initState() {
    super.initState();
    final p = widget.styleNotifier.value;
    _wasToneZero = p.tone.round() == 0;
    _wasColorZero = p.color.round() == 0;
  }

  void _updateFromLocalPosition(Offset localPos) {
    final activeSpan = _padSize - (_innerPadding * 2);
    final nx = ((localPos.dx - _innerPadding) / activeSpan).clamp(0.0, 1.0);
    final ny = ((localPos.dy - _innerPadding) / activeSpan).clamp(0.0, 1.0);

    // Sumbu gaya iPhone Photographic Styles: X+ = rich, Y+ (atas) = airy.
    var nextColor = (nx * 200.0) - 100.0;
    var nextTone = 100.0 - (ny * 200.0);

    final isColorZero = nextColor.abs() < _snapThreshold;
    final isToneZero = nextTone.abs() < _snapThreshold;

    if (isColorZero) {
      nextColor = 0.0;
      if (!_wasColorZero) {
        HapticFeedback.selectionClick();
      }
    }
    if (isToneZero) {
      nextTone = 0.0;
      if (!_wasToneZero) {
        HapticFeedback.selectionClick();
      }
    }

    _wasColorZero = isColorZero;
    _wasToneZero = isToneZero;

    widget.styleNotifier.value = widget.styleNotifier.value.copyWith(
      tone: nextTone,
      color: nextColor,
    );
  }

  void _handleDoubleTap() {
    HapticFeedback.selectionClick();
    _wasToneZero = true;
    _wasColorZero = true;
    widget.styleNotifier.value = widget.styleNotifier.value.resetToneColor();
    widget.onChangeEnd();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanStart: (details) => _updateFromLocalPosition(details.localPosition),
      onPanUpdate: (details) => _updateFromLocalPosition(details.localPosition),
      onPanEnd: (_) => widget.onChangeEnd(),
      onPanCancel: widget.onChangeEnd,
      onDoubleTap: _handleDoubleTap,
      child: Container(
        width: _padSize,
        height: _padSize,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.22),
            width: 1.2,
          ),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF4E525C),
              Color(0xFF282A30),
              Color(0xFF101014),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.55),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(17),
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.06),
                      Colors.transparent,
                      ToneCamTheme.accent.withValues(alpha: 0.18),
                    ],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: CustomPaint(painter: _DotMatrixPainter()),
            ),
            ValueListenableBuilder<StyleParams>(
              valueListenable: widget.styleNotifier,
              builder: (context, params, _) {
                final activeSpan = _padSize - (_innerPadding * 2);
                final dx = _innerPadding +
                    ((params.color + 100.0) / 200.0).clamp(0.0, 1.0) * activeSpan;
                final dy = _innerPadding +
                    ((100.0 - params.tone) / 200.0).clamp(0.0, 1.0) * activeSpan;
                final isOffCenter =
                    params.tone.round() != 0 || params.color.round() != 0;

                return Positioned(
                  left: dx - 9,
                  top: dy - 9,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(
                        color: isOffCenter
                            ? ToneCamTheme.accent
                            : Colors.black.withValues(alpha: 0.4),
                        width: isOffCenter ? 2.2 : 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.5),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            Positioned(
              top: 4,
              right: 4,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onCollapse,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withValues(alpha: 0.45),
                  ),
                  child: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: Colors.white70,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DotMatrixPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const int count = 9;
    const double pad = 12.0;
    final double step = (size.width - pad * 2) / (count - 1);

    final axisPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..strokeWidth = 0.8;
    final center = size.width / 2.0;
    canvas.drawLine(Offset(center, pad), Offset(center, size.height - pad), axisPaint);
    canvas.drawLine(Offset(pad, center), Offset(size.width - pad, center), axisPaint);

    final dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.30);
    for (var row = 0; row < count; row++) {
      for (var col = 0; col < count; col++) {
        final x = pad + col * step;
        final y = pad + row * step;
        canvas.drawCircle(Offset(x, y), 1.1, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotMatrixPainter oldDelegate) => false;
}
