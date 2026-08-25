import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../data/image_crop.dart';
import '../theme/app_theme.dart';

/// Which part of the selection a drag is moving.
enum _Grip { move, topLeft, topRight, bottomLeft, bottomRight }

/// Trims a photograph down to the toy before it is stored.
///
/// Opened after a picture is picked or downloaded, when the developer tools
/// have cropping switched on. Returning null means "keep the original" -- both
/// the back button and a selection that was never narrowed take that path, so
/// backing out of the cropper can never lose the photo the user just chose.
class PhotoCropScreen extends StatefulWidget {
  final List<int> bytes;
  final String title;
  final bool es;

  const PhotoCropScreen({
    super.key,
    required this.bytes,
    required this.title,
    required this.es,
  });

  /// Pushes the cropper and resolves to the cropped bytes, or to [bytes]
  /// unchanged if the user backed out or kept the whole frame.
  static Future<List<int>> run(
    BuildContext context, {
    required List<int> bytes,
    required String title,
    required bool es,
  }) async {
    final result = await Navigator.of(context).push<List<int>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PhotoCropScreen(bytes: bytes, title: title, es: es),
      ),
    );
    return result ?? bytes;
  }

  @override
  State<PhotoCropScreen> createState() => _PhotoCropScreenState();
}

class _PhotoCropScreenState extends State<PhotoCropScreen> {
  static const _handleTouch = 34.0;

  late final Uint8List _bytes = Uint8List.fromList(widget.bytes);

  CropRect _rect = CropRect.full;
  ImageSize? _size;
  bool _working = false;

  /// Locked pixel aspect ratio, or null for a free-form selection.
  double? _ratio;
  String _ratioLabel = 'libre';

  _Grip _grip = _Grip.move;
  CropRect _startRect = CropRect.full;
  Offset _startPoint = Offset.zero;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  Future<void> _measure() async {
    final size = await ImageCropper.measure(widget.bytes);
    if (mounted) setState(() => _size = size);
  }

  double get _imageAspect => _size?.aspect ?? 1;

