import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/presentation/widgets/art.dart';
import 'package:app/presentation/widgets/bridge_art.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every picture is there, and together they stay small', () async {
    for (final asset in [LockArt.asset, BridgeArt.asset, BridgeArt.litAsset, for (final art in Art.values) art.asset]) {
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

  test('the bridge, dark and lit, is cut alike', () async {
    for (final asset in [BridgeArt.asset, BridgeArt.litAsset]) {
      final image = await decodeImageFromList((await rootBundle.load(asset)).buffer.asUint8List());
      expect(image.width / image.height, closeTo(BridgeArt.aspect, .01), reason: asset);
    }
  });

  test('from shut to open', () {
    expect(LockArt.frameAt(0), Alignment.centerLeft);
    expect(LockArt.frameAt(1), Alignment.centerRight);
    expect(LockArt.frameAt(2), Alignment.centerRight);
  });
}
