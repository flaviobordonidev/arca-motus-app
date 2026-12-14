import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arca_motus/main.dart';
import 'package:arca_motus/shelf/shelf_item.dart';

Finder captionTitle(String text) => find.descendant(
  of: find.byKey(const Key('shelf-caption')),
  matching: find.text(text),
);

void main() {
  testWidgets('Le frecce spostano lo scaffale di una scatola', (tester) async {
    await tester.pumpWidget(const MyApp());
    expect(captionTitle(demoItems[5].title), findsOneWidget);

    await tester.tap(find.byTooltip('Successiva'));
    await tester.pumpAndSettle();
    expect(captionTitle(demoItems[6].title), findsOneWidget);

    await tester.tap(find.byTooltip('Precedente'));
    await tester.tap(find.byTooltip('Precedente'));
    await tester.pumpAndSettle();
    expect(captionTitle(demoItems[4].title), findsOneWidget);
  });

  testWidgets('Trascinando a sinistra si avanza e si aggancia', (tester) async {
    await tester.pumpWidget(const MyApp());
    // Schermo di test 800x600: una scatola = 62 pixel di trascinamento.
    await tester.drag(
      find.byKey(const Key('box-shelf')),
      const Offset(-190, 0),
    );
    await tester.pumpAndSettle();
    expect(captionTitle(demoItems[8].title), findsOneWidget);
  });

  testWidgets('Dopo l\'ultima scatola ricompare la prima', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('Serie 4'));
    await tester.pumpAndSettle();
    expect(captionTitle(demoItems[9].title), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('Successiva'));
      await tester.pumpAndSettle();
    }
    expect(captionTitle(demoItems[0].title), findsOneWidget);
  });
}
