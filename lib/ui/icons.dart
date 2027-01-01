// Icons from the launcher and the UI workshop, 24 grid, lines only.
import 'dart:typed_data';
import 'dart:ui' show ImageByteFormat, PictureRecorder;

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

const _p = <String, String>{
  'search': '<circle cx="10.8" cy="10.8" r="7.2" stroke-width="2.64"/><path d="M16.08 16.08L21.12 21.12" stroke-width="2.64"/>',
  'gear': '<circle cx="12" cy="12" r="6.48" stroke-width="2.4"/><circle cx="12" cy="12" r="2.4" stroke-width="2.4"/><path d="M19.68 12L23.04 12" stroke-width="3.36"/><path d="M17.430580079512687 17.430580079512684L19.806458864299486 19.806458864299483" stroke-width="3.36"/><path d="M12 19.68L12 23.04" stroke-width="3.36"/><path d="M6.569419920487316 17.430580079512687L4.193541135700516 19.806458864299486" stroke-width="3.36"/><path d="M4.32 12.000000000000002L0.9600000000000009 12.000000000000002" stroke-width="3.36"/><path d="M6.569419920487314 6.569419920487316L4.193541135700515 4.193541135700516" stroke-width="3.36"/><path d="M11.999999999999998 4.32L11.999999999999998 0.9600000000000009" stroke-width="3.36"/><path d="M17.430580079512684 6.569419920487314L19.806458864299483 4.193541135700515" stroke-width="3.36"/>',
  'source': '<rect x="1.92" y="3.36" width="20.16" height="13.44" rx="2.16" stroke-width="2.16"/><path d="M12 16.8V20.64M7.68 21.12H16.32M10.56 7.68L13.92 10.08L10.56 12.48" stroke-width="2.16"/>',
  'sidebar': '<rect x="3" y="4" width="18" height="16" rx="3" stroke-width="1.9"/><path d="M14.5 4V20" stroke-width="1.9"/>',
  'house': '<path d="M3 11L12 3.5L21 11M5.5 9.5V20H18.5V9.5M10 20V14H14V20" stroke-width="1.9"/>',
  'airplay': '<path d="M6 17H4L3 16V5L4 4H20L21 5V16L20 17H18M12 14L17 20H7Z" stroke-width="1.8"/>',
  'back': '<path d="M14.5 6.5L9 12L14.5 17.5" stroke-width="3.4"/>',
  'chevR': '<path d="M9.5 6.5L15 12L9.5 17.5" stroke-width="3.4"/>',
  'chevD': '<path d="M6.5 9.5L12 15L17.5 9.5" stroke-width="3.4"/>',
  'plug': '<path d="M9 2V8M15 2V8M6 8H18V11L16.5 15L12 17L7.5 15L6 11V8ZM12 17V22" stroke-width="1.8"/>',
  'bell': '<path d="M6 16V10L7.5 6L12 4L16.5 6L18 10V16L20 18H4L6 16ZM10 21H14" stroke-width="2"/>',
  'sliders': '<path d="M4 6H7M11 6H20M4 12H13M17 12H20M4 18H5M9 18H20" stroke-width="1.8"/><circle cx="9" cy="6" r="2" stroke-width="1.8"/><circle cx="15" cy="12" r="2" stroke-width="1.8"/><circle cx="7" cy="18" r="2" stroke-width="1.8"/>',
  'tv': '<rect x="2" y="4" width="20" height="13" rx="2" stroke-width="1.8"/><path d="M8 21H16M12 17V21" stroke-width="1.8"/>',
  'close': '<path d="M6.5 6.5L17.5 17.5M17.5 6.5L6.5 17.5" stroke-width="2.4"/>',
  'pause': '<path d="M8.5 5.5V18.5M15.5 5.5V18.5" stroke-width="3.4"/>',
  'prev': '<path d="M17.5 6L9.5 12L17.5 18Z" fill="currentColor" stroke-width="1.6"/><path d="M6 6V18" stroke-width="2.4"/>',
  'next': '<path d="M6.5 6L14.5 12L6.5 18Z" fill="currentColor" stroke-width="1.6"/><path d="M18 6V18" stroke-width="2.6"/>',
  'play': '<path d="M8 5.2V18.8L19 12Z" fill="currentColor" stroke-width="1.6"/>',
  'plus': '<path d="M12 6V18M6 12H18" stroke-width="2.6"/>',
  'check': '<path d="M6 12.5L10 16.5L18 8" stroke-width="2.6"/>',
  'eyeoff': '<path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12Z" stroke-width="2"/><circle cx="12" cy="12" r="2.8" stroke-width="2"/><path d="M4.5 4.5L19.5 19.5" stroke-width="2.4"/>',
  'youtube': '<path fill-rule="evenodd" fill="currentColor" stroke="none" d="M6 4.5H18A4.5 4.5 0 0 1 22.5 9V15A4.5 4.5 0 0 1 18 19.5H6A4.5 4.5 0 0 1 1.5 15V9A4.5 4.5 0 0 1 6 4.5ZM10 9V15L15.5 12Z"/>',
  'speaker': '<path d="M4 9.5H7.5L12.5 5.5V18.5L7.5 14.5H4Z" stroke-width="1.9"/><path d="M16 9C17.2 10.6 17.2 13.4 16 15M18.8 6.5C21.2 9.6 21.2 14.4 18.8 17.5" stroke-width="1.9"/>',
  'bt': '<path d="M7 7.5L17 16.5L12 21V3L17 7.5L7 16.5" stroke-width="1.9"/>',
  'pen': '<path d="M4 20H8L19 9L15 5L4 16Z" stroke-width="2"/><path d="M13 7L17 11" stroke-width="2"/>',
  'trash': '<path d="M4 7H20M9.5 7V4.5H14.5V7M6.5 7L7.5 20H16.5L17.5 7M10.2 11V16M13.8 11V16" stroke-width="2"/>',
  'info': '<circle cx="12" cy="12" r="9" stroke-width="2"/><path d="M12 11V16.5" stroke-width="2.4"/><circle cx="12" cy="7.6" r="1.3" fill="currentColor" stroke="none"/>',
  'reset': '<path d="M4.5 12A7.5 7.5 0 1 0 7 6.4" stroke-width="2.2"/><path d="M6.5 2.8V6.8H10.5" stroke-width="2.2"/>',
  'install': '<path d="M12 3.5V14.5M7.5 10L12 14.5L16.5 10" stroke-width="2.4"/><path d="M4.5 15.5V19.5H19.5V15.5" stroke-width="2.4"/>',
  'party': '<path d="M4 20.5L9 6L18.5 15.5Z" stroke-width="2"/><path d="M6.4 13.5L11.5 18.6M7.9 9.3L15 16.3" stroke-width="1.6"/><path d="M14 4.5V2.5M18.5 9H20.5M17 6L18.5 4.5" stroke-width="2"/><circle cx="20" cy="13.5" r="1" fill="currentColor" stroke="none"/><circle cx="11" cy="2.8" r="1" fill="currentColor" stroke="none"/>',
  'clock': '<circle cx="12" cy="12" r="7.5" stroke-width="2.2"/><path d="M12 8V12L14.8 13.8" stroke-width="2.2"/>',
  'compass': '<circle cx="12" cy="12" r="9" stroke-width="2"/><path d="M15.6 8.4L13.6 13.6L8.4 15.6L10.4 10.4Z" stroke-width="1.8"/>',
  'lib': '<path d="M4.5 4V20M9 4V20M13.2 4.8L18.8 19.6" stroke-width="2.4"/>',
  'remote': '<rect x="7" y="2.5" width="10" height="19" rx="4" stroke-width="2"/><circle cx="12" cy="8" r="2" stroke-width="1.8"/><path d="M12 14V14.1M12 17.4V17.5" stroke-width="2.4"/>',
  'phone': '<rect x="6.5" y="2.5" width="11" height="19" rx="2.8" stroke-width="2"/><path d="M10.8 18.4H13.2" stroke-width="2"/>',
  'power': '<path d="M12 3.5V11.5" stroke-width="2.6"/><path d="M7 6.8A7.6 7.6 0 1 0 17 6.8" stroke-width="2.4"/>',
  'mute': '<path d="M4 9.5H7.5L12.5 5.5V18.5L7.5 14.5H4Z" stroke-width="1.9"/><path d="M16.5 9.5L21 14.5M21 9.5L16.5 14.5" stroke-width="2.2"/>',
  'minus': '<path d="M6 12H18" stroke-width="2.6"/>',
  'keyb': '<rect x="2.5" y="5.5" width="19" height="13" rx="3" stroke-width="2"/><path d="M6.5 9.8V9.9M10.2 9.8V9.9M13.8 9.8V9.9M17.5 9.8V9.9M8.5 14.5H15.5" stroke-width="2.2"/>',
  'mark': '<path d="M6.5 4H17.5V20L12 15.6L6.5 20Z" stroke-width="2.2"/>',
  'markon': '<path d="M6.5 4H17.5V20L12 15.6L6.5 20Z" stroke-width="2.2" fill="currentColor"/>',
  'lock': '<rect x="5" y="10.5" width="14" height="10" rx="3" stroke-width="2.2"/><path d="M8 10.5V7.5A4 4 0 0 1 16 7.5V10.5" stroke-width="2.2"/>',
  'pip': '<rect x="2.5" y="4.5" width="19" height="15" rx="3" stroke-width="2"/><rect x="11.5" y="11" width="7" height="5.4" rx="1.4" fill="currentColor" stroke="none"/>',
  'list': '<path d="M4 6.5H20M4 12H20M4 17.5H13" stroke-width="2.4"/>',
  'cast': '<path d="M3.5 8V6.5A2 2 0 0 1 5.5 4.5H18.5A2 2 0 0 1 20.5 6.5V17.5A2 2 0 0 1 18.5 19.5H14.5" stroke-width="2.1"/><path d="M3.5 12A7.5 7.5 0 0 1 11 19.5M3.5 15.8A3.7 3.7 0 0 1 7.2 19.5" stroke-width="2.1"/><path d="M3.7 19.3V19.4" stroke-width="2.6"/>',
  'menu': '<path d="M5 7H19M5 12H19M5 17H19" stroke-width="2.4"/>',
  'ret': '<path d="M9 7L4.5 11.5L9 16" stroke-width="2.4"/><path d="M5 11.5H14.5A5 5 0 0 1 14.5 21.5H11" stroke-width="2.4"/>',
  'scan': '<path d="M4 8.5V6A2 2 0 0 1 6 4H8.5M15.5 4H18A2 2 0 0 1 20 6V8.5M20 15.5V18A2 2 0 0 1 18 20H15.5M8.5 20H6A2 2 0 0 1 4 18V15.5M7.5 12H16.5" stroke-width="2.2"/>',
  'rw': '<path d="M8.6 4.4L5.4 7.2L8.6 10" stroke-width="2.2"/><path d="M5.8 7.2H12.5A7 7 0 1 1 5.5 14.2" stroke-width="2.2"/><path d="M9.6 12.4L10.9 11.6V16.9" stroke-width="1.5"/><rect x="13" y="11.6" width="3" height="5.3" rx="1.5" stroke-width="1.5"/>',
  'ff': '<path d="M15.4 4.4L18.6 7.2L15.4 10" stroke-width="2.2"/><path d="M18.2 7.2H11.5A7 7 0 1 0 18.5 14.2" stroke-width="2.2"/><path d="M8.6 12.4L9.9 11.6V16.9" stroke-width="1.5"/><rect x="12" y="11.6" width="3" height="5.3" rx="1.5" stroke-width="1.5"/>',
  'code': '<path d="M8 7L3.5 12L8 17M16 7L20.5 12L16 17" stroke-width="2.4"/>',
  'sun': '<circle cx="12" cy="12" r="4" stroke-width="2.2"/><path d="M12 2.8V4.6M12 19.4V21.2M2.8 12H4.6M19.4 12H21.2M5.5 5.5L6.8 6.8M17.2 17.2L18.5 18.5M18.5 5.5L17.2 6.8M6.8 17.2L5.5 18.5" stroke-width="2.2"/>',
};

