import 'package:material_ui/material_ui.dart';
import 'package:tonecam/models/style_params.dart';
import 'package:tonecam/theme/tonecam_theme.dart';

class GrainMiniSlider extends StatelessWidget {
  const GrainMiniSlider({
    super.key,
    required this.styleNotifier,
    required this.onChangeEnd,
  });

  final ValueNotifier<StyleParams> styleNotifier;
  final VoidCallback onChangeEnd;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<StyleParams>(
      valueListenable: styleNotifier,
      builder: (context, params, _) {
        return Container(
          height: 40,
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: ToneCamTheme.surface.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.10),
            ),
          ),
          child: Row(
            children: [
              const Text('GRAIN', style: ToneCamTheme.labelStyle),
              const SizedBox(width: 8),
              SizedBox(
                width: 28,
                child: Text(
                  '${params.grain.round()}',
                  style: ToneCamTheme.tabularNumberStyle.copyWith(
                    color: params.grain.round() > 0
                        ? ToneCamTheme.accent
                        : ToneCamTheme.textSecondary,
                  ),
                ),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 4,
                    activeTrackColor: ToneCamTheme.accent,
                    inactiveTrackColor: Colors.white.withValues(alpha: 0.16),
                    thumbColor: Colors.white,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 7,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 14,
                    ),
                  ),
                  child: Slider(
                    value: params.grain.clamp(0.0, 100.0),
                    min: 0.0,
                    max: 100.0,
                    onChanged: (value) {
                      styleNotifier.value =
                          styleNotifier.value.copyWith(grain: value);
                    },
                    onChangeEnd: (_) => onChangeEnd(),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
