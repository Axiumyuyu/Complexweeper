/// 弹窗：模式/难度切换确认、自定义关卡输入、玩法说明。
library;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/models.dart';

/// 原仓库地址。
const String kRepositoryUrl = 'https://github.com/Yueqing-Chen/complexweeper';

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

/// 当前模式的玩法说明弹窗，同时展示原仓库链接。
Future<void> showRulesDialog(BuildContext context, {required GameMode mode}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _RulesDialog(mode: mode),
  );
}

class _RulesDialog extends StatelessWidget {
  const _RulesDialog({required this.mode});

  final GameMode mode;

  Future<void> _openRepository(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(kRepositoryUrl),
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
    } on Exception {
      opened = false;
    }
    if (!opened) {
      messenger?.showSnackBar(
        const SnackBar(content: Text('未能打开链接，请手动访问：$kRepositoryUrl')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isCircular = mode == GameMode.circular;
    final unit = mode.imaginaryUnit;
    final metric = isCircular
        ? 'Q = a² + b²（i² = −1），结果总为非负实数，显示为 √Q。'
        : 'Q = a² − b²（j² = +1）：Q ≥ 0 时显示 √Q；Q < 0 时显示 √(−Q)$unit。';
    final chord = isCircular
        ? '圆复数：周围实旗数与虚旗数分别等于实雷数、虚雷数（或两者互换）时展开。'
        : '双曲：周围实旗数等于实雷数，且虚旗数等于虚雷数时展开。';
    final paragraphs = <String>[
      '每格周围 8 格里的雷按类型求和：实雷净和记为 a，虚雷净和记为 b。'
          '格子显示的是二次型 $metric',
      '空白格（周围 8 格没有任何雷）会自动展开；显示 0 但周围有雷的格子不会展开。',
      '第一次翻开的位置及其周围 8 格保证没有雷，所以首点一定安全。',
      '旗帜共 5 态：无旗 → +1 → −1 → +$unit → −$unit → 无旗。'
          '插旗只是标记，不改变雷区。',
      '快捷展开（Chording）：在已翻开的数字格上，若周围旗帜数满足条件，'
          '就翻开周围所有未插旗的格子。$chord'
          '（桌面端用中键或左右键同时按下；移动端点按已翻开数字格。）',
      '翻开所有非雷格即获胜；踩中任意一颗雷即失败。',
      '操作：桌面端左键按当前工具操作，右键循环切旗，滚轮缩放；'
          '移动端底部五键选择工具，单指点按、双指缩放平移。'
          '顶部图钉按钮可固定视图，禁止拖动与缩放，再点一次取消。',
    ];
    return AlertDialog(
      key: const Key('rules-dialog'),
      title: Text('${mode.label}玩法说明'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final text in paragraphs)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(text),
              ),
            const SizedBox(height: 4),
            const Text('原仓库', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            InkWell(
              key: const Key('repo-link'),
              onTap: () => _openRepository(context),
              borderRadius: BorderRadius.circular(4),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(Icons.open_in_new, size: 16, color: scheme.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        kRepositoryUrl,
                        style: TextStyle(
                          color: scheme.primary,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('rules-close'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('关闭'),
        ),
      ],
    );
  }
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
