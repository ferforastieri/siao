import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// Small inline icons used on landing CTAs (19 px, same as FamilyButton).
/// They are code, not media files, and follow the app's stroke weight.
Component appIcon(String name) {
  final paths = switch (name) {
    'person-add' => [
      const _IconPath('M9 10.2a3.2 3.2 0 1 0 0-6.4 3.2 3.2 0 0 0 0 6.4Z'),
      const _IconPath('M3.5 20c0-3.1 2.5-5.3 5.5-5.3 1.2 0 2.3.3 3.2.9'),
      const _IconPath('M18 8v6M15 11h6'),
    ],
    'login' => [
      const _IconPath('M13 4h5a1 1 0 0 1 1 1v14a1 1 0 0 1-1 1h-5'),
      const _IconPath('M4 12h11'),
      const _IconPath('M11 8l4 4-4 4'),
    ],
    'download' => [
      const _IconPath('M12 3v12'),
      const _IconPath('M7.5 10.5 12 15l4.5-4.5'),
      const _IconPath('M4 18v2h16v-2'),
    ],
    'info' => [
      const _IconPath('M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18Z'),
      const _IconPath('M12 11v5'),
      const _IconPath('M12 7.8h.01'),
    ],
    _ => [const _IconPath('M12 5v14M5 12h14')],
  };

  return svg(
    [
      for (final iconPath in paths)
        path(const [], d: iconPath.d, attributes: const {'fill': 'none'}),
    ],
    width: Unit.pixels(19),
    height: Unit.pixels(19),
    viewBox: '0 0 24 24',
    attributes: const {
      'aria-hidden': 'true',
      'focusable': 'false',
      'fill': 'none',
      'stroke': 'currentColor',
      'stroke-width': '1.8',
      'stroke-linecap': 'round',
      'stroke-linejoin': 'round',
    },
  );
}

class _IconPath {
  const _IconPath(this.d);

  final String d;
}
