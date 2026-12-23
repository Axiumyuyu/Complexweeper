/// 弹窗：模式/难度切换确认、自定义关卡输入。
library;

import 'package:material_ui/material_ui.dart';

import '../core/models.dart';

/// 通用确认框：确认返回 true，取消返回 false。
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = '确认',
  String cancelLabel = '取消',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          key: const Key('dialog-cancel'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          key: const Key('dialog-confirm'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// 自定义关卡弹窗。校验通过返回 [GameConfig]，取消返回 null。
Future<GameConfig?> showCustomConfigDialog(
  BuildContext context, {
  GameConfig? initial,
}) {
  return showDialog<GameConfig>(
    context: context,
    builder: (dialogContext) => _CustomConfigDialog(initial: initial),
  );
}

class _CustomConfigDialog extends StatefulWidget {
  const _CustomConfigDialog({this.initial});

  final GameConfig? initial;

  @override
  State<_CustomConfigDialog> createState() => _CustomConfigDialogState();
}

class _CustomConfigDialogState extends State<_CustomConfigDialog> {
  late final TextEditingController _widthController;
  late final TextEditingController _heightController;
  late final TextEditingController _minesController;

  String? _widthError;
  String? _heightError;
  String? _minesError;
  String? _generalError;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial ??
        const GameConfig(width: 9, height: 9, totalMines: 10);
    _widthController = TextEditingController(text: '${initial.width}');
    _heightController = TextEditingController(text: '${initial.height}');
    _minesController = TextEditingController(text: '${initial.totalMines}');
  }

  @override
  void dispose() {
    _widthController.dispose();
    _heightController.dispose();
    _minesController.dispose();
    super.dispose();
  }

  void _submit() {
    final width = int.tryParse(_widthController.text.trim());
    final height = int.tryParse(_heightController.text.trim());
    final mines = int.tryParse(_minesController.text.trim());

    setState(() {
      _widthError = width == null ? '请输入整数宽度' : null;
      _heightError = height == null ? '请输入整数高度' : null;
      _minesError = mines == null ? '请输入整数雷数' : null;
      _generalError = null;

      if (width == null || height == null || mines == null) return;

      final config = GameConfig(width: width, height: height, totalMines: mines);
      final errors = config.validate();
      if (errors.isEmpty) {
        Navigator.of(context).pop(config);
        return;
      }

      // 把错误分配到对应输入框；通用错误放在底部。
      for (final error in errors) {
        if (error.startsWith('宽度') && _widthError == null) {
          _widthError = error;
        } else if (error.startsWith('高度') && _heightError == null) {
          _heightError = error;
        } else if (error.startsWith('雷数') && _minesError == null) {
          _minesError = error;
        } else {
          _generalError = error;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('自定义关卡'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('custom-width'),
              controller: _widthController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: '宽度（4 ~ 50）',
                errorText: _widthError,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('custom-height'),
              controller: _heightController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: '高度（4 ~ 50）',
                errorText: _heightError,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('custom-mines'),
              controller: _minesController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: '总雷数（1 ~ 宽×高−9）',
                errorText: _minesError,
              ),
            ),
            if (_generalError != null) ...[
              const SizedBox(height: 8),
              Text(
                _generalError!,
                key: const Key('custom-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('custom-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          key: const Key('custom-submit'),
          onPressed: _submit,
          child: const Text('开始'),
        ),
      ],
    );
  }
}
