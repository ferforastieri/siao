import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

Widget buildChurchPlatformEmbed({
  Key? key,
  required String src,
  required String title,
}) {
  return HtmlElementView.fromTagName(
    key: key,
    tagName: 'iframe',
    onElementCreated: (Object element) {
      final iframe = element as web.HTMLIFrameElement;
      iframe.src = src;
      iframe.setAttribute('title', title);
      iframe.setAttribute('sandbox', 'allow-same-origin allow-popups allow-popups-to-escape-sandbox');
      iframe.setAttribute('allow', 'fullscreen');
      iframe.setAttribute('referrerpolicy', 'no-referrer');
      iframe.style.border = '0';
      iframe.style.width = '100%';
      iframe.style.height = '100%';
      iframe.style.display = 'block';
      iframe.style.background = '#f6efe8';
    },
  );
}
