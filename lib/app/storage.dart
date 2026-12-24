/// 跨平台本地存档读写：抽象接口 + 内存实现（供测试）。
///
/// 平台实现通过条件导出选择：原生端为 [FileStorage]（文件），Web 端为
/// [FileStorage]（浏览器 localStorage）。
library;

export 'storage_io.dart' if (dart.library.js_interop) 'storage_web.dart';

/// 存档读写接口。
abstract class SaveStorage {
  /// 读取存档文本；不存在时返回 null。
  Future<String?> read();

  /// 原子写入存档文本。
  Future<void> write(String data);

  /// 删除存档（不存在时忽略）。
  Future<void> clear();
}

/// 内存存档（测试与回退使用）。
class MemoryStorage implements SaveStorage {
  String? data;

  @override
  Future<String?> read() async => data;

  @override
  Future<void> write(String data) async {
    this.data = data;
  }

  @override
  Future<void> clear() async {
    data = null;
  }
}
