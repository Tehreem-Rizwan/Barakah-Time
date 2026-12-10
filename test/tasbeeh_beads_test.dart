import 'package:barakah_time/presentation/pages/tasbeeh_page.dart';
import 'package:flutter_test/flutter_test.dart';

TasbeehBeads beads(int count, int target) =>
    TasbeehBeads(TasbeehProgress(count, target));

List<int> litBeads(TasbeehBeads b) => [
  for (var i = 0; i < b.beads; i++)
    if (b.isLit(i)) i,
];

void main() {
  test('ring has one bead per dhikr up to 33', () {
    expect(beads(0, 33).beads, 33);
    expect(beads(0, 7).beads, 7);
    expect(beads(0, 100).beads, 33);
  });

  test('nothing lit before the first count', () {
    expect(litBeads(beads(0, 33)), isEmpty);
    expect(beads(0, 33).topBead, 0);
  });

  test('each count lights the bead that passed the top', () {
    expect(litBeads(beads(1, 33)), [0]);
    expect(beads(1, 33).topBead, 1);
    expect(litBeads(beads(3, 33)), [0, 1, 2]);
  });

  test('a full round lights every bead, the next count starts again', () {
    expect(litBeads(beads(33, 33)).length, 33);
    expect(litBeads(beads(34, 33)), [0]);
  });

  test('targets longer than the ring go round it again', () {
    // 99: bead 34 of the round is the first bead of the second lap.
    expect(litBeads(beads(34, 99)), [0]);
    expect(litBeads(beads(66, 99)).length, 33);
    // 100: last dhikr of the round is one bead on the fourth lap.
    expect(litBeads(beads(100, 100)), [0]);
    expect(litBeads(beads(101, 100)), [1]);
  });
}
