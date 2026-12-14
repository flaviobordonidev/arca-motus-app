import 'package:material_ui/material_ui.dart';

import 'shelf/box_shelf.dart';
import 'shelf/shelf_item.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Arca Motus',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      ),
      home: const ShelfScreen(),
    );
  }
}

/// Schermata principale con lo scaffale delle scatole.
class ShelfScreen extends StatelessWidget {
  const ShelfScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Arca Motus')),
      body: Center(
        child: BoxShelf(
          items: demoItems,
          initialIndex: 5,
          onOpen: (item) {
            // Qui in futuro si aprirà la pagina di dettaglio della scatola.
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text('Aperta: ${item.title}')));
          },
        ),
      ),
    );
  }
}
