import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// Small inline icons used on the landing (buttons, values and feature cards).
/// They are code, not media files, and follow the app's outlined stroke.
Component appIcon(String name, {double size = 19}) {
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
    'favorite' => [
      const _IconPath(
        'M12 20.3s-7.6-4.7-7.6-9.7A4.3 4.3 0 0 1 12 8a4.3 4.3 0 0 1 7.6 2.6c0 5-7.6 9.7-7.6 9.7Z',
      ),
    ],
    'story' => [
      const _IconPath(
        'M12 5.7C9.9 4.4 7.4 3.9 4.5 4.1v14.4c2.9-.2 5.4.3 7.5 1.6 2.1-1.3 4.6-1.8 7.5-1.6V4.1c-2.9-.2-5.4.3-7.5 1.6Z',
      ),
      const _IconPath('M12 5.7v14.4'),
    ],
    'home' => [
      const _IconPath('M4.5 20V10.5L12 4l7.5 6.5V20h-5.2v-5.8h-4.6V20H4.5Z'),
    ],
    'shield' => [
      const _IconPath(
        'M12 3.2 4.7 6v5.4c0 4.1 2.9 7.3 7.3 9.4 4.4-2.1 7.3-5.3 7.3-9.4V6L12 3.2Z',
      ),
      const _IconPath('m9.2 11.8 2 2 3.7-3.9'),
    ],
    'photo' => [
      const _IconPath(
        'M4.5 5h15A1.5 1.5 0 0 1 21 6.5v11a1.5 1.5 0 0 1-1.5 1.5h-15A1.5 1.5 0 0 1 3 17.5v-11A1.5 1.5 0 0 1 4.5 5Z',
      ),
      const _IconPath('m4 16 4.5-4.5 3.5 3.5 2.8-2.8L20 17.5'),
      const _IconPath('M8.5 9.3h.01'),
    ],
    'mail' => [
      const _IconPath('M4 6h16v12H4z'),
      const _IconPath('m4.5 6.5 7.5 6 7.5-6'),
    ],
    'checklist' => [
      const _IconPath('M8 6.5h12M8 12h12M8 17.5h12'),
      const _IconPath('m3.2 6.3 1.1 1.1 2-2.2'),
      const _IconPath('m3.2 11.8 1.1 1.1 2-2.2'),
      const _IconPath('m3.2 17.3 1.1 1.1 2-2.2'),
    ],
    'chat' => [
      const _IconPath('M4 5.5h16v11H9.5L5.5 20v-3.5H4z'),
      const _IconPath('M8 9.5h8M8 13h5'),
    ],
    'check' => [const _IconPath('m4.5 12.5 5 5 10-11')],
    _ => [const _IconPath('M12 5v14M5 12h14')],
  };

  return svg(
    [
      for (final iconPath in paths)
        path(const [], d: iconPath.d, attributes: const {'fill': 'none'}),
    ],
    width: Unit.pixels(size),
    height: Unit.pixels(size),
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
