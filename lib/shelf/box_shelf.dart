import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'mask_line.dart';
import 'shelf_item.dart';

/// Scaffale di scatole 3D che si scorre con il dito.
///
/// - Le scatole laterali mostrano il dorso; quella centrale ruota e mostra
///   la copertina.
/// - Trascinando, lo scaffale segue il dito; al rilascio si aggancia alla
///   scatola più vicina con una frenata morbida.
/// - Le frecce avanzano di una scatola (accelerazione, tratto costante,
///   frenata); più tocchi rapidi si accodano.
/// - Toccando un dorso, quella scatola viene portata al centro; toccando la
///   copertina centrale viene chiamato [onOpen].
/// - Lo scaffale è infinito: dopo l'ultima scatola ricompare la prima.
class BoxShelf extends StatefulWidget {
  const BoxShelf({
    super.key,
    required this.items,
    this.initialIndex = 0,
    this.onOpen,
  }) : assert(items.length > 0);

  final List<ShelfItem> items;
  final int initialIndex;
  final ValueChanged<ShelfItem>? onOpen;

  @override
  State<BoxShelf> createState() => _BoxShelfState();
}

/// Uno spostamento animato da [from] a [to] (in "scatole").
class _Travel {
  _Travel(this.from, this.to, this.duration);
  double from;
  double to;
  final double duration;
  double elapsed = 0;
}

/// Una faccia (dorso o copertina) pronta da disegnare.
class _Face {
  _Face({
    required this.virtualIndex,
    required this.item,
    required this.isCover,
    required this.matrix,
    required this.size,
    required this.shade,
    required this.focus,
    required this.quad,
    required this.depth,
    required this.order,
  });

  final int virtualIndex;
  final ShelfItem item;
  final bool isCover;
  final Matrix4 matrix;
  final Size size;
  final double shade;
  final double focus; // 1 = scatola al centro, 0 = di lato
  final List<Offset> quad; // angoli proiettati sullo schermo
  final double depth; // più alto = più vicino a chi guarda
  final double order; // distanza dal centro: più alto = disegnato prima
}

