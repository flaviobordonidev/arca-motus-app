import 'package:material_ui/material_ui.dart';

/// Riga di testo che, quando cambia, fa uscire la vecchia scritta e
/// entrare la nuova scorrendo in verticale dentro una "maschera".
/// [direction] = 1 la nuova entra dal basso, -1 dall'alto.
class MaskLine extends StatefulWidget {
  const MaskLine({
    super.key,
    required this.text,
    required this.direction,
    this.style,
  });

  final String text;
  final int direction;
  final TextStyle? style;

  @override
  State<MaskLine> createState() => _MaskLineState();
}

class _MaskLineState extends State<MaskLine>
    with SingleTickerProviderStateMixin {
  static const _curve = Cubic(.2, .8, .2, 1);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
    value: 1,
  );
  String? _oldText;

  @override
  void didUpdateWidget(MaskLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _oldText = oldWidget.text;
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _line(String text) => Text(
    text,
    style: widget.style,
    textAlign: TextAlign.center,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
  );

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _curve.transform(_controller.value);
        final dir = widget.direction.toDouble();
        return ClipRect(
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (_oldText != null && _controller.value < 1)
                FractionalTranslation(
                  translation: Offset(0, -dir * 1.05 * t),
                  child: _line(_oldText!),
                ),
              FractionalTranslation(
                translation: Offset(0, dir * 1.05 * (1 - t)),
                child: _line(widget.text),
              ),
            ],
          ),
        );
      },
    );
  }
}
