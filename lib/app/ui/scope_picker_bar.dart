import 'package:material_ui/material_ui.dart';

import '../../features/composer/domain/composer_config_scope.dart';
import '../../l10n/l10n.dart';
import '../theme/kimi_theme.dart';

/// 四级作用域选择器（对话 / 项目 / 电脑 / 全局）+ 继承来源与「跟随上级」操作。
class ScopePickerBar extends StatelessWidget {
  const ScopePickerBar({
    super.key,
    required this.selected,
    required this.onChanged,
    required this.hasOverride,
    this.inheritedSource,
    this.onClear,
  });

  final ComposerConfigScope selected;
  final ValueChanged<ComposerConfigScope> onChanged;
  final bool hasOverride;
  final ComposerConfigScope? inheritedSource;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: tokens.bgCanvas,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            children: <Widget>[
              for (final scope in kComposerScopeInheritanceOrder)
                Expanded(
                  child: GestureDetector(
                    key: ValueKey('scope-tab-${scope.name}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(scope),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: ShapeDecoration(
                        color: scope == selected
                            ? tokens.brand
                            : Colors.transparent,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        scope.label(l10n),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: scope == selected
                              ? Colors.white
                              : tokens.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 24,
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  hasOverride
                      ? l10n.scopeHasCustom
                      : (inheritedSource != null
                            ? l10n.scopeInheritedFrom(
                                inheritedSource!.label(l10n),
                              )
                            : l10n.scopeDefaultValue),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
                ),
              ),
              if (hasOverride && onClear != null)
                GestureDetector(
                  key: const Key('scope-follow-parent-button'),
                  onTap: onClear,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: Text(
                      l10n.scopeFollowParent,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: tokens.brand,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
