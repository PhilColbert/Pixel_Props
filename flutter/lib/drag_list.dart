// Replacement for the discontinued `dragable_flutter_list` package, built on
// Flutter's ReorderableListView. Same constructor shape as the old
// DragAndDropList so the sequences page code is unchanged.
//
// Optional [onDelete]: while a row is being dragged, a bin appears at the
// bottom of the list. Dropping the row on the bin calls onDelete(index)
// instead of moving it. Without onDelete the list works exactly as before.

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
    this.onDelete,
  });

  final int rowsCount;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final void Function(int before, int after) onDragFinish;
  final bool Function(int index)? canDrag;
  final bool Function(int from, int to)? canBeDraggedTo;
  final double dragElevation;
  /// Called with the row's index when a row is dropped on the bin.
  final void Function(int index)? onDelete;

  @override
  State<DragAndDropList> createState() => _DragAndDropListState();
}

class _DragAndDropListState extends State<DragAndDropList> {
  final GlobalKey _binKey = GlobalKey();
  bool _dragging = false; // a row is being dragged: show the bin
  bool _overBin = false; // the finger is over the bin
  bool _dropOnBin = false; // set when the drag ended over the bin

  bool _isOverBin(Offset globalPos) {
    final box = _binKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return false;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    return rect.inflate(8).contains(globalPos);
  }

  @override
  Widget build(BuildContext context) {
    final list = ReorderableListView.builder(
      itemCount: widget.rowsCount,
      buildDefaultDragHandles: false,
      // Room at the bottom so the last row can be dragged clear of the bin
      padding: EdgeInsets.only(bottom: widget.onDelete != null ? 72 : 0),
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
      onReorderStart: (index) {
        if (widget.onDelete == null) return;
        setState(() {
          _dragging = true;
          _overBin = false;
          _dropOnBin = false;
        });
      },
      onReorderEnd: (index) {
        if (widget.onDelete == null) return;
        setState(() {
          _dropOnBin = _overBin; // onReorder comes next, after the drop animation
          _dragging = false;
          _overBin = false;
        });
      },
      onReorder: (oldIndex, newIndex) {
        if (_dropOnBin) {
          // Dropped on the bin: delete instead of moving
          _dropOnBin = false;
          widget.onDelete?.call(oldIndex);
          setState(() {});
          return;
        }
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

    if (widget.onDelete == null) return list;

    return Listener(
      // Follows the finger during a drag, to light up the bin under it
      onPointerMove: (e) {
        if (!_dragging) return;
        final over = _isOverBin(e.position);
        if (over != _overBin) setState(() => _overBin = over);
      },
      child: Stack(children: [
        list,
        if (_dragging)
          Positioned(
            left: 0,
            right: 0,
            bottom: 10,
            child: Center(
              child: AnimatedContainer(
                key: _binKey,
                duration: const Duration(milliseconds: 120),
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                decoration: BoxDecoration(
                  color: _overBin
                      ? Colors.red.shade700
                      : Colors.red.shade900.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                      color: _overBin ? Colors.white : Colors.red.shade300,
                      width: _overBin ? 2 : 1),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(
                      _overBin
                          ? Icons.delete_forever_rounded
                          : Icons.delete_outline_rounded,
                      color: Colors.white,
                      size: _overBin ? 30 : 26),
                  const SizedBox(width: 8),
                  Text(_overBin ? 'Let go to remove' : 'Drag here to remove',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}
