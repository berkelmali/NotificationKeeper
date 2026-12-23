import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/presentation/widgets/art.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every picture is there, and together they stay small', () async {
    for (final asset in [LockArt.asset, for (final art in Art.values) art.asset]) {
      expect((await rootBundle.load(asset)).lengthInBytes, greaterThan(1000), reason: asset);
    }
    final all = Directory('assets/art').listSync().whereType<File>().fold(0, (sum, file) => sum + file.lengthSync());
    expect(all, lessThan(1024 * 1024));
  });

  test('the lock strip holds the frames it is cut into', () async {
    final data = await rootBundle.load(LockArt.asset);
    final image = await decodeImageFromList(data.buffer.asUint8List());
    expect(image.width, image.height * LockArt.frames);
    expect(image.width, lessThanOrEqualTo(4096), reason: 'the largest picture older phones can draw');
  });

  test('from shut to open', () {
    expect(LockArt.frameAt(0), Alignment.centerLeft);
    expect(LockArt.frameAt(1), Alignment.centerRight);
    expect(LockArt.frameAt(2), Alignment.centerRight);
  });
}
