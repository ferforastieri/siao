import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// Ornamentos desenhados em SVG a partir dos ramos e rosas da marca.
///
/// São propositalmente ilustrações vetoriais: a landing não usa foto externa
/// nem recorte rasterizado para decorar as seções.
class RoseBranch extends StatelessComponent {
  const RoseBranch({
    this.className = '',
    this.flip = false,
    this.idPrefix = 'branch',
    super.key,
  });

  final String className;
  final bool flip;
  final String idPrefix;

  @override
  Component build(BuildContext context) => div(
    classes: 'ornament ${flip ? 'is-flipped' : ''} $className',
    attributes: const {'aria-hidden': 'true'},
    [RawText(_branchSvg(idPrefix))],
  );
}

class RoseSprig extends StatelessComponent {
  const RoseSprig({this.className = '', this.idPrefix = 'sprig', super.key});

  final String className;
  final String idPrefix;

  @override
  Component build(BuildContext context) => div(
    classes: 'ornament $className',
    attributes: const {'aria-hidden': 'true'},
    [RawText(_sprigSvg(idPrefix))],
  );
}

class RoseMark extends StatelessComponent {
  const RoseMark({this.className = '', super.key});

  final String className;

  @override
  Component build(BuildContext context) => div(
    classes: 'rose-mark $className',
    attributes: const {'aria-hidden': 'true'},
    [const RawText(_markSvg)],
  );
}

String _branchSvg(String prefix) =>
    _branchSvgTemplate.replaceAll('siao-', '$prefix-');

