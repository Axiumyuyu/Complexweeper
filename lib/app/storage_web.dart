/// Web 端存档实现：浏览器 localStorage，键为 [key]。
library;

import 'package:web/web.dart' as web;

import 'storage.dart';

/// Web 存档：把存档文本存进浏览器 localStorage。
///
/// 与原生端同名（[FileStorage]）以便 `main.dart` 无需区分平台；底层不是文件，
/// 而是 localStorage 的一个键。无痕模式、存储被禁用或配额已满时读写静默失败，
/// 游戏本身仍可继续。
class FileStorage implements SaveStorage {
  FileStorage({this.fileName = 'save.json'});

  /// 原生端使用的文件名；Web 端作为 localStorage 键的后缀。
  final String fileName;

  /// 带命名空间的 localStorage 键，避免与同域其他页面冲突。
  String get key => 'complexweeper.$fileName';

  @override
  Future<String?> read() async {
    try {
      return web.window.localStorage.getItem(key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String data) async {
    try {
      web.window.localStorage.setItem(key, data);
    } catch (_) {
      // 存储不可用（隐私模式 / 配额满）时静默忽略。
    }
  }

  @override
  Future<void> clear() async {
    try {
      web.window.localStorage.removeItem(key);
    } catch (_) {
      // 忽略。
    }
  }
}
