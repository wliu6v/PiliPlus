import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/services/logger.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class PackageHeader {
  final int protocolVer;
  final int operationCode;
  final int seq;

  @override
  String toString() {
    return 'PackageHeader{protocolVer: $protocolVer, operationCode: $operationCode, seq: $seq}';
  }

  const PackageHeader({
    required this.protocolVer,
    required this.operationCode,
    required this.seq,
  });

  Uint8List toBytes(int contentSize) {
    final bytes = ByteData(0x10)
      ..setInt32(0, 0x10 + contentSize, Endian.big)
      ..setInt16(4, 0x10, Endian.big)
      ..setInt16(6, protocolVer, Endian.big)
      ..setInt32(8, operationCode, Endian.big)
      ..setInt32(12, seq, Endian.big);
    return bytes.buffer.asUint8List();
  }
}

class PackageHeaderRes extends PackageHeader {
  PackageHeaderRes({
    required this.totalSize,
    required this.headerSize,
    required super.protocolVer,
    required super.operationCode,
    required super.seq,
  });
  final int totalSize;
  final int headerSize;

  static PackageHeaderRes? fromBytesData(Uint8List data) {
    if (data.length < 10) {
      logger.w('数据不足以解析PackageHeader');
      return null;
    }
    final byteData = ByteData.sublistView(data);

    final totalSize = byteData.getUint32(0, Endian.big);
    final headerSize = byteData.getUint16(4, Endian.big);
    final protocolVer = byteData.getUint16(6, Endian.big);
    final operationCode = byteData.getUint32(8, Endian.big);
    final seq = byteData.getUint32(12, Endian.big);

    return PackageHeaderRes(
      totalSize: totalSize,
      headerSize: headerSize,
      protocolVer: protocolVer,
      operationCode: operationCode,
      seq: seq,
    );
  }

  @override
  String toString() {
    return 'PackageHeaderRes{totalSize: $totalSize, headerSize: $headerSize, protocolVer: $protocolVer, operationCode: $operationCode, seq: $seq}';
  }
}

abstract class Message {
  String toJsonStr();
}

class AuthMessage implements Message {
  int roomid;
  int uid;
  int protover;
  String platform;
  int type;
  String key;

  AuthMessage({
    required this.roomid,
    required this.uid,
    required this.protover,
    required this.platform,
    required this.type,
    required this.key,
  });

  @override
  String toJsonStr() {
    final message = {
      'roomid': roomid,
      'uid': uid,
      'protover': protover,
      'platform': platform,
      'type': type,
      'key': key,
    };
    return jsonEncode(message);
  }
}

abstract class AbstractPackage<T> {
  PackageHeader header;
  T body;
  Uint8List marshal();
  AbstractPackage({required this.header, required this.body});
}

//认证包
class AuthPackage extends AbstractPackage<Message> {
  AuthPackage({required super.header, required super.body});

  @override
  Uint8List marshal() {
    final json = utf8.encode(body.toJsonStr());
    final buffer = BytesBuilder()
      ..add(header.toBytes(json.length))
      ..add(json);
    return buffer.toBytes();
  }
}

//心跳包
class HeartbeatPackage extends AbstractPackage<dynamic> {
  HeartbeatPackage({required super.header, super.body});

  @override
  Uint8List marshal() {
    return header.toBytes(0);
  }
}

class LiveMessageStream {
  String streamToken;
  int roomId, uid;
  List<String> servers;
  final List<void Function(dynamic obj)> _eventListeners = [];
  LiveMessageStream({
    required this.streamToken,
    required this.roomId,
    required this.uid,
    required this.servers,
  });

  static final _zlib = ZLibDecoder();

  /// 认证成功，开始收发消息
  void Function()? onReady;

  /// 连接被动断开：网络异常、服务端关闭、心跳超时。主动 [close] 不回调
  void Function()? onDisconnected;

  static const _connectTimeout = Duration(seconds: 10);
  static const _authTimeout = Duration(seconds: 15);
  // 心跳间隔 30s，超过该时长没有任何数据视为连接已失效
  static const _staleTimeout = Duration(seconds: 45);

  bool _active = true;
  bool get isActive => _active;
  WebSocketChannel? _channel;
  StreamSubscription? _socketSubscription;
  Timer? _timer;
  Timer? _authTimer;
  DateTime? _lastReceived;
  static const String logTag = "LiveStreamService";

  void _disconnected() {
    if (!_active) return;
    final callback = onDisconnected;
    close();
    callback?.call();
  }

