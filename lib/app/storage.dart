/// 跨平台本地存档读写：抽象接口 + 原子文件实现 + 内存实现（供测试）。
library;

import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// 存档读写接口。
abstract class SaveStorage {
  /// 读取存档文本；不存在时返回 null。
  Future<String?> read();

  /// 原子写入存档文本。
  Future<void> write(String data);

  /// 删除存档（不存在时忽略）。
  Future<void> clear();
}

/// 文件存档：应用支持目录下的 save.json，先写临时文件再重命名。
class FileStorage implements SaveStorage {
  FileStorage({this.fileName = 'save.json'});

  final String fileName;

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}${Platform.pathSeparator}$fileName');
  }

  @override
  Future<String?> read() async {
    try {
      final file = await _file();
      if (!await file.exists()) return null;
      return await file.readAsString();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<void> write(String data) async {
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(data, flush: true);
      try {
        if (await file.exists()) await file.delete();
        await tmp.rename(file.path);
      } on FileSystemException {
        // 重命名失败时退回整体覆写，保证数据仍能落盘。
        await file.writeAsString(data, flush: true);
        if (await tmp.exists()) await tmp.delete();
      }
    } on FileSystemException {
      // 磁盘不可写等情况下静默忽略，不影响游戏进行。
    }
  }

  @override
  Future<void> clear() async {
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
      final tmp = File('${file.path}.tmp');
      if (await tmp.exists()) await tmp.delete();
    } on FileSystemException {
      // 忽略。
    }
  }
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
