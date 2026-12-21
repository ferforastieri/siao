import 'package:flutter/widgets.dart';

import 'jade_flower_fallback.dart';

Widget buildJadeFlowerPlatformView({
  Key? key,
  required double width,
  required double height,
  required bool animate,
}) {
  return JadeNightFlowerFallback(
    key: key,
    width: width,
    height: height,
    animate: animate,
  );
}
