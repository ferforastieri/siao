import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// Renderiza o HTML/CSS/JS original da flor azul do CodePen em um iframe
/// isolado, com as mesmas animações de crescimento e balanço.
Widget buildJadeFlowerPlatformView({
  Key? key,
  required double width,
  required double height,
  required bool animate,
}) {
  return HtmlElementView.fromTagName(
    key: key,
    tagName: 'iframe',
    onElementCreated: (Object element) {
      final iframe = element as web.HTMLIFrameElement;
      iframe.src = '/jade-flower.html';
      iframe.setAttribute(
        'title',
        'Flores azuis que desabrocham em memória de Jade',
      );
      iframe.setAttribute('scrolling', 'no');
      iframe.setAttribute('referrerpolicy', 'no-referrer');
      iframe.style.border = '0';
      iframe.style.width = '100%';
      iframe.style.height = '100%';
      iframe.style.display = 'block';
      iframe.style.background = '#000';
      iframe.style.borderRadius = '24px';
      iframe.style.overflow = 'hidden';
      // O cenário é apenas decorativo: não deve capturar rolagem/toque.
      iframe.style.pointerEvents = 'none';
    },
  );
}
