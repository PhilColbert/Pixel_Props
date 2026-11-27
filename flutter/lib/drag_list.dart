// Replacement for the discontinued `dragable_flutter_list` package, built on
// Flutter's ReorderableListView. Same constructor shape as the old
// DragAndDropList so the sequences page code is unchanged.

import 'package:flutter/material.dart';

class DragAndDropList extends StatefulWidget {
  const DragAndDropList(
    this.rowsCount, {
    super.key,
    required this.itemBuilder,
    required this.onDragFinish,
    this.canDrag,
    this.canBeDraggedTo,
    this.dragElevation = 8.0,
  });

  final int rowsCount;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final void Function(int before, int after) onDragFinish;
  final bool Function(int index)? canDrag;
  final bool Function(int from, int to)? canBeDraggedTo;
  final double dragElevation;

  @override
  State<DragAndDropList> createState() => _DragAndDropListState();
}

class _DragAndDropListState extends State<DragAndDropList> {
  @override
  Widget build(BuildContext context) {
    return ReorderableListView.builder(
      itemCount: widget.rowsCount,
      buildDefaultDragHandles: false,
      proxyDecorator: (child, index, animation) => Material(
        elevation: widget.dragElevation,
        child: child,
      ),
      itemBuilder: (context, index) {
        final item = widget.itemBuilder(context, index);
        final draggable = widget.canDrag?.call(index) ?? true;
        return draggable
            ? ReorderableDelayedDragStartListener(
                key: ValueKey<int>(index), index: index, child: item)
            : KeyedSubtree(key: ValueKey<int>(index), child: item);
      },
      onReorder: (oldIndex, newIndex) {
        // ReorderableListView reports the slot before removal; the old
        // package reported the final position.
        if (newIndex > oldIndex) newIndex -= 1;
        if (oldIndex == newIndex) return;
        if (widget.canBeDraggedTo != null &&
            !widget.canBeDraggedTo!(oldIndex, newIndex)) {
          return;
        }
        widget.onDragFinish(oldIndex, newIndex);
        setState(() {});
      },
    );
  }
}
