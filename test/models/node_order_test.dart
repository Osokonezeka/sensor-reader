import 'package:flutter_test/flutter_test.dart';

import 'package:sensor_reader/models/node_order.dart';

void main() {
  group('sortBySavedOrder', () {
    test('orders known items and appends new items at the bottom', () {
      final result = sortBySavedOrder<String>(
        <String>['C', 'NEW1', 'A', 'NEW2', 'B'],
        <String>['A', 'B', 'C'],
        (item) => item,
      );
      expect(result, <String>['A', 'B', 'C', 'NEW1', 'NEW2']);
    });

    test('preserves original order when savedOrder is empty', () {
      final result = sortBySavedOrder<String>(
        <String>['B', 'A', 'C'],
        const <String>[],
        (item) => item,
      );
      expect(result, <String>['B', 'A', 'C']);
    });
  });

  group('reorderWithLocks', () {
    test('reorders unlocked items freely', () {
      final movedDown = reorderWithLocks(
        currentOrder: <String>['A', 'B', 'C'],
        oldIndex: 0,
        newIndex: 3,
        lockedIds: const <String>{},
      );
      expect(movedDown, <String>['B', 'C', 'A']);

      final movedUp = reorderWithLocks(
        currentOrder: <String>['A', 'B', 'C'],
        oldIndex: 2,
        newIndex: 0,
        lockedIds: const <String>{},
      );
      expect(movedUp, <String>['C', 'A', 'B']);
    });

    test('does not move a locked item', () {
      final result = reorderWithLocks(
        currentOrder: <String>['A', 'L', 'B'],
        oldIndex: 1,
        newIndex: 0,
        lockedIds: const <String>{'L'},
      );
      expect(result, <String>['A', 'L', 'B']);
    });

    test('keeps locked items fixed when dragging unlocked items past them', () {
      final draggedDown = reorderWithLocks(
        currentOrder: <String>['A', 'L', 'B', 'C'],
        oldIndex: 0,
        newIndex: 3,
        lockedIds: const <String>{'L'},
      );
      expect(draggedDown, <String>['B', 'L', 'A', 'C']);
      expect(draggedDown[1], 'L');

      final draggedUp = reorderWithLocks(
        currentOrder: <String>['A', 'L', 'B', 'C'],
        oldIndex: 3,
        newIndex: 0,
        lockedIds: const <String>{'L'},
      );
      expect(draggedUp, <String>['C', 'L', 'A', 'B']);
      expect(draggedUp[1], 'L');

      final draggedPastTwoLocks = reorderWithLocks(
        currentOrder: <String>['L1', 'A', 'L2', 'B', 'C'],
        oldIndex: 4,
        newIndex: 1,
        lockedIds: const <String>{'L1', 'L2'},
      );
      expect(draggedPastTwoLocks, <String>['L1', 'C', 'L2', 'A', 'B']);
      expect(draggedPastTwoLocks[0], 'L1');
      expect(draggedPastTwoLocks[2], 'L2');
    });
  });
}
