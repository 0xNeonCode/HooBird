// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright 2026. Legal name of the copyright holder is not recorded in this repository.

/// Ids are newest first, as shown in the reversed chat list.
/// Returns how many items were added in front of the previous newest item.
/// Zero when nothing was added or the previous newest item is gone.
int addedAtNewest(List<String> before, List<String> after) {
  if (before.isEmpty || after.isEmpty) return 0;
  final index = after.indexOf(before.first);
  return index < 0 ? 0 : index;
}

/// Index 0 is the newest message at the bottom of the reversed list.
/// Leading edges are fractions of the viewport, measured from the bottom.
bool showsNewest(Iterable<({int index, double leadingEdge})> positions) {
  for (final position in positions) {
    if (position.index == 0) return position.leadingEdge >= -0.02;
  }
  return positions.isEmpty;
}