const _branchSvgTemplate = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 260 540" fill="none">
  <defs>
    <linearGradient id="siao-stem" x1="206" y1="526" x2="96" y2="72" gradientUnits="userSpaceOnUse">
      <stop stop-color="#8A5E26"/>
      <stop offset=".55" stop-color="#B8873F"/>
      <stop offset="1" stop-color="#D3AA68"/>
    </linearGradient>
    <linearGradient id="siao-leaf-rose" x1="0" y1="0" x2="42" y2="14" gradientUnits="userSpaceOnUse">
      <stop stop-color="#D98F92"/>
      <stop offset="1" stop-color="#A96870"/>
    </linearGradient>
    <linearGradient id="siao-leaf-mauve" x1="0" y1="0" x2="42" y2="14" gradientUnits="userSpaceOnUse">
      <stop stop-color="#B77B80"/>
      <stop offset="1" stop-color="#7E4E5B"/>
    </linearGradient>
    <linearGradient id="siao-petal-light" x1="-20" y1="-30" x2="24" y2="24" gradientUnits="userSpaceOnUse">
      <stop stop-color="#F3C7C2"/>
      <stop offset="1" stop-color="#D98F92"/>
    </linearGradient>
    <linearGradient id="siao-petal-mid" x1="-16" y1="-22" x2="20" y2="20" gradientUnits="userSpaceOnUse">
      <stop stop-color="#E4A6A5"/>
      <stop offset="1" stop-color="#C97880"/>
    </linearGradient>
  </defs>

  <path d="M206 526C188 464 162 438 148 396C132 348 152 318 176 286C198 256 198 214 178 178C162 148 130 122 108 86"
        stroke="url(#siao-stem)" stroke-width="3" stroke-linecap="round"/>
  <path d="M176 286C156 274 138 270 116 274" stroke="url(#siao-stem)" stroke-width="2" stroke-linecap="round"/>
  <path d="M178 178C198 166 214 154 222 136" stroke="url(#siao-stem)" stroke-width="2" stroke-linecap="round"/>
  <path d="M148 396C130 404 112 412 96 428" stroke="url(#siao-stem)" stroke-width="1.8" stroke-linecap="round"/>

  <g transform="translate(184 494) rotate(-38)">
    <path d="M0 0C14-10 34-9 46 2C34 14 14 16 0 7Z" fill="url(#siao-leaf-mauve)" stroke="#A97932" stroke-width="1.2"/>
    <path d="M4 4C18 1 32 2 42 7" stroke="#D3AA68" stroke-width="1" stroke-linecap="round"/>
  </g>
  <g transform="translate(150 448) rotate(-12)">
    <path d="M0 0C10-12 30-16 44-6C34 8 14 12 0 5Z" fill="url(#siao-leaf-rose)" stroke="#A97932" stroke-width="1.2"/>
    <path d="M4 3C17-1 31 0 40 5" stroke="#EBC99D" stroke-width="1" stroke-linecap="round"/>
  </g>
  <g transform="translate(132 382) rotate(158)">
    <path d="M0 0C12-9 32-8 44 3C32 14 12 16 0 7Z" fill="url(#siao-leaf-mauve)" stroke="#A97932" stroke-width="1.2"/>
    <path d="M4 4C18 0 31 1 40 6" stroke="#D3AA68" stroke-width="1" stroke-linecap="round"/>
  </g>
  <g transform="translate(160 326) rotate(-64)">
    <path d="M0 0C10-11 30-14 43-4C33 9 13 12 0 5Z" fill="url(#siao-leaf-rose)" stroke="#A97932" stroke-width="1.2"/>
    <path d="M4 3C17-1 30 0 39 5" stroke="#EBC99D" stroke-width="1" stroke-linecap="round"/>
  </g>
  <g transform="translate(192 246) rotate(-22)">
    <path d="M0 0C12-9 32-8 44 3C32 14 12 16 0 7Z" fill="url(#siao-leaf-mauve)" stroke="#A97932" stroke-width="1.2"/>
    <path d="M4 4C18 0 31 1 40 6" stroke="#D3AA68" stroke-width="1" stroke-linecap="round"/>
  </g>
  <g transform="translate(168 198) rotate(42)">
    <path d="M0 0C10-12 30-16 44-6C34 8 14 12 0 5Z" fill="url(#siao-leaf-rose)" stroke="#A97932" stroke-width="1.2"/>
    <path d="M4 3C17-1 31 0 40 5" stroke="#EBC99D" stroke-width="1" stroke-linecap="round"/>
  </g>
  <g transform="translate(126 146) rotate(138)">
    <path d="M0 0C11-10 31-11 44 0C32 12 12 14 0 7Z" fill="url(#siao-leaf-mauve)" stroke="#A97932" stroke-width="1.2"/>
    <path d="M4 4C18 0 31 1 40 6" stroke="#D3AA68" stroke-width="1" stroke-linecap="round"/>
  </g>
  <g transform="translate(104 120) rotate(-34)">
    <path d="M0 0C8-9 24-12 35-4C27 7 11 10 0 4Z" fill="url(#siao-leaf-rose)" stroke="#A97932" stroke-width="1.1"/>
  </g>

  <g transform="translate(112 280)">
    <path d="M0 0C-4-12 4-22 14-19C24-16 26-4 17 3C10 8 2 6 0 0Z" fill="url(#siao-petal-light)" stroke="#A97932" stroke-width="1.1"/>
    <path d="M-4 14C-14 10 -18 0 -11-8C-4-16 8-14 12-5C16 3 8 10 0 8" stroke="#A97932" stroke-width="1.1" stroke-linecap="round"/>
    <circle cx="19" cy="16" r="3.2" fill="#C97880" stroke="#A97932" stroke-width=".9"/>
    <circle cx="-10" cy="22" r="2.4" fill="#D98F92" stroke="#A97932" stroke-width=".8"/>
  </g>
  <g transform="translate(108 86)">
    <g stroke="#A97932" stroke-width="1.4">
      <path d="M0 0C-12-28 10-38 26-25C40-13 34 8 16 11C3 13-5 8 0 0Z" fill="#E9B4B1"/>
      <path d="M0 0C-12-28 10-38 26-25C40-13 34 8 16 11C3 13-5 8 0 0Z" fill="#E9B4B1" transform="rotate(72)"/>
      <path d="M0 0C-12-28 10-38 26-25C40-13 34 8 16 11C3 13-5 8 0 0Z" fill="#E2A5A4" transform="rotate(144)"/>
      <path d="M0 0C-12-28 10-38 26-25C40-13 34 8 16 11C3 13-5 8 0 0Z" fill="#E9B4B1" transform="rotate(216)"/>
      <path d="M0 0C-12-28 10-38 26-25C40-13 34 8 16 11C3 13-5 8 0 0Z" fill="#E2A5A4" transform="rotate(288)"/>
    </g>
    <g stroke="#A97932" stroke-width="1.2" transform="rotate(36)">
      <path d="M0 0C-9-20 8-29 19-19C30-10 25 5 12 8C3 10-3 6 0 0Z" fill="#D98F92"/>
      <path d="M0 0C-9-20 8-29 19-19C30-10 25 5 12 8C3 10-3 6 0 0Z" fill="#D98F92" transform="rotate(72)"/>
      <path d="M0 0C-9-20 8-29 19-19C30-10 25 5 12 8C3 10-3 6 0 0Z" fill="#D0868D" transform="rotate(144)"/>
      <path d="M0 0C-9-20 8-29 19-19C30-10 25 5 12 8C3 10-3 6 0 0Z" fill="#D98F92" transform="rotate(216)"/>
      <path d="M0 0C-9-20 8-29 19-19C30-10 25 5 12 8C3 10-3 6 0 0Z" fill="#D0868D" transform="rotate(288)"/>
    </g>
    <g transform="rotate(18)" stroke="#8D4E5A" stroke-width="1.1">
      <path d="M0 0C-7-14 5-21 14-14C23-7 19 5 8 7C2 8-2 4 0 0Z" fill="#C97880"/>
      <path d="M0 0C-7-14 5-21 14-14C23-7 19 5 8 7C2 8-2 4 0 0Z" fill="#C97880" transform="rotate(72)"/>
      <path d="M0 0C-7-14 5-21 14-14C23-7 19 5 8 7C2 8-2 4 0 0Z" fill="#BC6E78" transform="rotate(144)"/>
      <path d="M0 0C-7-14 5-21 14-14C23-7 19 5 8 7C2 8-2 4 0 0Z" fill="#C97880" transform="rotate(216)"/>
      <path d="M0 0C-7-14 5-21 14-14C23-7 19 5 8 7C2 8-2 4 0 0Z" fill="#BC6E78" transform="rotate(288)"/>
    </g>
    <path d="M0 0C-5-8 2-13 8-8C14-3 10 5 3 5C-1 5-3 2 0 0Z" fill="#9E5360" stroke="#8D4E5A" stroke-width="1"/>
  </g>

  <g transform="translate(220 140) rotate(24)">
    <path d="M0 0C-3-8 3-15 10-12C17-9 18-1 12 3C7 6 2 5 0 0Z" fill="#E9B4B1" stroke="#A97932" stroke-width="1"/>
    <path d="M-3 10C-10 8-13 1-9-4C-4-9 4-7 6-1" stroke="#A97932" stroke-width="1" stroke-linecap="round"/>
  </g>
  <g transform="translate(88 330)">
    <circle cx="0" cy="0" r="3" fill="#C97880" stroke="#A97932" stroke-width=".8"/>
    <circle cx="9" cy="-7" r="2.2" fill="#D98F92" stroke="#A97932" stroke-width=".7"/>
    <circle cx="-8" cy="-9" r="1.8" fill="#C97880" stroke="#A97932" stroke-width=".7"/>
  </g>
