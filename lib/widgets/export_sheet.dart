import 'package:material_ui/material_ui.dart';
import 'package:tonecam/models/export_options.dart';
import 'package:tonecam/services/social_share_service.dart';
import 'package:tonecam/theme/tonecam_theme.dart';

class ExportSheet extends StatefulWidget {
  const ExportSheet({
    super.key,
    required this.sourceWidth,
    required this.sourceHeight,
    required this.initialOptions,
    required this.onExport,
    this.onShareSocial,
  });

  final int sourceWidth;
  final int sourceHeight;
  final ExportOptions initialOptions;
  final Future<void> Function(ExportOptions options) onExport;
  final Future<void> Function(ExportOptions options, SocialPlatform platform)?
      onShareSocial;

  @override
  State<ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<ExportSheet> {
  late ExportOptions _options;
  bool _isExporting = false;
  SocialPlatform? _sharingPlatform;

  @override
  void initState() {
    super.initState();
    _options = widget.initialOptions;
  }

  bool get _isBusy => _isExporting || _sharingPlatform != null;

  Future<void> _handleExport() async {
    if (_isBusy) return;
    setState(() => _isExporting = true);
    try {
      await widget.onExport(_options);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  Future<void> _handleShareSocial(SocialPlatform platform) async {
    final handler = widget.onShareSocial;
    if (handler == null || _isBusy) return;
    setState(() => _sharingPlatform = platform);
    try {
      await handler(_options, platform);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _sharingPlatform = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final layout = _options.computeLayout(widget.sourceWidth, widget.sourceHeight);
    final showSocialButtons =
        _options.resolutionMode == ExportResolutionMode.socialSharp &&
            widget.onShareSocial != null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Ekspor Foto',
                  style: TextStyle(
                    color: ToneCamTheme.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${layout.outputWidth} × ${layout.outputHeight} px',
                    style: ToneCamTheme.tabularNumberStyle.copyWith(
                      fontSize: 11,
                      color: ToneCamTheme.accent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('KUALITAS & RESOLUSI', style: ToneCamTheme.labelStyle),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final mode in ExportResolutionMode.values)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: mode == ExportResolutionMode.socialSharp ? 6 : 0,
                        left:
                            mode == ExportResolutionMode.fullResolution ? 6 : 0,
                      ),
                      child: _OptionCard(
                        selected: _options.resolutionMode == mode,
                        title: mode.title,
                        subtitle: mode.subtitle,
                        onTap: _isBusy
                            ? null
                            : () => setState(() {
                                  _options =
                                      _options.copyWith(resolutionMode: mode);
                                }),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('FRAMING RASIO', style: ToneCamTheme.labelStyle),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final ratio in ExportAspectRatio.values)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: _ChoicePill(
                        selected: _options.aspectRatio == ratio,
                        label: ratio.label,
                        onTap: _isBusy
                            ? null
                            : () => setState(() {
                                  _options =
                                      _options.copyWith(aspectRatio: ratio);
                                }),
                      ),
                    ),
                  ),
              ],
            ),
            if (_options.aspectRatio != ExportAspectRatio.original) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  for (final fitMode in ExportFitMode.values)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: _ChoicePill(
                          selected: _options.fitMode == fitMode,
                          label: fitMode.label,
                          onTap: _isBusy
                              ? null
                              : () => setState(() {
                                    _options =
                                        _options.copyWith(fitMode: fitMode);
                                  }),
                        ),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: ToneCamTheme.background.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bingkai Putih Minimalis',
                        style: TextStyle(
                          color: ToneCamTheme.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Margin putih bersih ~6% di tepi foto',
                        style: TextStyle(
                          color: ToneCamTheme.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  Switch(
                    value: _options.whiteBorder,
                    thumbColor: WidgetStateProperty.resolveWith((states) {
                      return states.contains(WidgetState.selected)
                          ? ToneCamTheme.background
                          : Colors.white;
                    }),
                    trackColor: WidgetStateProperty.resolveWith((states) {
                      return states.contains(WidgetState.selected)
                          ? ToneCamTheme.accent
                          : Colors.white.withValues(alpha: 0.18);
                    }),
                    onChanged: _isBusy
                        ? null
                        : (val) => setState(() {
                              _options = _options.copyWith(whiteBorder: val);
                            }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: ToneCamTheme.background.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Watermark Minimalis',
                        style: TextStyle(
                          color: ToneCamTheme.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Stempel halus ala BeReal / Locket',
                        style: TextStyle(
                          color: ToneCamTheme.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  Switch(
                    value: _options.watermark,
                    thumbColor: WidgetStateProperty.resolveWith((states) {
                      return states.contains(WidgetState.selected)
                          ? ToneCamTheme.background
                          : Colors.white;
                    }),
                    trackColor: WidgetStateProperty.resolveWith((states) {
                      return states.contains(WidgetState.selected)
                          ? ToneCamTheme.accent
                          : Colors.white.withValues(alpha: 0.18);
                    }),
                    onChanged: _isBusy
                        ? null
                        : (val) => setState(() {
                              _options = _options.copyWith(watermark: val);
                            }),
                  ),
                ],
              ),
            ),
            if (showSocialButtons) ...[
              const SizedBox(height: 16),
              const Text(
                'BAGIKAN LANGSUNG KE SOSMED',
                style: ToneCamTheme.labelStyle,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _SocialShareButton(
                    platform: SocialPlatform.instagram,
                    icon: Icons.camera_alt_outlined,
                    isLoading: _sharingPlatform == SocialPlatform.instagram,
                    onTap: _isBusy
                        ? null
                        : () => _handleShareSocial(SocialPlatform.instagram),
                  ),
                  const SizedBox(width: 8),
                  _SocialShareButton(
                    platform: SocialPlatform.threads,
                    icon: Icons.alternate_email_rounded,
                    isLoading: _sharingPlatform == SocialPlatform.threads,
                    onTap: _isBusy
                        ? null
                        : () => _handleShareSocial(SocialPlatform.threads),
                  ),
                  const SizedBox(width: 8),
                  _SocialShareButton(
                    platform: SocialPlatform.tiktok,
                    icon: Icons.music_note_rounded,
                    isLoading: _sharingPlatform == SocialPlatform.tiktok,
                    onTap: _isBusy
                        ? null
                        : () => _handleShareSocial(SocialPlatform.tiktok),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _isBusy ? null : _handleExport,
              style: FilledButton.styleFrom(
                backgroundColor: ToneCamTheme.accent,
                foregroundColor: ToneCamTheme.background,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isExporting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: ToneCamTheme.background,
                      ),
                    )
                  : const Text(
                      'Simpan ke Galeri (JPEG 95%)',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SocialShareButton extends StatelessWidget {
  const _SocialShareButton({
    required this.platform,
    required this.icon,
    required this.isLoading,
    required this.onTap,
  });

  final SocialPlatform platform;
  final IconData icon;
  final bool isLoading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: ToneCamTheme.background.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isLoading)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: ToneCamTheme.accent,
                  ),
                )
              else
                Icon(icon, size: 16, color: ToneCamTheme.accent),
              const SizedBox(width: 6),
              Text(
                platform.label,
                style: const TextStyle(
                  color: ToneCamTheme.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? ToneCamTheme.accent.withValues(alpha: 0.14)
              : ToneCamTheme.background.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? ToneCamTheme.accent
                : Colors.white.withValues(alpha: 0.10),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: selected ? ToneCamTheme.accent : ToneCamTheme.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                color: ToneCamTheme.textSecondary,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.selected,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? ToneCamTheme.accent
              : ToneCamTheme.background.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? ToneCamTheme.accent
                : Colors.white.withValues(alpha: 0.10),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? ToneCamTheme.background : ToneCamTheme.textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
