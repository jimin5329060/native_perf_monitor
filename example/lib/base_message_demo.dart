import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class BaseMessageDemo {
  final BasicMessageChannel<String> _channel;
  BaseMessageDemo() :_channel = const BasicMessageChannel<String>('native_perf_monitor/messages',StringCodec());
  void init(){
    ///原生主动推过来的消息走这里 返回值就是原生 reply 回调拿到的内容
  _channel.setMessageHandler((String? message) async{
      debugPrint('[Dart] 收到原生推送: $message');
      return 'test dart got:$message';
    });
  }
  /// Dart 主动发，等原生的 reply
  Future<String?> sendToNative(String text) => _channel.send(text);
  void dispose() => _channel.setMessageHandler(null);
}