  @override
  Widget build(BuildContext context) {
    final es = widget.es;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(widget.title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: es ? 'Toda la imagen' : 'Whole image',
            onPressed: _working ? null : _reset,
            icon: const Icon(Icons.crop_free),
          ),
          TextButton(
            onPressed: _working ? null : _apply,
            child: Text(
              es ? 'Usar' : 'Use',
              style: const TextStyle(
                  fontWeight: FontWeight.w800, color: AppTheme.pistonGold),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: LayoutBuilder(builder: (context, constraints) {
                final view = _fit(constraints.biggest);
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (d) => _onPanStart(d.localPosition, view),
                  onPanUpdate: (d) => _onPanUpdate(d.localPosition, view),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Center(
                        child: SizedBox(
                          width: view.width,
                          height: view.height,
                          child: Image.memory(_bytes, fit: BoxFit.fill),
                        ),
                      ),
                      CustomPaint(
                        painter: _CropPainter(rect: _rect, view: view),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
          _footer(es),
        ],
      ),
    );
  }

  Widget _footer(bool es) => Container(
        color: AppTheme.surfaceRaised,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                es
                    ? 'Arrastra las esquinas para dejar sólo el coche.'
                    : 'Drag the corners so only the car is left.',
                style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.white.withValues(alpha: 0.55)),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  _ratioChip(es ? 'Libre' : 'Free', null, 'libre'),
                  _ratioChip('1:1', 1, '1:1'),
                  _ratioChip('4:3', 4 / 3, '4:3'),
                  _ratioChip('3:4', 3 / 4, '3:4'),
                ],
              ),
              if (_working) ...[
                const SizedBox(height: 14),
                const LinearProgressIndicator(minHeight: 3),
              ],
            ],
          ),
        ),
      );

  Widget _ratioChip(String label, double? ratio, String id) => ChoiceChip(
        label: Text(label),
        selected: _ratioLabel == id,
        onSelected: _working
            ? null
            : (_) => setState(() {
                  _ratio = ratio;
                  _ratioLabel = id;
                  if (ratio != null) {
                    _rect = CropRect.centred(ratio, _imageAspect).clamped();
                  }
                }),
      );

  void _reset() => setState(() {
        _rect = CropRect.full;
        _ratio = null;
        _ratioLabel = 'libre';
      });

  /// Rectangle the image occupies inside [box], letterboxed to its aspect --
  /// what `BoxFit.contain` would produce, computed rather than inferred so the
  /// overlay lands on the pixels and not on the black bars.
  Rect _fit(Size box) {
    final a = _imageAspect;
    var w = box.width;
    var h = w / a;
    if (h > box.height) {
      h = box.height;
      w = h * a;
    }
    return Rect.fromLTWH((box.width - w) / 2, (box.height - h) / 2, w, h);
  }

  void _onPanStart(Offset point, Rect view) {
    _startRect = _rect;
    _startPoint = point;
    _grip = _gripAt(point, view);
  }

  _Grip _gripAt(Offset p, Rect view) {
    Offset corner(double fx, double fy) =>
        Offset(view.left + fx * view.width, view.top + fy * view.height);

    final candidates = {
      _Grip.topLeft: corner(_rect.left, _rect.top),
      _Grip.topRight: corner(_rect.right, _rect.top),
      _Grip.bottomLeft: corner(_rect.left, _rect.bottom),
      _Grip.bottomRight: corner(_rect.right, _rect.bottom),
    };
    for (final e in candidates.entries) {
      if ((e.value - p).distance <= _handleTouch) return e.key;
    }
    return _Grip.move;
  }

  void _onPanUpdate(Offset point, Rect view) {
    if (view.width <= 0 || view.height <= 0) return;
    final dx = (point.dx - _startPoint.dx) / view.width;
    final dy = (point.dy - _startPoint.dy) / view.height;

    setState(() {
      if (_grip == _Grip.move) {
        _rect = _startRect
            .copyWith(
              left: _startRect.left + dx,
              top: _startRect.top + dy,
            )
            .clamped();
        return;
      }
      _rect = _resize(dx, dy);
    });
  }

  /// Moves one corner, keeping the opposite one pinned.
  ///
  /// With a ratio locked the height is derived from the width rather than both
  /// following the finger, because a corner drag has two degrees of freedom and
  /// a locked ratio only allows one. Width wins: it is the axis the drag is
  /// usually longer along.
  CropRect _resize(double dx, double dy) {
    var left = _startRect.left;
    var top = _startRect.top;
    var right = _startRect.right;
    var bottom = _startRect.bottom;

    switch (_grip) {
      case _Grip.topLeft:
        left += dx;
        top += dy;
        break;
      case _Grip.topRight:
        right += dx;
        top += dy;
        break;
      case _Grip.bottomLeft:
        left += dx;
        bottom += dy;
        break;
      case _Grip.bottomRight:
        right += dx;
        bottom += dy;
        break;
      case _Grip.move:
        break;
    }

    const min = 0.05;
    left = left.clamp(0.0, 1.0);
    top = top.clamp(0.0, 1.0);
    right = right.clamp(0.0, 1.0);
    bottom = bottom.clamp(0.0, 1.0);
    var w = (right - left).clamp(min, 1.0);
    var h = (bottom - top).clamp(min, 1.0);

    final ratio = _ratio;
    if (ratio != null) {
      // A pixel ratio becomes this ratio in normalised units once the image's
      // own aspect is divided out.
      final r = ratio / _imageAspect;
      h = (w / r).clamp(min, 1.0);
      w = h * r;
    }

    // Anchor whichever corner was not being dragged.
    final anchorLeft = _grip == _Grip.topLeft || _grip == _Grip.bottomLeft;
    final anchorTop = _grip == _Grip.topLeft || _grip == _Grip.topRight;
    final x = anchorLeft ? _startRect.right - w : _startRect.left;
    final y = anchorTop ? _startRect.bottom - h : _startRect.top;

    return CropRect(left: x, top: y, width: w, height: h).clamped(minSize: min);
  }

  Future<void> _apply() async {
    // Nothing was narrowed, so hand back the original bytes rather than a
    // JPEG re-encode of them.
    if (_rect.isFull) {
      Navigator.of(context).pop<List<int>>(widget.bytes);
      return;
    }
    setState(() => _working = true);
    final cropped = await ImageCropper.crop(widget.bytes, _rect);
    if (!mounted) return;
    if (cropped == null) {
      setState(() => _working = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(widget.es
            ? 'No se pudo recortar esta imagen'
            : 'Could not crop this image'),
      ));
      return;
    }
    Navigator.of(context).pop<List<int>>(cropped);
  }
}

/// Dims everything outside the selection and draws the handles.
class _CropPainter extends CustomPainter {
  final CropRect rect;
  final Rect view;

  const _CropPainter({required this.rect, required this.view});

  @override
  void paint(Canvas canvas, Size size) {
    final sel = Rect.fromLTWH(
      view.left + rect.left * view.width,
      view.top + rect.top * view.height,
      rect.width * view.width,
      rect.height * view.height,
    );

    // Even-odd over the whole canvas: one path, so the dimming is uniform and
    // there is no seam where two rectangles meet.
    final shade = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(sel);
    canvas.drawPath(shade, Paint()..color = Colors.black.withValues(alpha: 0.62));

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = Colors.white.withValues(alpha: 0.9);
    canvas.drawRect(sel, line);

    // Thirds, the standard framing aid.
    final thin = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.white.withValues(alpha: 0.28);
    for (var i = 1; i < 3; i++) {
      final x = sel.left + sel.width * i / 3;
      final y = sel.top + sel.height * i / 3;
      canvas.drawLine(Offset(x, sel.top), Offset(x, sel.bottom), thin);
      canvas.drawLine(Offset(sel.left, y), Offset(sel.right, y), thin);
    }

    final handle = Paint()..color = AppTheme.pistonGold;
    for (final c in [sel.topLeft, sel.topRight, sel.bottomLeft, sel.bottomRight]) {
      canvas.drawCircle(c, 9, handle);
      canvas.drawCircle(c, 9, line);
    }
  }

  @override
  bool shouldRepaint(_CropPainter old) =>
      old.rect != rect || old.view != view;
}