/// Icon in the text colour of its surroundings. Triangles sit by their centre of gravity.
class Ic extends StatelessWidget {
  const Ic(this.name, {super.key, this.size = 21, this.color});
  final String name;
  final double size;
  final Color? color;

  static String _svg(String name, String hex) => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="$hex" stroke-linecap="round" stroke-linejoin="round">'
      '${_p[name]!.replaceAll('currentColor', hex)}</svg>';

  static final _images = <(String, double, double), Uint8List>{};
  static Uint8List? cachedPng(String n, double size, double dpr) => _images[(n, size, dpr)];

  /// The icon as an image, for controls of iOS.
  static Future<Uint8List> png(String n, double size, double dpr) async {
    final cached = cachedPng(n, size, dpr);
    if (cached != null) return cached;
    final p = await vg.loadPicture(SvgStringLoader(_svg(n, '#ffffff')), null), px = (size * dpr).round(), rec = PictureRecorder();
    Canvas(rec)
      ..scale(px / 24)
      ..translate(n == 'play' ? .96 : 0, 0)
      ..drawPicture(p.picture);
    final image = await rec.endRecording().toImage(px, px), data = await image.toByteData(format: ImageByteFormat.png);
    p.picture.dispose();
    image.dispose();
    return _images[(n, size, dpr)] = data!.buffer.asUint8List();
  }

  static bool has(String n) => _p.containsKey(n);

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? DefaultTextStyle.of(context).style.color ?? const Color(0xFFFFFFFF);
    final hex = '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final w = Opacity(opacity: c.a, child: SvgPicture.string(_svg(name, hex), width: size, height: size, excludeFromSemantics: true));
    return name == 'play' ? Transform.translate(offset: Offset(size * .04, 0), child: w) : w;
  }
}
