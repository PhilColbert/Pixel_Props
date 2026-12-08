// Replacement for the discontinued `progress_dialog` package. It keeps the
// same API the app used (style / show / update / hide) so the calling code is
// unchanged.

import 'package:flutter/material.dart';
import 'package:PixelProps/app_theme.dart';

enum ProgressDialogType { Normal, Download }

class _ProgressState {
  _ProgressState(this.message, this.progress, this.maxProgress);
  final String message;
  final double progress;
  final double maxProgress;
}

class ProgressDialog {
  ProgressDialog(
    this._context, {
    ProgressDialogType? type,
    bool? isDismissible,
    bool? showLogs,
  })  : _type = type ?? ProgressDialogType.Normal,
        _dismissible = isDismissible ?? true;

  final BuildContext _context;
  final ProgressDialogType _type;
  final bool _dismissible;

  final ValueNotifier<_ProgressState> _state =
      ValueNotifier(_ProgressState('Loading...', 0, 100));
  TextStyle _messageStyle = const TextStyle(
      color: AppColors.text, fontSize: 19.0, fontWeight: FontWeight.w600);
  TextStyle _progressStyle = const TextStyle(
      color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400);
  Color _background = AppColors.surface;
  double _elevation = 8.0;
  double _radius = 8.0;

  bool _showing = false;
  NavigatorState? _navigator;

  bool isShowing() => _showing;

  void style({
    String? message,
    double? borderRadius,
    Color? backgroundColor,
    Widget? progressWidget,
    double? elevation,
    double? progress,
    double? maxProgress,
    TextStyle? progressTextStyle,
    TextStyle? messageTextStyle,
    Curve? insetAnimCurve,
    TextAlign? textAlign,
    TextDirection? textDirection,
  }) {
    if (borderRadius != null) _radius = borderRadius;
    if (elevation != null) _elevation = elevation;
    if (progressTextStyle != null) _progressStyle = progressTextStyle;
    if (messageTextStyle != null) _messageStyle = messageTextStyle;
    _setState(message: message, progress: progress, maxProgress: maxProgress);
  }

  void update({
    String? message,
    double? progress,
    double? maxProgress,
    Widget? progressWidget,
    TextStyle? progressTextStyle,
    TextStyle? messageTextStyle,
  }) {
    if (progressTextStyle != null) _progressStyle = progressTextStyle;
    if (messageTextStyle != null) _messageStyle = messageTextStyle;
    _setState(message: message, progress: progress, maxProgress: maxProgress);
  }

  void _setState({String? message, double? progress, double? maxProgress}) {
    final s = _state.value;
    _state.value = _ProgressState(
      message ?? s.message,
      progress ?? s.progress,
      maxProgress ?? s.maxProgress,
    );
  }

  Future<bool> show() async {
    if (_showing) return true;
    _showing = true;
    _navigator = Navigator.of(_context, rootNavigator: true);
    showDialog<void>(
      context: _context,
      useRootNavigator: true,
      barrierDismissible: _dismissible,
      builder: (ctx) => PopScope(
        canPop: _dismissible,
        child: Dialog(
          backgroundColor: _background,
          elevation: _elevation,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_radius)),
          child: ValueListenableBuilder<_ProgressState>(
            valueListenable: _state,
            builder: (ctx, s, _) => Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const SizedBox(
                      width: 48,
                      height: 48,
                      child: Padding(
                          padding: EdgeInsets.all(8),
                          child: CircularProgressIndicator())),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.message, style: _messageStyle),
                        if (_type == ProgressDialogType.Download) ...[  // 2.7 a progress bar as well as the %
                          const SizedBox(height: 10),  // 2.7
                          ClipRRect(  // 2.7
                            borderRadius: BorderRadius.circular(4),  // 2.7
                            child: LinearProgressIndicator(  // 2.7
                              value: s.maxProgress <= 0 ? 0 : (s.progress / s.maxProgress).clamp(0.0, 1.0),  // 2.7
                              minHeight: 8,  // 2.7
                              backgroundColor: AppColors.track,  // 2.7
                              color: AppColors.orange,  // 2.7
                            ),  // 2.7
                          ),  // 2.7
                          const SizedBox(height: 4),  // 2.7
                        ],  // 2.7
                        if (_type == ProgressDialogType.Download)
                          Align(
                            alignment: Alignment.bottomRight,
                            child: Text(
                              // Callers pass progress as a percentage of
                              // maxProgress, so show it as "37%".
                              '${s.maxProgress <= 0 ? 0 : (s.progress / s.maxProgress * 100).clamp(0, 100).round()}%',
                              style: _progressStyle,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ).whenComplete(() => _showing = false);
    return true;
  }

  Future<bool> hide() async {
    if (!_showing) return false;
    _showing = false;
    _navigator?.pop();
    return true;
  }
}
