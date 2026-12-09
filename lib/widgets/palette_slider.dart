import 'package:material_ui/material_ui.dart';
import 'package:tonecam/models/style_params.dart';
import 'package:tonecam/theme/tonecam_theme.dart';

class PaletteSlider extends StatelessWidget {
  const PaletteSlider({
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
        return SizedBox(
          width: 156,
          height: 28,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: 8,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: LinearGradient(
                    colors: [
                      ToneCamTheme.surface,
                      ToneCamTheme.accent.withValues(alpha: 0.85),
                    ],
                  ),
                ),
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 8,
                  activeTrackColor: Colors.transparent,
                  inactiveTrackColor: Colors.transparent,
                  thumbColor: Colors.white,
                  overlayColor: ToneCamTheme.accent.withValues(alpha: 0.16),
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 8,
                    elevation: 2,
                  ),
                  trackShape: const RectangularSliderTrackShape(),
                ),
                child: Slider(
                  value: params.palette.clamp(0.0, 100.0),
                  min: 0.0,
                  max: 100.0,
                  onChanged: (value) {
                    styleNotifier.value =
                        styleNotifier.value.copyWith(palette: value);
                  },
                  onChangeEnd: (_) => onChangeEnd(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
