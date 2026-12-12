import 'dart:async';

import 'package:flutter/foundation.dart';

enum ToastKind { success, error, info }

class AppToast {
  const AppToast({
    required this.id,
    required this.message,
    required this.kind,
    this.actionLabel,
    this.onAction,
  });

  final int id;
  final String message;
  final ToastKind kind;
  final String? actionLabel;
  final VoidCallback? onAction;
}

class ToastController extends ChangeNotifier {
  AppToast? current;
  Timer? _timer;

  void success(String message) => show(message, ToastKind.success);

  void error(String message) => show(message, ToastKind.error);

  void info(
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 3),
  }) =>
      show(
        message,
        ToastKind.info,
        actionLabel: actionLabel,
        onAction: onAction,
        duration: duration,
      );

  void backendSuccess(String? message) {
    if (message?.trim().isNotEmpty == true) success(message!.trim());
  }

  void backendInfo(String? message) {
    if (message?.trim().isNotEmpty == true) info(message!.trim());
  }

  void show(
    String message,
    ToastKind kind, {
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 3),
  }) {
    _timer?.cancel();
    current = AppToast(
      id: DateTime.now().microsecondsSinceEpoch,
      message: message,
      kind: kind,
      actionLabel: actionLabel,
      onAction: onAction,
    );
    notifyListeners();
    _timer = Timer(duration, clear);
  }

  void clear() {
    _timer?.cancel();
    current = null;
    notifyListeners();
  }
}
