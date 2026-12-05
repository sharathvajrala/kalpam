import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/features/sannidhanam/pooja_screen.dart';

/// Build 28, founder's small-screen finding (5 Dec 2026): on iPhone
/// SE/mini-class screens the bottom panel's true share of the sanctum view
/// passes the old 0.4 cap; the clamped inset made Unity fit the plate into
/// too tall a band and the deepam row and flower-shower landing zone slid
/// behind the panel.
void main() {
  test('small phone: the true panel share is honored, not clamped to 0.4', () {
    // iPhone SE class: sanctum view ~524pt tall, panel ~260pt with the
    // icon bar, step text and the bottom safe area.
    expect(sanctumBottomInset(260, 524), closeTo(0.496, 0.001));
    expect(sanctumBottomInset(260, 524), greaterThan(0.4));
  });

  test('standard phone: an ordinary panel share passes through', () {
    expect(sanctumBottomInset(150, 750), closeTo(0.2, 0.001));
  });

  test('extreme panel still caps at 0.55 so the plate keeps a band', () {
    expect(sanctumBottomInset(500, 600), 0.55);
  });

  test('degenerate sizes are safe', () {
    expect(sanctumBottomInset(100, 0), 0);
    expect(sanctumBottomInset(0, 600), 0);
  });
}
