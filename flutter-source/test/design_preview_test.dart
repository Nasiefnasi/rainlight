import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rainlight_application/controllers/app_controller.dart';
import 'package:rainlight_application/views/design_preview.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Get.testMode = true;
  });
  tearDown(() => Get.reset());
  testWidgets(
    'All bilingual frames have valid destinations and render in the phone viewport',
    (tester) async {
      final p = Get.put(
        PreferencesController(await SharedPreferences.getInstance()),
      );
      tester.view.physicalSize = const Size(393, 930);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final ar in [false, true]) {
        await p.language(ar);
        final book = (await tester.runAsync(() => DesignBook.load(ar)))!;
        expect(book.screens.length, 83);
        void links(Map<String, dynamic> node) {
          final to = node['to'];
          if (to != null && to > 0) {
            expect(book.screens.containsKey('$to'), isTrue);
          }
          for (final child in node['children'] ?? []) {
            links(child);
          }
        }

        for (var i = 1; i <= 83; i++) {
          links(book.screens['$i']['tree']);
          await tester.pumpWidget(
            MaterialApp(
              home: DesignPreview(key: ValueKey('route-$ar-$i'), initial: i),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(ValueKey('$ar-$i')), findsOneWidget);
          expect(find.byType(AppBar), findsNothing);
          expect(find.text(ar ? '٩:٤١' : '9:41'), findsNothing);
          expect(tester.takeException(), isNull, reason: '$ar/$i');
        }
      }
    },
  );
  testWidgets(
    'Select Arabic and English on the layout of the same settings page',
    (t) async {
      final p = Get.put(
        PreferencesController(await SharedPreferences.getInstance()),
      );
      await t.runAsync(
        () => Future.wait([DesignBook.load(false), DesignBook.load(true)]),
      );
      await t.pumpWidget(
        const GetMaterialApp(home: DesignPreview(initial: 44)),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Arabic'));
      await t.pumpAndSettle();
      expect(p.arabic.value, isTrue);
      expect(find.text('اللغة والمظهر'), findsWidgets);
      await t.tap(find.text('الإنجليزية'));
      await t.pumpAndSettle();
      expect(p.arabic.value, isFalse);
    },
  );

  testWidgets(
    'Manager and Attendance fill safe phone bounds and keep actions visible while scrolling',
    (t) async {
      final p = Get.put(
        PreferencesController(await SharedPreferences.getInstance()),
      );
      await t.runAsync(
        () => Future.wait([DesignBook.load(false), DesignBook.load(true)]),
      );
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (final size in [
        const Size(320, 568),
        const Size(393, 852),
        const Size(448, 997),
        const Size(844, 390),
      ]) {
        t.view.physicalSize = size;
        final insets = size.width > size.height
            ? const FakeViewPadding(left: 32, right: 32, bottom: 16)
            : const FakeViewPadding(top: 32, bottom: 24);
        t.view.padding = insets;
        t.view.viewPadding = insets;
        for (final ar in [false, true]) {
          await p.language(ar);
          for (final screen in [6, 38]) {
            await t.pumpWidget(
              MaterialApp(
                home: DesignPreview(
                  key: ValueKey('$size-$ar-$screen'),
                  initial: screen,
                ),
              ),
            );
            await t.pumpAndSettle();
            expect(
              t.getRect(find.byKey(const ValueKey('design-background'))),
              Offset.zero & size,
            );
            final header = t.getRect(
              find.byKey(const ValueKey('design-header')),
            );
            expect(header.left, insets.left);
            expect(header.right, size.width - insets.right);
            expect(header.top, insets.top);
            final footer = find.byKey(const ValueKey('design-footer'));
            final before = t.getRect(footer);
            expect(before.left, insets.left);
            expect(before.right, size.width - insets.right);
            expect(before.bottom, closeTo(size.height - insets.bottom, .01));
            final body = find.byKey(const ValueKey('design-scroll'));
            final bodyBox = t.getRect(body);
            expect(bodyBox.top, closeTo(header.bottom, .01));
            expect(bodyBox.bottom, closeTo(before.top, .01));
            await t.drag(body, const Offset(0, -340));
            await t.pumpAndSettle();
            expect(t.getRect(footer), before);
            expect(t.takeException(), isNull);
            if (screen == 38) {
              await t.tap(
                find
                    .byWidgetPredicate(
                      (w) =>
                          w is Semantics &&
                          w.properties.label ==
                              (ar ? 'تسجيل الحضور' : 'Check in'),
                    )
                    .first,
              );
              await t.pumpAndSettle();
              expect(find.byKey(ValueKey('$ar-56')), findsOneWidget);
            }
          }
        }
      }
    },
  );
}
