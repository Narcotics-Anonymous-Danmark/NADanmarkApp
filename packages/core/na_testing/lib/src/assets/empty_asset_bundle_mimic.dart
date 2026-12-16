import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

final class EmptyAssetBundleMimic extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      throw FlutterError('Unable to load asset: "$key"');
}