class _BoxShelfState extends State<BoxShelf>
    with SingleTickerProviderStateMixin {
  static const _arrowSeconds = 0.75;
  static const _perspective = 2200.0;
  static const _tilt = -4.5 * math.pi / 180;

  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastTick = Duration.zero;

  // _s = posizione attuale, _t = posizione obiettivo, misurate in scatole.
  late double _s;
  late double _t;
  _Travel? _travel;
  final List<int> _queue = [];

  bool _dragging = false;
  double _dragStartX = 0;
  double _dragStartT = 0;

  late int _active;
  int _direction = 1;
  bool _reduceMotion = false;

  // Misure calcolate a ogni layout.
  double _h = 0, _ws = 0, _d = 0, _gap = 0;
  Size _shelfSize = Size.zero;
  List<_Face> _faces = const [];

  int get _n => widget.items.length;

  @override
  void initState() {
    super.initState();
    _active = widget.initialIndex % _n;
    _s = _t = (_n + _active).toDouble();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- moto

  static double _smooth(double x) {
    x = x.clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }

  static double _easeK(double k, double dt) => 1 - math.exp(-k * dt);

  /// Accelerazione e frenata brevi con un tratto centrale costante.
  static double _arrowProgress(double p) {
    const ramp = .16;
    if (p < ramp) return p * p / (2 * ramp * (1 - ramp));
    if (p > 1 - ramp) return 1 - (1 - p) * (1 - p) / (2 * ramp * (1 - ramp));
    return (p - ramp / 2) / (1 - ramp);
  }

  /// Distanza (con segno) della copia [v] dalla posizione attuale.
  /// Ci sono 3 copie di ogni scatola per ottenere lo scorrimento infinito.
  double _relative(int v) => (v - _s + 1.5 * _n) % (3 * _n) - 1.5 * _n;

  void _wake() {
    if (!_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _lastTick = elapsed;
    final previous = _s;

    if (_travel != null) {
      _advanceTravel(dt);
    } else {
      _s = _reduceMotion
          ? _t
          : _s + (_t - _s) * _easeK(_dragging ? 18 : 8.2, dt);
      if ((_t - _s).abs() < .002) _s = _t;
    }

    // Riporta i numeri vicino allo zero senza effetti visibili.
    if (_s.abs() > 4 * _n) {
      final shift = (_s / _n).truncate() * _n;
      _s -= shift;
      _t -= shift;
      _travel
        ?..from -= shift
        ..to -= shift;
    }

    final index = _s.round() % _n;
    if (index != _active) {
      final sign = (_s - previous).sign != 0
          ? (_s - previous).sign
          : ((_t - _s).sign != 0 ? (_t - _s).sign : 1.0);
      _direction = sign.toInt();
      _active = index;
    }

    setState(() {});
    if (_travel == null && !_dragging && _s == _t) _ticker.stop();
  }

  void _advanceTravel(double dt) {
    final a = _travel!;
    a.elapsed += dt;
    final p = (a.elapsed / a.duration).clamp(0.0, 1.0);
    _s = a.from + (a.to - a.from) * _arrowProgress(p);
    if (p == 1) {
      _s = _t = a.to;
      _travel = null;
      if (_queue.isNotEmpty) {
        _startTravel((_s.round() + _queue.removeAt(0)).toDouble());
      }
    }
  }

  void _cancelTravel() {
    if (_travel != null || _queue.isNotEmpty) {
      _travel = null;
      _queue.clear();
      _t = _s;
    }
  }

  void _startTravel(double destination, {bool lateral = false}) {
    final distance = (destination - _s).abs();
    if (distance < .001) {
      _s = _t = destination;
      _travel = null;
      return;
    }
    final duration = lateral
        ? math.min(1.35, .25 + .29 * distance)
        : _arrowSeconds * math.max(1, distance);
    _travel = _Travel(_s, destination, duration);
    _t = destination;
    _wake();
  }

  /// Avanza (1) o arretra (-1) di una scatola.
  void _step(int dir) {
    if (_dragging) return;
    if (_travel != null) {
      if (_queue.length < 24) _queue.add(dir);
      return;
    }
    _startTravel((_s.round() + dir).toDouble());
  }

  void _travelTo(double destination) {
    if (_dragging) return;
    _cancelTravel();
    _startTravel(destination, lateral: true);
  }

  /// Porta al centro la scatola [index] per la via più breve.
  void _jumpTo(int index) {
    _cancelTravel();
    final base = _t.round();
    final half = _n ~/ 2;
    final delta = (index - base % _n + half) % _n - half;
    _t = (base + delta).toDouble();
    _wake();
  }

  // ------------------------------------------------------------ gesti

  void _onDragStart(DragStartDetails d) {
    _cancelTravel();
    _dragging = true;
    _dragStartX = d.globalPosition.dx;
    _dragStartT = _s;
    _wake();
  }

  void _onDragUpdate(DragUpdateDetails d) {
    final dx = d.globalPosition.dx - _dragStartX;
    _t = _dragStartT - dx / (_ws + _gap);
    _wake();
  }

  void _onDragEnd([Object? _]) {
    if (!_dragging) return;
    _dragging = false;
    _t = _t.roundToDouble();
    _wake();
  }

  void _onTapUp(TapUpDetails details) {
    final p =
        details.localPosition -
        Offset(_shelfSize.width / 2, _shelfSize.height / 2);
    // Dalla faccia più vicina a quella più lontana.
    for (final face in _faces.reversed) {
      if (!_contains(face.quad, p)) continue;
      final r = _relative(face.virtualIndex);
      if (_travel == null && r.abs() < .5 && (_t - _s).abs() < .4) {
        widget.onOpen?.call(face.item);
      } else {
        _travelTo((_s + r).roundToDouble());
      }
      return;
    }
  }

  // --------------------------------------------------------- geometria

  /// Proietta il punto (x, y, 0) con la matrice [m], prospettiva compresa.
  static Offset _project(Matrix4 m, double x, double y) {
    final s = m.storage;
    final w = s[3] * x + s[7] * y + s[15];
    return Offset(
      (s[0] * x + s[4] * y + s[12]) / w,
      (s[1] * x + s[5] * y + s[13]) / w,
    );
  }

  static double _signedArea(List<Offset> q) {
    var a = 0.0;
    for (var i = 0; i < q.length; i++) {
      final p1 = q[i], p2 = q[(i + 1) % q.length];
      a += p1.dx * p2.dy - p2.dx * p1.dy;
    }
    return a / 2;
  }

  static bool _contains(List<Offset> q, Offset p) {
    for (var i = 0; i < q.length; i++) {
      final a = q[i], b = q[(i + 1) % q.length];
      final cross =
          (b.dx - a.dx) * (p.dy - a.dy) - (b.dy - a.dy) * (p.dx - a.dx);
      if (cross < 0) return false;
    }
    return true;
  }

  void _measure(Size screen) {
    // Stesse proporzioni dell'HTML: più grande su schermi larghi.
    _h = screen.width < 768
        ? math.min(screen.width * .60, screen.height * .40)
        : math.min(screen.height * .46, screen.width * .31);
    _ws = _h * .22; // larghezza del dorso
    _d = _h * .46; // larghezza della copertina (profondità della scatola)
    _gap = _h * .03;
  }

  List<_Face> _layoutFaces(double width) {
    final faces = <_Face>[];
    final perspective = Matrix4.identity()..setEntry(3, 2, -1 / _perspective);

    for (var v = 0; v < 3 * _n; v++) {
      final r = _relative(v);
      final abs = r.abs();
      final push = abs < 1
          ? (r + math.sin(math.pi * r) / math.pi) / 2
          : r.sign * .5;
      final x = r * (_ws + _gap) + (_d - _ws + 1.6 * _gap) * push;
      if (x.abs() > width / 2 + 1.5 * _d) continue;

      final o = _smooth(1 - abs); // 1 = al centro, 0 = di lato
      final y = -o * .025 * _h;
      final z = o * .2 * _h;
      final base = perspective.clone()
        ..multiply(Matrix4.translationValues(x, y, z))
        ..multiply(Matrix4.rotationZ(_tilt * o))
        ..multiply(Matrix4.rotationY(-math.pi / 2 * o));

      final item = widget.items[v % _n];
      void add(bool isCover, Matrix4 m, Size size, double shade) {
        final hw = size.width / 2, hh = size.height / 2;
        final quad = [
          _project(m, -hw, -hh),
          _project(m, hw, -hh),
          _project(m, hw, hh),
          _project(m, -hw, hh),
        ];
        if (_signedArea(quad) <= 0) return; // faccia girata: non si vede
        faces.add(
          _Face(
            virtualIndex: v,
            item: item,
            isCover: isCover,
            matrix: m,
            size: size,
            shade: shade,
            focus: o,
            quad: quad,
            depth: m.storage[14],
            order: abs,
          ),
        );
      }

      add(
        false,
        base.clone()..multiply(Matrix4.translationValues(0, 0, _d / 2)),
        Size(_ws, _h),
        o * .55,
      );
      add(
        true,
        base.clone()
          ..multiply(Matrix4.rotationY(math.pi / 2))
          ..multiply(Matrix4.translationValues(0, 0, _ws / 2)),
        Size(_d, _h),
        (1 - o) * .5,
      );
    }

    // Prima le scatole lontane dal centro, poi le facce più arretrate.
    faces.sort((a, b) {
      final byOrder = b.order.compareTo(a.order);
      return byOrder != 0 ? byOrder : a.depth.compareTo(b.depth);
    });
    return faces;
  }

  // ----------------------------------------------------------- disegno

  Widget _buildFace(_Face f) {
    final content = f.isCover ? _cover(f.item, f.size) : _spine(f.item, f.size);
    return Transform(
      alignment: Alignment.center,
      transform: f.matrix,
      child: SizedBox.fromSize(
        size: f.size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            boxShadow: [
              // L'ombra della copertina compare solo quando la scatola è
              // al centro: di lato finirebbe sotto i dorsi vicini.
              f.isCover
                  ? BoxShadow(
                      color: const Color(0xFF140F0A)
                          .withValues(alpha: .26 * f.focus),
                      offset: Offset(0, 20),
                      blurRadius: 17,
                    )
                  : const BoxShadow(
                      color: Color(0x1F221C2C),
                      offset: Offset(0, 11),
                      blurRadius: 9,
                    ),
            ],
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              content,
              if (f.shade > .001)
                ColoredBox(color: Colors.black.withValues(alpha: f.shade)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _spine(ShelfItem item, Size size) {
    if (item.spineAsset != null) {
      return Image.asset(item.spineAsset!, fit: BoxFit.cover);
    }
    final number = widget.items.indexOf(item) + 1;
    return ColoredBox(
      color: item.color,
      child: Padding(
        padding: EdgeInsets.symmetric(
          vertical: size.height * .05,
          horizontal: size.width * .12,
        ),
        child: Column(
          children: [
            FittedBox(
              child: Text(
                number.toString().padLeft(2, '0'),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1C1A22),
                ),
              ),
            ),
            SizedBox(height: size.height * .04),
            Expanded(
              child: RotatedBox(
                quarterTurns: 1,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    item.title.toUpperCase(),
                    style: const TextStyle(
                      letterSpacing: 2,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1C1A22),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cover(ShelfItem item, Size size) {
    if (item.coverAsset != null) {
      return Image.asset(item.coverAsset!, fit: BoxFit.cover);
    }
    final number = widget.items.indexOf(item) + 1;
    const ink = Color(0xFF1C1A22);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(item.color, Colors.white, .45)!, item.color],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(size.width * .1),
        child: Column(
          children: [
            FittedBox(
              child: Text(
                'SERIE ${item.series}',
                style: const TextStyle(letterSpacing: 2, color: ink),
              ),
            ),
            Expanded(
              child: FittedBox(
                child: Text(
                  number.toString().padLeft(2, '0'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w300,
                    color: ink,
                  ),
                ),
              ),
            ),
            FittedBox(
              child: Text(
                item.title,
                style: const TextStyle(fontWeight: FontWeight.w600, color: ink),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    final theme = Theme.of(context);
    final screen = MediaQuery.sizeOf(context);
    final item = widget.items[_active];
    final seriesList = {for (final i in widget.items) i.series}.toList()
      ..sort();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : screen.width;
        _measure(Size(width, screen.height));
        _shelfSize = Size(width, _h + 80);
        _faces = _layoutFaces(width);

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Schede delle serie: portano alla prima scatola della serie.
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                ChoiceChip(
                  label: const Text('Tutte'),
                  selected: false,
                  onSelected: (_) => _jumpTo(0),
                ),
                for (final s in seriesList)
                  ChoiceChip(
                    label: Text('Serie $s'),
                    selected: item.series == s,
                    onSelected: (_) =>
                        _jumpTo(widget.items.indexWhere((i) => i.series == s)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            GestureDetector(
              key: const Key('box-shelf'),
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: _onDragStart,
              onHorizontalDragUpdate: _onDragUpdate,
              onHorizontalDragEnd: _onDragEnd,
              onHorizontalDragCancel: _onDragEnd,
              onTapUp: _onTapUp,
              child: SizedBox.fromSize(
                size: _shelfSize,
                child: IgnorePointer(
                  child: Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [for (final f in _faces) _buildFace(f)],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                IconButton(
                  tooltip: 'Precedente',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => _step(-1),
                ),
                Expanded(
                  child: Column(
                    key: const Key('shelf-caption'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MaskLine(
                        text: item.title,
                        direction: _direction,
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 6),
                      MaskLine(
                        text: item.subtitle.toUpperCase(),
                        direction: _direction,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      MaskLine(
                        text: 'SERIE ${item.series}',
                        direction: _direction,
                        style: theme.textTheme.labelSmall?.copyWith(
                          letterSpacing: 1,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Successiva',
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: () => _step(1),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
