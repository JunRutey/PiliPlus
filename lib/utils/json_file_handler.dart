import 'dart:convert';
import 'dart:io';

import 'package:PiliPlus/services/logger.dart';
import 'package:catcher_2/catcher_2.dart';

class JsonFileHandler extends ReportHandler {
  final bool enableDeviceParameters;
  final bool enableApplicationParameters;
  final bool enableStackTrace;
  final bool enableCustomParameters;
  final bool printLogs;
  final bool handleWhenRejected;

  static Future<RandomAccessFile> _future = LoggerUtils.getLogsPath()
      .then((file) => file.open(mode: FileMode.writeOnlyAppend))
      .then((raf) => raf.writeFrom(const []))
      .then(_flush);

  JsonFileHandler._({
    this.enableDeviceParameters = true,
    this.enableApplicationParameters = true,
    this.enableStackTrace = true,
    this.enableCustomParameters = true,
    this.printLogs = false,
    this.handleWhenRejected = false,
  });

  static Future<JsonFileHandler?> init({
    bool enableDeviceParameters = true,
    bool enableApplicationParameters = true,
    bool enableStackTrace = true,
    bool enableCustomParameters = true,
    bool printLogs = false,
    bool handleWhenRejected = false,
  }) async {
    try {
      await _future;
      return JsonFileHandler._(
        enableDeviceParameters: enableDeviceParameters,
        enableApplicationParameters: enableApplicationParameters,
        enableStackTrace: enableStackTrace,
        enableCustomParameters: enableCustomParameters,
        printLogs: printLogs,
        handleWhenRejected: handleWhenRejected,
      );
    } catch (e, s) {
      logger.e('Init log file', error: e, stackTrace: s);
      return null;
    }
  }

  static Future<RandomAccessFile> _flush(RandomAccessFile raf) => raf.flush();

  static Future<RandomAccessFile> add(
    Future<RandomAccessFile> Function(RandomAccessFile) onValue,
  ) {
    return _future = _future.then(onValue).then(_flush);
  }

  /// 最近一次上报的消息摘要与次数。
  ///
  /// 拉流失败时 mpv 会高频抛出同一个错误，逐条落盘会把 UI 线程打满
  /// （见 issue #3620）。这里对连续相同的消息做聚合，只记录首次与累计次数。
  static String? _lastMessage;
  static int _lastMessageCount = 0;

  /// 两次聚合之间的最小间隔。
  static const _dedupWindow = Duration(seconds: 30);
  static DateTime _lastFlushTime = DateTime.fromMillisecondsSinceEpoch(0);

  /// 归一化错误消息，作为聚合的 key。
  ///
  /// 网络错误里常带变化的数字，例如
  /// 「https: Stream ends prematurely at 14839191, should be 42774629」，
  /// 直接用原文做 key 会让每次的字节偏移都不同，聚合失效。
  /// 这里把数字统一替换掉，只保留错误类型。
  static final _numberRegex = RegExp(r'\d+');

  static String _normalize(String message) =>
      message.replaceAll(_numberRegex, '#');

  @override
  Future<bool> handle(Report report) async {
    try {
      await _processReport(report);
      return true;
    } catch (exc, stackTrace) {
      logger.e(
        'Write Json Exception occurred',
        error: exc,
        stackTrace: stackTrace,
      );
      return false;
    }
  }

  Future<void> _processReport(Report report) {
    if (printLogs) {
      logger.d('Writing report to file');
    }
    final message = report.error.toString();
    final key = _normalize(message);
    final now = DateTime.now();
    final withinWindow = now.difference(_lastFlushTime) < _dedupWindow;
    if (withinWindow && _lastMessage == key) {
      // 同一条错误在窗口内重复出现，只累加计数，不重复落盘。
      _lastMessageCount++;
      return Future.value();
    }
    final previousCount = _lastMessageCount;
    _lastMessage = key;
    _lastMessageCount = 1;
    _lastFlushTime = now;
    final json = report.toJson(
      enableDeviceParameters: enableDeviceParameters,
      enableApplicationParameters: enableApplicationParameters,
      enableStackTrace: enableStackTrace,
      enableCustomParameters: enableCustomParameters,
    );
    return add((raf) => raf.writeString('${jsonEncode(json)}\n')).then((_) {
      if (previousCount > 1) {
        // 补一条汇总，说明上一条相同错误在窗口内出现了多少次。
        return add(
          (raf) => raf.writeString(
            '${jsonEncode({'message': message, 'repeatCount': previousCount})}\n',
          ),
        );
      }
    });
  }
}
