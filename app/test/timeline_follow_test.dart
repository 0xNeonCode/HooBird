// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright 2026. Legal name of the copyright holder is not recorded in this repository.

import 'package:flutter_test/flutter_test.dart';
import 'package:hoobird/ui/timeline_follow.dart';

void main() {
  test('neue Nachrichten vorne werden gezählt', () {
    expect(addedAtNewest(['c', 'b', 'a'], ['e', 'd', 'c', 'b', 'a']), 2);
    expect(addedAtNewest(['c', 'b', 'a'], ['c', 'b', 'a', 'z']), 0);
    expect(addedAtNewest(const [], ['a']), 0);
    expect(addedAtNewest(['x'], ['b', 'a']), 0);
  });

  test('ganz unten heißt: neueste Nachricht sitzt am unteren Rand', () {
    expect(showsNewest([(index: 0, leadingEdge: 0.0), (index: 1, leadingEdge: 0.2)]), isTrue);
    expect(showsNewest([(index: 0, leadingEdge: -0.3), (index: 1, leadingEdge: 0.1)]), isFalse);
    expect(showsNewest([(index: 4, leadingEdge: 0.0)]), isFalse);
    expect(showsNewest(const []), isTrue);
    expect(showsNewest([(index: 0, leadingEdge: -0.02)]), isTrue);
    expect(showsNewest([(index: 0, leadingEdge: -0.021)]), isFalse);
  });

  test('eigene neue Nachricht zählt, eine unveränderte Liste nicht', () {
    expect(addedAtNewest(['b', 'a'], ['b', 'a']), 0);
    expect(addedAtNewest(['b', 'a'], ['c', 'b', 'a']), 1);
  });
}
