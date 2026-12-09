import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:tonecam/models/style_params.dart';
import 'package:tonecam/theme/tonecam_theme.dart';

class MoodSelector extends StatelessWidget {
  const MoodSelector({
    super.key,
    required this.mood,
    required this.onMoodChanged,
  });

  final ToneMood mood;
  final ValueChanged<ToneMood> onMoodChanged;

  void _stepMood(int delta) {
    const moods = ToneMood.values;
    final nextIndex = (mood.index + delta + moods.length) % moods.length;
    HapticFeedback.lightImpact();
    onMoodChanged(moods[nextIndex]);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0.0;
        if (velocity.abs() < 80) return;
        _stepMood(velocity < 0 ? 1 : -1);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _stepMood(-1),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  child: Icon(
                    Icons.chevron_left_rounded,
                    size: 18,
                    color: ToneCamTheme.textSecondary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: ToneCamTheme.surface.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.10),
                  ),
                ),
                child: Text(
                  mood.label,
                  style: const TextStyle(
                    color: ToneCamTheme.textPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _stepMood(1),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: ToneCamTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final item in ToneMood.values)
                GestureDetector(
                  onTap: () {
                    if (item != mood) {
                      HapticFeedback.lightImpact();
                      onMoodChanged(item);
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: item == mood ? 14 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: item == mood
                          ? ToneCamTheme.accent
                          : ToneCamTheme.textSecondary.withValues(alpha: 0.45),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
