// Run from the Flutter project root with dart run tool/build_icons.dart.
import 'dart:convert';
import 'dart:io';

import 'package:image/image.dart' as img;

void main() {
  // The flower sits above the wordmark in both bundled logo variants.
  final logo = img.decodeJpg(
    File('assets/images/floraluxe_logo.jpg').readAsBytesSync(),
  )!;
  final icon = img.copyCrop(logo, x: 444, y: 157, width: 410, height: 410);
  final logoAlpha = img.decodePng(
    File('assets/images/floraluxe_logo_transparent.png').readAsBytesSync(),
  )!;
  final flower = img.copyCrop(
    logoAlpha,
    x: 186,
    y: 75,
    width: 128,
    height: 128,
  );
  img.Image scale(img.Image source, int size) => img.copyResize(
    source,
    width: size,
    height: size,
    interpolation: size < source.width
        ? img.Interpolation.average
        : img.Interpolation.cubic,
  );
  void png(String path, int size, [img.Image? source]) {
    final file = File(path);
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(img.encodePng(scale(source ?? icon, size)));
  }

  png('assets/images/floraluxe_flower.png', 128, flower);
  const res = 'android/app/src/main/res';
  for (final entry in {
    'mdpi': 48,
    'hdpi': 72,
    'xhdpi': 96,
    'xxhdpi': 144,
    'xxxhdpi': 192,
  }.entries) {
    png('$res/mipmap-${entry.key}/ic_launcher.png', entry.value);
    png(
      '$res/drawable-${entry.key}/launch_flower.png',
      entry.value * 2,
      flower,
    );
  }
  for (final platform in ['ios', 'macos']) {
    final dir = '$platform/Runner/Assets.xcassets/AppIcon.appiconset';
    final manifest = jsonDecode(File('$dir/Contents.json').readAsStringSync());
    for (final item in manifest['images']) {
      final points = double.parse(item['size'].split('x').first);
      final multiplier = int.parse(item['scale'][0]);
      png('$dir/${item['filename']}', (points * multiplier).round());
    }
  }
  for (int i = 1; i <= 3; i++) {
    final suffix = i == 1 ? '' : '@${i}x';
    png(
      'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage$suffix.png',
      96 * i,
      flower,
    );
  }
  for (final size in [192, 512]) {
    png('web/icons/Icon-$size.png', size);
    png('web/icons/Icon-maskable-$size.png', size);
  }
  png('web/favicon.png', 32);
  final ico = img.IcoEncoder().encodeImages([
    for (final size in [16, 24, 32, 48, 64, 128, 256]) scale(icon, size),
  ]);
  File('windows/runner/resources/app_icon.ico').writeAsBytesSync(ico);
}
