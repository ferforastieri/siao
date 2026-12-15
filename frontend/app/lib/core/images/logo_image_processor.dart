import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

/// Normaliza a logo da família: recorta o fundo liso conectado às bordas,
/// remove margens transparentes e centraliza em um PNG quadrado com alpha.
Future<XFile> prepareLogoPng(XFile file) async {
  final bytes = await file.readAsBytes();
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('Não foi possível ler a imagem enviada.');
  }
  var image = decoded.convert(numChannels: 4);
  const maxSide = 512;
  if (image.width > maxSide || image.height > maxSide) {
    final scale = maxSide / math.max(image.width, image.height);
    image = img.copyResize(
      image,
      width: math.max(1, (image.width * scale).round()),
      height: math.max(1, (image.height * scale).round()),
      interpolation: img.Interpolation.cubic,
    );
  }
  final width = image.width;
  final height = image.height;
  final rgba = image.getBytes(order: img.ChannelOrder.rgba);
  final total = width * height;

  var hasTransparency = false;
  for (var i = 3; i < rgba.length; i += 4) {
    if (rgba[i] < 250) {
      hasTransparency = true;
      break;
    }
  }

  if (!hasTransparency) {
    _removeFlatBackground(rgba, width, height, total);
  }

  var minX = width;
  var minY = height;
  var maxX = -1;
  var maxY = -1;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final alpha = rgba[(y * width + x) * 4 + 3];
      if (alpha <= 24) continue;
      if (x < minX) minX = x;
      if (y < minY) minY = y;
      if (x > maxX) maxX = x;
      if (y > maxY) maxY = y;
    }
  }
  if (maxX < minX || maxY < minY) {
    throw const FormatException('A imagem enviada está vazia.');
  }

  final croppedWidth = maxX - minX + 1;
  final croppedHeight = maxY - minY + 1;
  final normalized = img.Image.fromBytes(
    width: width,
    height: height,
    bytes: rgba.buffer,
    bytesOffset: rgba.offsetInBytes,
    numChannels: 4,
  );
  final cropped = img.copyCrop(
    normalized,
    x: minX,
    y: minY,
    width: croppedWidth,
    height: croppedHeight,
  );

  final side = (math.max(croppedWidth, croppedHeight) * 1.08).ceil();
  final canvas = img.Image(width: side, height: side, numChannels: 4);
  img.fill(canvas, color: img.ColorRgba8(0, 0, 0, 0));
  img.compositeImage(
    canvas,
    cropped,
    dstX: ((side - croppedWidth) / 2).round(),
    dstY: ((side - croppedHeight) / 2).round(),
    blend: img.BlendMode.direct,
  );
  final png = img.encodePng(canvas, level: 6);
  return XFile.fromData(
    Uint8List.fromList(png),
    name: 'family-logo.png',
    path: 'family-logo.png',
    mimeType: 'image/png',
  );
}

void _removeFlatBackground(
  Uint8List rgba,
  int width,
  int height,
  int total,
) {
  int offset(int x, int y) => (y * width + x) * 4;

  final samples = <List<int>>[
    [rgba[offset(0, 0)], rgba[offset(0, 0) + 1], rgba[offset(0, 0) + 2]],
    [
      rgba[offset(width - 1, 0)],
      rgba[offset(width - 1, 0) + 1],
      rgba[offset(width - 1, 0) + 2],
    ],
    [
      rgba[offset(0, height - 1)],
      rgba[offset(0, height - 1) + 1],
      rgba[offset(0, height - 1) + 2],
    ],
    [
      rgba[offset(width - 1, height - 1)],
      rgba[offset(width - 1, height - 1) + 1],
      rgba[offset(width - 1, height - 1) + 2],
    ],
  ];
  var bgR = 0;
  var bgG = 0;
  var bgB = 0;
  for (final sample in samples) {
    bgR += sample[0];
    bgG += sample[1];
    bgB += sample[2];
  }
  bgR = (bgR / samples.length).round();
  bgG = (bgG / samples.length).round();
  bgB = (bgB / samples.length).round();

  var spread = 0;
  for (final sample in samples) {
    spread = math.max(
      spread,
      math.max(
        (sample[0] - bgR).abs(),
        math.max((sample[1] - bgG).abs(), (sample[2] - bgB).abs()),
      ),
    );
  }
  if (spread > 64) return;

  final tolerance = 58;
  final toleranceSquared = tolerance * tolerance;
  final mask = Uint8List(total);
  final queue = Int32List(total);
  var head = 0;
  var tail = 0;

  void tryAdd(int x, int y) {
    final pixel = y * width + x;
    if (mask[pixel] == 1) return;
    final index = pixel * 4;
    final dr = rgba[index] - bgR;
    final dg = rgba[index + 1] - bgG;
    final db = rgba[index + 2] - bgB;
    if (dr * dr + dg * dg + db * db > toleranceSquared) return;
    mask[pixel] = 1;
    queue[tail++] = pixel;
  }

  for (var x = 0; x < width; x++) {
    tryAdd(x, 0);
    tryAdd(x, height - 1);
  }
  for (var y = 0; y < height; y++) {
    tryAdd(0, y);
    tryAdd(width - 1, y);
  }
  while (head < tail) {
    final pixel = queue[head++];
    final x = pixel % width;
    final y = pixel ~/ width;
    if (x > 0) tryAdd(x - 1, y);
    if (x < width - 1) tryAdd(x + 1, y);
    if (y > 0) tryAdd(x, y - 1);
    if (y < height - 1) tryAdd(x, y + 1);
  }

  final edgeTolerance = tolerance * 1.5;
  final edgeToleranceSquared = edgeTolerance * edgeTolerance;
  for (var pixel = 0; pixel < total; pixel++) {
    if (mask[pixel] == 1) {
      rgba[pixel * 4 + 3] = 0;
      continue;
    }
    final x = pixel % width;
    final y = pixel ~/ width;
    final touchesBackground = (x > 0 && mask[pixel - 1] == 1) ||
        (x < width - 1 && mask[pixel + 1] == 1) ||
        (y > 0 && mask[pixel - width] == 1) ||
        (y < height - 1 && mask[pixel + width] == 1);
    if (!touchesBackground) continue;
    final index = pixel * 4;
    final dr = rgba[index] - bgR;
    final dg = rgba[index + 1] - bgG;
    final db = rgba[index + 2] - bgB;
    final distanceSquared = dr * dr + dg * dg + db * db;
    if (distanceSquared >= edgeToleranceSquared) continue;
    final factor = (math.sqrt(distanceSquared) / edgeTolerance).clamp(0.0, 1.0);
    rgba[index + 3] = (255 * factor).round();
  }
}
