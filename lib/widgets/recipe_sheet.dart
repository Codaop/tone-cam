import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:tonecam/models/saved_recipe.dart';
import 'package:tonecam/models/style_params.dart';
import 'package:tonecam/services/recipe_codec.dart';
import 'package:tonecam/theme/tonecam_theme.dart';

class RecipeSheet extends StatefulWidget {
  const RecipeSheet({
    super.key,
    required this.currentParams,
    required this.savedRecipes,
    required this.onApplyParams,
    required this.onSaveRecipe,
    required this.onDeleteRecipe,
  });

  final StyleParams currentParams;
  final List<SavedRecipe> savedRecipes;
  final ValueChanged<StyleParams> onApplyParams;
  final ValueChanged<SavedRecipe> onSaveRecipe;
  final ValueChanged<String> onDeleteRecipe;

  @override
  State<RecipeSheet> createState() => _RecipeSheetState();
}

class _RecipeSheetState extends State<RecipeSheet> {
  final TextEditingController _importController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();

  late List<SavedRecipe> _recipes;
  bool _copied = false;
  bool _showSaveForm = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _recipes = List<SavedRecipe>.from(widget.savedRecipes);
  }

  @override
  void dispose() {
    _importController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _copyCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    setState(() => _copied = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _copied = false);
      }
    });
  }

  Future<void> _pasteCode() async {
    final data = await Clipboard.getData('text/plain');
    final text = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (text.isNotEmpty) {
      setState(() {
        _importController.text = text;
        _errorText = null;
      });
    }
  }

  void _applyImportedCode() {
    try {
      final decoded = RecipeCodec.decode(_importController.text);
      widget.onApplyParams(decoded);
      Navigator.of(context).pop();
    } on FormatException catch (e) {
      setState(() => _errorText = e.message);
    }
  }

  void _saveCurrentRecipe() {
    final rawName = _nameController.text.trim();
    final name = rawName.isEmpty ? '${widget.currentParams.mood.label} Mix' : rawName;
    final recipe = SavedRecipe(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      params: widget.currentParams,
      createdAt: DateTime.now(),
    );
    widget.onSaveRecipe(recipe);
    setState(() {
      _recipes.insert(0, recipe);
      _nameController.clear();
      _showSaveForm = false;
    });
  }

  void _deleteSavedRecipe(String id) {
    widget.onDeleteRecipe(id);
    setState(() {
      _recipes.removeWhere((item) => item.id == id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentCode = RecipeCodec.encode(widget.currentParams);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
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
            const Text(
              'Resep Warna',
              style: TextStyle(
                color: ToneCamTheme.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: ToneCamTheme.background.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.12),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      currentCode,
                      style: ToneCamTheme.tabularNumberStyle.copyWith(
                        fontSize: 13,
                        color: ToneCamTheme.accent,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _copyCode(currentCode),
                    icon: Icon(
                      _copied ? Icons.check_rounded : Icons.copy_rounded,
                      size: 16,
                      color: ToneCamTheme.accent,
                    ),
                    label: Text(
                      _copied ? 'Tersalin' : 'Salin',
                      style: const TextStyle(
                        color: ToneCamTheme.accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text('IMPOR KODE RESEP', style: ToneCamTheme.labelStyle),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _importController,
                    style: const TextStyle(
                      color: ToneCamTheme.textPrimary,
                      fontSize: 13,
                    ),
                    decoration: InputDecoration(
                      hintText: 'DRM|T-53|C98|P96|G15',
                      hintStyle: TextStyle(
                        color: ToneCamTheme.textSecondary.withValues(alpha: 0.6),
                      ),
                      filled: true,
                      fillColor: ToneCamTheme.background.withValues(alpha: 0.45),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: ToneCamTheme.accent),
                      ),
                    ),
                    onChanged: (_) {
                      if (_errorText != null) {
                        setState(() => _errorText = null);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Tempel',
                  onPressed: _pasteCode,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.08),
                  ),
                  icon: const Icon(
                    Icons.content_paste_rounded,
                    size: 18,
                    color: ToneCamTheme.textPrimary,
                  ),
                ),
                const SizedBox(width: 4),
                FilledButton(
                  onPressed: _applyImportedCode,
                  style: FilledButton.styleFrom(
                    backgroundColor: ToneCamTheme.accent,
                    foregroundColor: ToneCamTheme.background,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Terapkan',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
              ],
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 6),
              Text(
                _errorText!,
                style: const TextStyle(color: Colors.redAccent, fontSize: 12),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('RESEP TERSIMPAN', style: ToneCamTheme.labelStyle),
                TextButton.icon(
                  onPressed: () => setState(() => _showSaveForm = !_showSaveForm),
                  icon: const Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: ToneCamTheme.accent,
                  ),
                  label: const Text(
                    'Simpan Resep Ini',
                    style: TextStyle(
                      color: ToneCamTheme.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (_showSaveForm) ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _nameController,
                      style: const TextStyle(
                        color: ToneCamTheme.textPrimary,
                        fontSize: 13,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Nama preset (mis. Kopi Pagi)',
                        hintStyle: TextStyle(
                          color: ToneCamTheme.textSecondary.withValues(alpha: 0.6),
                        ),
                        filled: true,
                        fillColor: ToneCamTheme.background.withValues(alpha: 0.45),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _saveCurrentRecipe,
                    style: FilledButton.styleFrom(
                      backgroundColor: ToneCamTheme.accent,
                      foregroundColor: ToneCamTheme.background,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Simpan',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            if (_recipes.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Belum ada resep kustom tersimpan.',
                  style: TextStyle(
                    color: ToneCamTheme.textSecondary.withValues(alpha: 0.8),
                    fontSize: 12,
                  ),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _recipes.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final recipe = _recipes[index];
                  final code = RecipeCodec.encode(recipe.params);
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      widget.onApplyParams(recipe.params);
                      Navigator.of(context).pop();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: ToneCamTheme.background.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  recipe.name,
                                  style: const TextStyle(
                                    color: ToneCamTheme.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  code,
                                  style: ToneCamTheme.tabularNumberStyle.copyWith(
                                    fontSize: 11,
                                    color: ToneCamTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => _copyCode(code),
                            icon: const Icon(
                              Icons.copy_rounded,
                              size: 16,
                              color: ToneCamTheme.textSecondary,
                            ),
                          ),
                          IconButton(
                            onPressed: () => _deleteSavedRecipe(recipe.id),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: ToneCamTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
