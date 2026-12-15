import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:siao/core/images/logo_image_processor.dart';

void main() {
  test('normalizes a white-background image into a trimmed square PNG',
      () async {
    final source = img.Image(width: 120, height: 80, numChannels: 4);
    img.fill(source, color: img.ColorRgba8(255, 255, 255, 255));
    img.fillRect(
      source,
      x1: 40,
      y1: 20,
      x2: 79,
      y2: 59,
      color: img.ColorRgba8(180, 40, 60, 255),
    );
    final input = XFile.fromData(
      img.encodePng(source),
      name: 'logo.png',
      path: 'logo.png',
      mimeType: 'image/png',
    );

    final result = await prepareLogoPng(input);
    final bytes = await result.readAsBytes();
    expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
    final output = img.decodePng(bytes)!;
    expect(output.width, output.height);
    expect(output.width, greaterThanOrEqualTo(43));
    expect(output.width, lessThanOrEqualTo(60));
    final corner = output.getPixel(0, 0);
    expect(corner.a, 0);
    final center = output.getPixel(output.width ~/ 2, output.height ~/ 2);
    expect(center.a, 255);
    expect(center.r, greaterThan(150));
    expect(center.g, lessThan(80));
  });
}
