// Drop-in replacements for FlatButton and RaisedButton, which were removed
// from Flutter in 3.x. They keep the old constructor parameters used in this
// app and draw with TextButton / ElevatedButton underneath.

import 'package:flutter/material.dart';

ButtonStyle _legacyStyle({
  Color? color,
  Color? textColor,
  Color? splashColor,
  EdgeInsetsGeometry? padding,
  ShapeBorder? shape,
  MaterialTapTargetSize? materialTapTargetSize,
  double? elevation,
}) {
  return ButtonStyle(
    backgroundColor: color == null ? null : WidgetStatePropertyAll<Color>(color),
    foregroundColor:
        textColor == null ? null : WidgetStatePropertyAll<Color>(textColor),
    overlayColor:
        splashColor == null ? null : WidgetStatePropertyAll<Color>(splashColor),
    padding: padding == null
        ? null
        : WidgetStatePropertyAll<EdgeInsetsGeometry>(padding),
    shape: shape is OutlinedBorder
        ? WidgetStatePropertyAll<OutlinedBorder>(shape)
        : null,
    elevation:
        elevation == null ? null : WidgetStatePropertyAll<double>(elevation),
    tapTargetSize: materialTapTargetSize,
  );
}

/// `onPressed` is typed as [Function] so the many old callbacks that end in
/// `return true;` / `return false;` keep compiling.
VoidCallback? _wrap(Function? f) => f == null ? null : () => f();

class FlatButton extends StatelessWidget {
  const FlatButton({
    super.key,
    required this.child,
    this.onPressed,
    this.color,
    this.textColor,
    this.splashColor,
    this.padding,
    this.shape,
    this.materialTapTargetSize,
  });

  final Widget child;
  final Function? onPressed;
  final Color? color;
  final Color? textColor;
  final Color? splashColor;
  final EdgeInsetsGeometry? padding;
  final ShapeBorder? shape;
  final MaterialTapTargetSize? materialTapTargetSize;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: _wrap(onPressed),
      style: _legacyStyle(
        color: color,
        textColor: textColor,
        splashColor: splashColor,
        padding: padding,
        shape: shape,
        materialTapTargetSize: materialTapTargetSize,
      ),
      child: child,
    );
  }
}

class RaisedButton extends StatelessWidget {
  const RaisedButton({
    super.key,
    required this.child,
    this.onPressed,
    this.color,
    this.textColor,
    this.splashColor,
    this.padding,
    this.shape,
    this.elevation,
  });

  final Widget child;
  final Function? onPressed;
  final Color? color;
  final Color? textColor;
  final Color? splashColor;
  final EdgeInsetsGeometry? padding;
  final ShapeBorder? shape;
  final double? elevation;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: _wrap(onPressed),
      style: _legacyStyle(
        color: color,
        textColor: textColor,
        splashColor: splashColor,
        padding: padding,
        shape: shape,
        elevation: elevation,
      ),
      child: child,
    );
  }
}
