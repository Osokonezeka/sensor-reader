List<T> sortBySavedOrder<T>(
  List<T> items,
  List<String> savedOrder,
  String Function(T item) getId,
) {
  if (items.length <= 1 || savedOrder.isEmpty) {
    return List<T>.of(items);
  }

  final rankById = <String, int>{};
  for (var i = 0; i < savedOrder.length; i++) {
    rankById.putIfAbsent(savedOrder[i], () => i);
  }

  final indexed = <({int index, int rank, T item})>[
    for (var i = 0; i < items.length; i++)
      (
        index: i,
        rank: rankById[getId(items[i])] ?? savedOrder.length,
        item: items[i],
      ),
  ];

  indexed.sort((a, b) {
    final byRank = a.rank.compareTo(b.rank);
    if (byRank != 0) {
      return byRank;
    }
    return a.index.compareTo(b.index);
  });

  return indexed.map((entry) => entry.item).toList();
}

List<String> reorderWithLocks({
  required List<String> currentOrder,
  required int oldIndex,
  required int newIndex,
  required Set<String> lockedIds,
  bool adjustNewIndex = true,
}) {
  if (oldIndex < 0 || oldIndex >= currentOrder.length) {
    return List<String>.of(currentOrder);
  }
  final movedId = currentOrder[oldIndex];
  if (lockedIds.contains(movedId)) {
    return List<String>.of(currentOrder);
  }

  var targetIndex = newIndex;
  if (adjustNewIndex && targetIndex > oldIndex) {
    targetIndex -= 1;
  }
  if (targetIndex < 0) {
    targetIndex = 0;
  } else if (targetIndex >= currentOrder.length) {
    targetIndex = currentOrder.length - 1;
  }
  if (targetIndex == oldIndex) {
    return List<String>.of(currentOrder);
  }

  final unlockedRemaining = <String>[];
  var targetSlot = 0;

  for (var i = 0; i < currentOrder.length; i++) {
    if (i == oldIndex) {
      continue;
    }
    final id = currentOrder[i];
    if (!lockedIds.contains(id)) {
      final isBeforeOrAtTarget =
          oldIndex < targetIndex ? i <= targetIndex : i < targetIndex;
      if (isBeforeOrAtTarget) {
        targetSlot++;
      }
      unlockedRemaining.add(id);
    }
  }

  unlockedRemaining.insert(targetSlot, movedId);

  final result = List<String>.of(currentOrder);
  var unlockedIndex = 0;
  for (var i = 0; i < result.length; i++) {
    if (!lockedIds.contains(result[i])) {
      result[i] = unlockedRemaining[unlockedIndex++];
    }
  }
  return result;
}
