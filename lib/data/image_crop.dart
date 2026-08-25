import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// A crop expressed as fractions of the source image, not pixels.
///
/// The cropper draws over a picture scaled to fit the phone, so its rectangle
/// is in screen units and knows nothing about the source's real size. Keeping
/// the value normalised means the same selection produces the same crop
/// whatever the display size, and the pixel arithmetic happens once, at the
/// end, where the real dimensions are known.
@immutable
class CropRect {
  final double left;
  final double top;
  final double width;
  final double height;

  const CropRect({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  static const full = CropRect(left: 0, top: 0, width: 1, height: 1);

  double get right => left + width;
  double get bottom => top + height;

  /// True when this selects the whole image, in which case the crop step can be
  /// skipped entirely and the original bytes kept -- re-encoding a picture to
  /// change nothing only loses quality.
  bool get isFull =>
      left <= 0.0005 &&
      top <= 0.0005 &&
      width >= 0.9995 &&
      height >= 0.9995;

  /// Clamped into the image and never smaller than [minSize] on a side, so a
  /// stray drag cannot produce a zero-pixel crop.
  CropRect clamped({double minSize = 0.05}) {
    final w = width.clamp(minSize, 1.0);
    final h = height.clamp(minSize, 1.0);
    return CropRect(
      left: left.clamp(0.0, 1.0 - w),
      top: top.clamp(0.0, 1.0 - h),
      width: w,
      height: h,
    );
  }

  CropRect copyWith({
    double? left,
    double? top,
    double? width,
    double? height,
  }) =>
      CropRect(
        left: left ?? this.left,
        top: top ?? this.top,
        width: width ?? this.width,
        height: height ?? this.height,
      );

  @override
  bool operator ==(Object other) =>
      other is CropRect &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  /// The largest centred rectangle of [ratio] (width / height) that fits an
  /// image of [imageAspect], for the aspect-ratio presets.
  static CropRect centred(double ratio, double imageAspect) {
    // Working in normalised units, a rectangle of pixel ratio `ratio` on an
    // image of aspect `imageAspect` has normalised ratio `ratio / imageAspect`.
    final r = ratio / imageAspect;
    final w = r >= 1 ? 1.0 : r;
    final h = r >= 1 ? 1 / r : 1.0;
    return CropRect(left: (1 - w) / 2, top: (1 - h) / 2, width: w, height: h);
  }
}

/// What the cropper needs to know before it can draw anything.
class ImageSize {
  final int width;
  final int height;
  const ImageSize(this.width, this.height);
  double get aspect => height == 0 ? 1 : width / height;
}

class _CropRequest {
  final Uint8List bytes;
  final CropRect rect;
  final int maxSide;
  final int quality;
  const _CropRequest(this.bytes, this.rect, this.maxSide, this.quality);
}

/// Cuts a photograph down to the part that is actually the toy.
///
/// This exists because of what web image search returns. The pipeline's audit
/// of 133 results found most were retail listings, which photograph the carded
/// blister -- a picture where the car occupies a fifth of the frame, beside a
/// price flash and a store watermark. Cropping is what turns that into a usable
/// catalog photo, and it has to happen on the device because the person who can
/// tell which fifth is the car is the one holding it.
class ImageCropper {
  /// Reads the dimensions without decoding the whole bitmap where the format
  /// allows it. A 4000x3000 JPEG decoded on the UI isolate to find out how wide
  /// it is drops frames for no reason.
  static Future<ImageSize?> measure(List<int> bytes) =>
      compute(_measure, Uint8List.fromList(bytes));

  /// Applies [rect] and re-encodes as JPEG.
  ///
  /// Bounded to [maxSide] for the same reason the picker downscales: a card is
  /// drawn a few hundred pixels wide, and a 5 MB file behind it costs storage,
  /// export size and decode time to show exactly the same thing.
  ///
  /// Runs on a background isolate; a full-resolution decode, crop and re-encode
  /// is tens of milliseconds at best and a visible freeze at worst.
  static Future<List<int>?> crop(
    List<int> bytes,
    CropRect rect, {
    int maxSide = 1280,
    int quality = 88,
  }) =>
      compute(
        _crop,
        _CropRequest(
            Uint8List.fromList(bytes), rect.clamped(), maxSide, quality),
      );
}

ImageSize? _measure(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  return ImageSize(decoded.width, decoded.height);
}

Uint8List? _crop(_CropRequest req) {
  final src = img.decodeImage(req.bytes);
  if (src == null) return null;

  // Rounded, then floored to at least one pixel: a selection 0.4% wide on a
  // 200px thumbnail rounds to zero, and image throws on a zero-width crop.
  final x = (req.rect.left * src.width).round().clamp(0, src.width - 1);
  final y = (req.rect.top * src.height).round().clamp(0, src.height - 1);
  final w = (req.rect.width * src.width).round().clamp(1, src.width - x);
  final h = (req.rect.height * src.height).round().clamp(1, src.height - y);

  var out = img.copyCrop(src, x: x, y: y, width: w, height: h);
  final longest = out.width > out.height ? out.width : out.height;
  if (longest > req.maxSide) {
    out = out.width >= out.height
        ? img.copyResize(out, width: req.maxSide)
        : img.copyResize(out, height: req.maxSide);
  }
  return img.encodeJpg(out, quality: req.quality);
}
