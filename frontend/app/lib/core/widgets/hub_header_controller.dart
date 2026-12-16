import 'package:flutter/widgets.dart';

/// Lets an embedded tab (Files or Music) drive the shared hub header.
class HubHeaderController extends ChangeNotifier {
  String? _title;
  String? _subtitle;
  String? _actionLabel;
  IconData? _actionIcon;
  VoidCallback? _onAction;
  VoidCallback? _onBack;
  bool _inlineAction = true;

  String? get title => _title;
  String? get subtitle => _subtitle;
  String? get actionLabel => _actionLabel;
  IconData? get actionIcon => _actionIcon;
  VoidCallback? get onAction => _onAction;
  VoidCallback? get onBack => _onBack;
  bool get inlineAction => _inlineAction;

  void update({
    String? title,
    String? subtitle,
    String? actionLabel,
    IconData? actionIcon,
    bool inlineAction = true,
    VoidCallback? onAction,
    VoidCallback? onBack,
  }) {
    final changed = _title != title ||
        _subtitle != subtitle ||
        _actionLabel != actionLabel ||
        _actionIcon != actionIcon ||
        _inlineAction != inlineAction ||
        (_onBack != null) != (onBack != null) ||
        (_onAction != null) != (onAction != null);
    _title = title;
    _subtitle = subtitle;
    _actionLabel = actionLabel;
    _actionIcon = actionIcon;
    _inlineAction = inlineAction;
    _onAction = onAction;
    _onBack = onBack;
    if (changed) notifyListeners();
  }
}
