import 'dart:ui' show SemanticsAction;

import 'package:flo_playlists/ui/track_list.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

const _detail = '/detail/chart/3550';
const _link = 'https://www.music-flo.com/detail/chart/3550';

Future<void> _open(WidgetTester tester, {Size size = const Size(400, 900)}) =>
    pumpApp(
      tester,
      repository: FakeRepository(),
      size: size,
      defaultRoute: _detail,
    );

/// Records Clipboard.setData calls; returns the list of copied texts.
List<String?> _recordClipboard(WidgetTester tester) {
  final copied = <String?>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String?);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return copied;
}

Future<void> _press(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool control = false,
  bool meta = false,
  bool shift = false,
}) async {
  final modifiers = [
    if (control) LogicalKeyboardKey.controlLeft,
    if (meta) LogicalKeyboardKey.metaLeft,
    if (shift) LogicalKeyboardKey.shiftLeft,
  ];
  for (final m in modifiers) {
    await tester.sendKeyDownEvent(m);
  }
  await tester.sendKeyEvent(key);
  for (final m in modifiers.reversed) {
    await tester.sendKeyUpEvent(m);
  }
  await tester.pump();
}

EditableText _searchField(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText));

Finder _row(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(TrackRow));

FocusNode _rowFocus(WidgetTester tester, String title) => tester
    .widget<InkWell>(
      find.descendant(of: _row(title), matching: find.byType(InkWell)),
    )
    .focusNode!;

void main() {
  testWidgets('Ctrl+F focuses search, Esc clears it, then leaves the field', (
    tester,
  ) async {
    await _open(tester);
    expect(_searchField(tester).focusNode.hasFocus, isFalse);

    await _press(tester, LogicalKeyboardKey.keyF, control: true);
    expect(_searchField(tester).focusNode.hasFocus, isTrue);

    await tester.enterText(find.byType(TextField), 'zebra');
    await tester.pump();
    expect(find.text('Hello'), findsNothing);

    await _press(tester, LogicalKeyboardKey.escape);
    expect(_searchField(tester).controller.text, isEmpty);
    expect(find.text('Hello'), findsOneWidget);
    expect(_searchField(tester).focusNode.hasFocus, isTrue);

    await _press(tester, LogicalKeyboardKey.escape);
    expect(_searchField(tester).focusNode.hasFocus, isFalse);

    // Shortcuts keep working after leaving the field.
    await _press(tester, LogicalKeyboardKey.keyF, control: true);
    expect(_searchField(tester).focusNode.hasFocus, isTrue);
  });

  testWidgets('Ctrl+C copies the link, but not from the search field', (
    tester,
  ) async {
    final copied = _recordClipboard(tester);
    await _open(tester);

    await _press(tester, LogicalKeyboardKey.keyC, control: true);
    await settle(tester);
    expect(copied, [_link]);
    expect(find.text('Link copied'), findsOneWidget);

    copied.clear();
    await tester.enterText(find.byType(TextField), 'abc');
    await tester.pump();
    await _press(tester, LogicalKeyboardKey.keyC, control: true);
    await settle(tester);
    expect(copied, isNot(contains(_link)));
  });

  testWidgets('macOS uses Cmd and shows a permanent scrollbar', (tester) async {
    final copied = _recordClipboard(tester);
    await _open(tester, size: const Size(1400, 900));

    final scrollbar = tester.widget<Scrollbar>(
      find.ancestor(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollbar),
      ),
    );
    expect(scrollbar.thumbVisibility, isTrue);
    // Only our scrollbar, not a second one from the scroll behavior.
    expect(
      find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollbar),
      ),
      findsNothing,
    );

    await _press(tester, LogicalKeyboardKey.keyF, control: true);
    expect(_searchField(tester).focusNode.hasFocus, isFalse);
    await _press(tester, LogicalKeyboardKey.keyF, meta: true);
    expect(_searchField(tester).focusNode.hasFocus, isTrue);

    await _press(tester, LogicalKeyboardKey.escape);
    await _press(tester, LogicalKeyboardKey.keyC, meta: true);
    await settle(tester);
    expect(copied, [_link]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('phone platforms keep the default scrollbar behavior', (
    tester,
  ) async {
    await _open(tester);
    expect(
      find.ancestor(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollbar),
      ),
      findsNothing,
    );
  });

  testWidgets('right click on a row opens a menu that copies the title', (
    tester,
  ) async {
    final copied = _recordClipboard(tester);
    await _open(tester, size: const Size(1400, 900));

    await tester.tap(find.text('Hello'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Copy title'), findsOneWidget);

    await tester.tap(find.text('Copy title'));
    await settle(tester);
    expect(copied, ['Hello']);
    expect(find.text('Title copied'), findsOneWidget);
    expect(find.text('Copy title'), findsNothing);
  });

  testWidgets('copy failures show an error snack, not the success one', (
    tester,
  ) async {
    failClipboard(tester);
    await _open(tester, size: const Size(1400, 900));

    await _press(tester, LogicalKeyboardKey.keyC, control: true);
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text("Couldn't copy to the clipboard"), findsOneWidget);
    expect(find.text('Link copied'), findsNothing);

    await tester.tap(find.text('Hello'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy title'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text("Couldn't copy to the clipboard"), findsOneWidget);
    expect(find.text('Title copied'), findsNothing);
  });

  testWidgets('long press on a row opens the same menu', (tester) async {
    await _open(tester);
    await tester.longPress(find.text('Again'));
    await tester.pumpAndSettle();
    expect(find.text('Copy title'), findsOneWidget);
  });

  testWidgets('keyboard: arrows move between rows, Ctrl+C copies the '
      'focused title, Shift+F10 opens the menu', (tester) async {
    final copied = _recordClipboard(tester);
    await _open(tester, size: const Size(1400, 900));

    _rowFocus(tester, '이 밤을 빌려 말해요').requestFocus();
    await tester.pump();

    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(_rowFocus(tester, 'Hello').hasPrimaryFocus, isTrue);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(_rowFocus(tester, '겨울잠').hasPrimaryFocus, isTrue);
    await _press(tester, LogicalKeyboardKey.arrowUp);
    expect(_rowFocus(tester, 'Hello').hasPrimaryFocus, isTrue);

    await _press(tester, LogicalKeyboardKey.keyC, control: true);
    await settle(tester);
    expect(copied, ['Hello']);

    await _press(tester, LogicalKeyboardKey.f10, shift: true);
    await tester.pumpAndSettle();
    expect(find.text('Copy title'), findsOneWidget);
    await _press(tester, LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Copy title'), findsNothing);
    // Focus goes back to the row the menu was opened from.
    expect(_rowFocus(tester, 'Hello').hasPrimaryFocus, isTrue);
  });

  testWidgets('hovering a row paints the hover highlight', (tester) async {
    await _open(tester, size: const Size(1400, 900));
    final element = tester.element(find.text('Hello'));
    final ink = Material.of(element) as RenderObject;
    final hover = Theme.of(element).hoverColor;
    expect(ink, isNot(paints..rect(color: hover)));

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('Hello')));
    await tester.pumpAndSettle();
    expect(ink, paints..rect(color: hover));
  });

  testWidgets('row keeps its merged label and gains a long press action', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _open(tester);
    final row = find.bySemanticsLabel(RegExp('^Rank 2, down 2 places, Hello'));
    expect(row, findsOneWidget);
    final node = tester.getSemantics(row);
    expect(node.getSemanticsData().hasAction(SemanticsAction.longPress), true);
    handle.dispose();
  });
}
