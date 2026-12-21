import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'jade_flower_platform_view.dart';

/// Jardim de flores que desabrocham, de
/// https://codepen.io/mdusmanansari/pen/BamepLe, com as cores do Sião.
///
/// Na web usa o HTML/CSS/JS original em um iframe isolado para manter a
/// animação idêntica. Em plataformas nativas e testes, usa uma reprodução
/// Flutter equivalente.
class JadeBloomFlower extends StatefulWidget {
  const JadeBloomFlower({
    super.key,
    this.width,
    this.height,
    this.animate = true,
  });

  final double? width;
  final double? height;
  final bool animate;

  @override
  State<JadeBloomFlower> createState() => JadeBloomFlowerState();
}

class JadeBloomFlowerState extends State<JadeBloomFlower> {
  /// Mantido por compatibilidade com o antigo gatilho de floração.
  void bloom() {}

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth =
            constraints.hasBoundedWidth ? constraints.maxWidth : 660.0;
        final width = widget.width ?? math.min(maxWidth, 660.0);
        final height =
            widget.height ?? (width < 480 ? width * 1.08 : width * .64);
        return Semantics(
          container: true,
          image: true,
          label: 'Flores que desabrocham em memória de Jade',
          child: SizedBox(
            width: width,
            height: height,
            child: buildJadeFlowerPlatformView(
              width: width,
              height: height,
              animate: widget.animate,
            ),
          ),
        );
      },
    );
  }
}