</svg>
''';

String _sprigSvg(String prefix) =>
    _sprigSvgTemplate.replaceAll('siao-', '$prefix-');

const _sprigSvgTemplate = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 440 130" fill="none">
  <defs>
    <linearGradient id="siao-sprig-stem" x1="20" y1="112" x2="420" y2="20" gradientUnits="userSpaceOnUse">
      <stop stop-color="#8A5E26"/>
      <stop offset=".55" stop-color="#B8873F"/>
      <stop offset="1" stop-color="#D3AA68"/>
    </linearGradient>
  </defs>
  <path d="M18 112C92 102 152 78 196 62C260 38 328 40 420 18" stroke="url(#siao-sprig-stem)" stroke-width="2.2" stroke-linecap="round"/>
  <g transform="translate(96 98) rotate(-28)">
    <path d="M0 0C9-10 26-12 37-3C28 8 11 11 0 5Z" fill="#B77B80" stroke="#A97932" stroke-width="1"/>
  </g>
  <g transform="translate(154 80) rotate(-58)">
    <path d="M0 0C9-10 26-12 37-3C28 8 11 11 0 5Z" fill="#D98F92" stroke="#A97932" stroke-width="1"/>
  </g>
  <g transform="translate(248 52) rotate(-22)">
    <path d="M0 0C9-10 26-12 37-3C28 8 11 11 0 5Z" fill="#B77B80" stroke="#A97932" stroke-width="1"/>
  </g>
  <g transform="translate(312 42) rotate(-46)">
    <path d="M0 0C9-10 26-12 37-3C28 8 11 11 0 5Z" fill="#D98F92" stroke="#A97932" stroke-width="1"/>
  </g>
  <g transform="translate(352 30)">
    <g stroke="#A97932" stroke-width="1" transform="scale(.72)">
      <path d="M0 0C-10-24 8-33 22-21C35-10 29 8 14 10C3 12-4 7 0 0Z" fill="#E9B4B1"/>
      <path d="M0 0C-10-24 8-33 22-21C35-10 29 8 14 10C3 12-4 7 0 0Z" fill="#E9B4B1" transform="rotate(72)"/>
      <path d="M0 0C-10-24 8-33 22-21C35-10 29 8 14 10C3 12-4 7 0 0Z" fill="#E2A5A4" transform="rotate(144)"/>
      <path d="M0 0C-10-24 8-33 22-21C35-10 29 8 14 10C3 12-4 7 0 0Z" fill="#E9B4B1" transform="rotate(216)"/>
      <path d="M0 0C-10-24 8-33 22-21C35-10 29 8 14 10C3 12-4 7 0 0Z" fill="#E2A5A4" transform="rotate(288)"/>
      <path d="M0 0C-6-13 4-19 12-13C20-7 17 4 7 6C1 7-3 4 0 0Z" fill="#C97880" stroke="#8D4E5A"/>
    </g>
  </g>
</svg>
''';

const _markSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 28 28" fill="none">
  <g stroke="#A97932" stroke-width="1" transform="translate(14 14)">
    <path d="M0 0C-5-13 4-18 11-11C18-5 15 5 7 6C1 6-2 3 0 0Z" fill="#E9B4B1"/>
    <path d="M0 0C-5-13 4-18 11-11C18-5 15 5 7 6C1 6-2 3 0 0Z" fill="#E9B4B1" transform="rotate(72)"/>
    <path d="M0 0C-5-13 4-18 11-11C18-5 15 5 7 6C1 6-2 3 0 0Z" fill="#E2A5A4" transform="rotate(144)"/>
    <path d="M0 0C-5-13 4-18 11-11C18-5 15 5 7 6C1 6-2 3 0 0Z" fill="#E9B4B1" transform="rotate(216)"/>
    <path d="M0 0C-5-13 4-18 11-11C18-5 15 5 7 6C1 6-2 3 0 0Z" fill="#E2A5A4" transform="rotate(288)"/>
    <circle r="3.2" fill="#C97880" stroke="#8D4E5A"/>
  </g>
</svg>
''';
