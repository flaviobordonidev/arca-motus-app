import 'package:material_ui/material_ui.dart';

/// Una scatola dello scaffale.
///
/// Se [spineAsset] e [coverAsset] sono indicati, dorso e copertina mostrano
/// quelle immagini (da dichiarare in `pubspec.yaml`, sezione `assets`).
/// Altrimenti viene disegnata una scatola segnaposto con il colore [color].
class ShelfItem {
  const ShelfItem({
    required this.title,
    required this.subtitle,
    required this.series,
    required this.color,
    this.spineAsset,
    this.coverAsset,
  });

  final String title;
  final String subtitle;
  final int series;
  final Color color;
  final String? spineAsset;
  final String? coverAsset;
}

/// Dati di esempio: 12 scatole in 4 serie, da sostituire con quelli reali.
const List<ShelfItem> demoItems = [
  ShelfItem(
    title: 'Aurora',
    subtitle: 'Esempio 01',
    series: 1,
    color: Color(0xFFB9C7F0),
  ),
  ShelfItem(
    title: 'Brezza',
    subtitle: 'Esempio 02',
    series: 1,
    color: Color(0xFFF3D27A),
  ),
  ShelfItem(
    title: 'Corallo',
    subtitle: 'Esempio 03',
    series: 1,
    color: Color(0xFFF2A99B),
  ),
  ShelfItem(
    title: 'Duna',
    subtitle: 'Esempio 04',
    series: 2,
    color: Color(0xFFE6C9A0),
  ),
  ShelfItem(
    title: 'Eclissi',
    subtitle: 'Esempio 05',
    series: 2,
    color: Color(0xFF9C93C9),
  ),
  ShelfItem(
    title: 'Felce',
    subtitle: 'Esempio 06',
    series: 2,
    color: Color(0xFFA9D3A0),
  ),
  ShelfItem(
    title: 'Ghiaccio',
    subtitle: 'Esempio 07',
    series: 3,
    color: Color(0xFFBFE3EC),
  ),
  ShelfItem(
    title: 'Iride',
    subtitle: 'Esempio 08',
    series: 3,
    color: Color(0xFFD9B3E6),
  ),
  ShelfItem(
    title: 'Lava',
    subtitle: 'Esempio 09',
    series: 3,
    color: Color(0xFFE88F6F),
  ),
  ShelfItem(
    title: 'Marea',
    subtitle: 'Esempio 10',
    series: 4,
    color: Color(0xFF8FB8DE),
  ),
  ShelfItem(
    title: 'Nebbia',
    subtitle: 'Esempio 11',
    series: 4,
    color: Color(0xFFC9C6C1),
  ),
  ShelfItem(
    title: 'Onda',
    subtitle: 'Esempio 12',
    series: 4,
    color: Color(0xFF7FC4B8),
  ),
];
