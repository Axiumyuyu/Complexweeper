/// 移动端底部 5 键常驻工具栏：翻格 | +1 | -1 | +i(+j) | -i(-j)。
library;

import 'package:material_ui/material_ui.dart';

import '../app/game_controller.dart';
import '../core/models.dart';

/// 工具栏键名（供测试与无障碍使用）。
String toolKeyName(Tool tool) => 'tool-${tool.name}';

/// 底部五键工具栏。
class MobileToolbar extends StatelessWidget {
  const MobileToolbar({
    super.key,
    required this.mode,
    required this.selected,
    required this.onSelected,
  });

  final GameMode mode;
  final Tool selected;
  final ValueChanged<Tool> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              for (final tool in Tool.values)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                    child: _ToolButton(
                      key: Key(toolKeyName(tool)),
                      label: tool.label(mode),
                      active: tool == selected,
                      onTap: () => onSelected(tool),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: active,
      button: true,
      label: label,
      child: Material(
        color: active ? scheme.primary : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: active ? scheme.onPrimary : scheme.onSurface,
                fontWeight: active ? FontWeight.bold : FontWeight.normal,
                fontSize: 15,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
