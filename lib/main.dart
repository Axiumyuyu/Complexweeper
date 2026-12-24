/// 复扫雷入口：加载图集、创建控制器、挂載主界面并转发生命周期。
library;

import 'package:flutter/foundation.dart' show kIsWeb, kIsWasm;
import 'package:flutter/services.dart' show BrowserContextMenu;
import 'package:material_ui/material_ui.dart';

import 'app/game_controller.dart';
import 'app/storage.dart';
import 'ui/atlas_loader.dart';
import 'ui/game_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // 右击在桌面上用于循环插旗；Web 端需关闭浏览器右键菜单，否则菜单会挡住操作。
  if (kIsWeb && !kIsWasm) {
    BrowserContextMenu.disableContextMenu();
  }
  runApp(const ComplexweeperApp());
}

/// 应用根组件。
class ComplexweeperApp extends StatefulWidget {
  const ComplexweeperApp({super.key, this.controllerOverride, this.atlasOverride});

  /// 测试可注入已初始化好的控制器；正常运行时为 null。
  final GameController? controllerOverride;

  /// 测试可注入图集（如空图集）；正常运行时为 null。
  final AtlasBundle? atlasOverride;

  @override
  State<ComplexweeperApp> createState() => _ComplexweeperAppState();
}

class _ComplexweeperAppState extends State<ComplexweeperApp> with WidgetsBindingObserver {
  late final GameController _controller;
  AtlasBundle _atlas = AtlasBundle.empty();
  bool _ownsController = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final override = widget.controllerOverride;
    if (override != null) {
      _controller = override;
    } else {
      _ownsController = true;
      _controller = GameController(storage: FileStorage());
      _controller.initialized.catchError((Object _) {});
    }
    if (widget.atlasOverride != null) {
      _atlas = widget.atlasOverride!;
    } else {
      _loadAtlas();
    }
  }

  Future<void> _loadAtlas() async {
    final loaded = await AtlasLoader.load();
    if (!mounted) return;
    setState(() => _atlas = loaded);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _controller.handleLifecycleChange(state);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  ThemeData _themeFor(AppTheme theme) {
    // Web 端没有系统字体回退，使用内嵌的 Noto Sans SC 子集，避免依赖在线字体。
    final fontFamily = kIsWeb ? 'NotoSansSC' : null;
    if (theme == AppTheme.mono) {
      // 黑白高对比：高对比度的灰阶配色。
      return ThemeData(
        fontFamily: fontFamily,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF808080),
          brightness: Brightness.dark,
          contrastLevel: 1.0,
        ),
      );
    }
    return ThemeData(
      fontFamily: fontFamily,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2962FF)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return MaterialApp(
          title: '复扫雷',
          debugShowCheckedModeBanner: false,
          theme: _themeFor(_controller.theme),
          home: GamePage(controller: _controller, atlas: _atlas),
        );
      },
    );
  }
}