  Future<void> init({bool silent = false}) async {
    final authPackage = AuthPackage(
      header: const PackageHeader(
        protocolVer: 1,
        operationCode: 7,
        seq: 1,
      ),
      body: AuthMessage(
        roomid: roomId,
        uid: uid,
        protover: 3,
        platform: 'web',
        type: 2,
        key: streamToken,
      ),
    );

    // final marshaledData = authPackage.marshal();
    // logger.d(marshaledData);
    try {
      Future<WebSocketChannel> getSocket() async {
        for (final server in servers) {
          if (!_active) break;
          final channel = WebSocketChannel.connect(Uri.parse(server));
          try {
            await channel.ready.timeout(_connectTimeout);
            return channel;
          } catch (_) {
            channel.sink.close().ignore();
          }
        }
        throw Exception("all servers connect failed");
      }

      final channel = await getSocket();
      if (!_active) {
        if (kDebugMode) logger.i("$logTag init inactive $hashCode");
        channel.sink.close().ignore();
        return;
      }
      _channel = channel;
      // logger
      //   ..d('$logTag ===> TCP连接建立')
      //   ..d('$logTag ===> 发送认证包');
      _socketSubscription = channel.stream.listen(
        onData,
        onDone: _disconnected,
        onError: (_) => _disconnected(),
      );
      channel.sink.add(authPackage.marshal());
      _authTimer = Timer(_authTimeout, _disconnected);
    } catch (e) {
      if (!_active) return;
      _disconnected();
      if (!silent) SmartDialog.showToast("弹幕地址链接失败: $e");
    }
  }

  @pragma('vm:notify-debugger-on-exception')
  void _processingData(Uint8List data) {
    try {
      final subHeader = PackageHeaderRes.fromBytesData(data);
      if (subHeader != null) {
        if (_eventListeners.isNotEmpty) {
          final msgBody = jsonDecode(
            utf8.decode(
              Uint8List.sublistView(
                data,
                subHeader.headerSize,
                subHeader.totalSize,
              ),
            ),
          );
          for (final f in _eventListeners) {
            f(msgBody);
          }
        }
        if (subHeader.totalSize < data.length) {
          _processingData(Uint8List.sublistView(data, subHeader.totalSize));
        }
      }
    } catch (_) {}
  }

  Future<void> _heartBeat() async {
    if (!_active) {
      if (kDebugMode) logger.i("$logTag init heartBeat inactive $hashCode");
      close();
      return;
    }
    if (kDebugMode) logger.i("$logTag 直播间信息流认证成功 $hashCode");
    _authTimer?.cancel();
    _authTimer = null;
    if (_timer != null) return;
    int heartBeatCount = 1;
    _timer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (!_active) {
        if (kDebugMode) logger.i("$logTag heartBeat inactive $hashCode");
        timer.cancel();
        close();
        return;
      }
      final lastReceived = _lastReceived;
      if (lastReceived != null &&
          DateTime.now().difference(lastReceived) > _staleTimeout) {
        if (kDebugMode) logger.i("$logTag heartBeat timeout $hashCode");
        _disconnected();
        return;
      }
      if (kDebugMode) logger.i("$logTag heartBeat $hashCode");
      final package = HeartbeatPackage(
        header: PackageHeader(
          protocolVer: 1,
          operationCode: 2,
          seq: heartBeatCount,
        ),
      );
      try {
        _channel?.sink.add(package.marshal());
      } catch (_) {
        _disconnected();
        return;
      }
      heartBeatCount++;
    });
    onReady?.call();
  }

  void addEventListener(void Function(dynamic) func) {
    _eventListeners.add(func);
  }

  @pragma('vm:notify-debugger-on-exception')
  void onData(dynamic data) {
    _lastReceived = DateTime.now();
    final header = PackageHeaderRes.fromBytesData(data as Uint8List);
    if (header != null) {
      //心跳包回复不用处理
      if (header.operationCode == 3) return;
      if (header.operationCode == 8) {
        _heartBeat();
      }
      final List<int> decompressedData;
      try {
        switch (header.protocolVer) {
          case 0:
          case 1:
            _processingData(data);
            return;
          case 2:
            decompressedData = _zlib.convert(Uint8List.sublistView(data, 0x10));
            break;
          case 3:
            decompressedData = Request.brotli.convert(
              Uint8List.sublistView(data, 0x10),
            );
          //debugPrint('Body: ${utf8.decode()}');
          default:
            return;
        }
        _processingData(
          decompressedData is Uint8List
              ? decompressedData
              : Uint8List.fromList(decompressedData),
        );
      } catch (_) {}
    }
  }

  void close() {
    _active = false;
    if (kDebugMode) logger.i("$logTag close $hashCode");
    _timer?.cancel();
    _timer = null;
    _authTimer?.cancel();
    _authTimer = null;
    _eventListeners.clear();
    _socketSubscription?.cancel();
    _socketSubscription = null;
    _channel?.sink.close();
    _channel = null;
  }
}
