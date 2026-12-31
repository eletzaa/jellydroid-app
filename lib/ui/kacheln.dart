import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/models.dart';
import '../pages/abspielen.dart';
import '../pages/detail.dart';
import '../pages/wege.dart';
import 'bausteine.dart';

void zeigeDetail(Media m) => seite(DetailSeite(m));

/// Kachel mit Bild 16:9, Titel und einer Zeile darunter. Im Raster (ohne [w]) darf der Titel zwei Zeilen haben.
class Kachel extends StatelessWidget {
  const Kachel(this.m, {super.key, this.w, this.sub, this.fortschritt = false, this.spielt = false, this.onTap, this.title});
  final Media m;
  final double? w;
  final String? sub, title;

  /// [spielt]: Tippen startet sofort, halten öffnet die Details.
  final bool fortschritt, spielt;
  final VoidCallback? onTap;

  static double hoehe(double w) => w * 9 / 16 + 9 + 19 + 18 + 2;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context), fehlt = m.isSeerr && !m.inLibrary, status = m.statusLabel, t = title ?? m.title;
    return SizedBox(
      width: w,
      child: Druck(
        label: [t, sub ?? m.subtitle].join(', '),
        onTap: onTap ?? (spielt ? () => abspielen(m) : () => zeigeDetail(m)), onLong: () => zeigeDetail(m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Bildkachel(m.image, ersatz: m.backdrop, children: [
            if (spielt) const Positioned(right: 10, top: 10, child: Glas(r: 18, blur: 10, border: Color(0x00000000), child: SizedBox.square(dimension: 36, child: Center(child: Ic('play', size: 18, color: Farben.weiss))))),
            if (fehlt && status != null) Positioned(left: 8, top: 8, child: Statusmarke(status, da: m.seerr == 5)),
            if (!fehlt && m.played) const Positioned(right: 8, top: 8, child: Gesehen()),
            if (fortschritt && m.progress > 0) Positioned(left: 10, right: 10, bottom: 10, child: Balken(m.progress, color: Farben.weiss, back: Farben.weiss.withValues(alpha: .32))),
          ]),
          const SizedBox(height: 9),
          Text(t, maxLines: w == null ? 2 : 1, overflow: TextOverflow.ellipsis, style: disp(15, line: 19, color: f.ink)),
          Text(sub ?? m.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(13, line: 18, color: f.dim, ziffern: true)),
        ]),
      ),
    );
  }
}

class Gesehen extends StatelessWidget {
  const Gesehen({super.key});
  @override
  Widget build(BuildContext context) => Container(width: 24, height: 24, alignment: Alignment.center, decoration: const BoxDecoration(shape: BoxShape.circle, color: Farben.ok), child: const Ic('check', size: 13, color: Farben.okInk));
}

class Statusmarke extends StatelessWidget {
  const Statusmarke(this.text, {super.key, this.da = false});
  final bool da;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        height: 24, padding: const EdgeInsets.fromLTRB(6, 0, 9, 0), decoration: BoxDecoration(color: const Color(0xC7141821), borderRadius: BorderRadius.circular(12)),
        child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [Ic(da ? 'check' : 'clock', size: 12, color: da ? Farben.nacht.okText : Farben.nacht.warm), Text(text, style: txt(12, w: FontWeight.w500, line: 16, color: da ? Farben.nacht.okText : Farben.nacht.warm))]),
      );
}

/// Liste mit kleinem Bild links: Suche, Downloads, Folgen.
class Bildzeile extends StatelessWidget {
  const Bildzeile({super.key, required this.image, required this.title, required this.sub, this.onTap, this.right, this.auf = const [], this.unter, this.jetzt = false, this.ersatz, this.wahl});
  final String? image, ersatz;
  final String title, sub;

  /// Zeile zum Ankreuzen, der Haken gehört dann mit zur Tippfläche.
  final bool? wahl;
  final VoidCallback? onTap;
  final Widget? right, unter;
  final List<Widget> auf;
  final bool jetzt;

  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 76),
      child: Row(spacing: 6, children: [
        Expanded(
          child: Druck(
            onTap: onTap, scale: .98, selected: wahl,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(spacing: 14, children: [
                SizedBox(width: 112, child: Bildkachel(image, r: 12, ersatz: ersatz, children: auf)),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: disp(16, line: 21, color: jetzt ? (f.dark ? Farben.ok : f.okText) : f.ink)),
                  Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: txt(13, line: 18, color: f.dim, ziffern: true)),
                  ?unter,
                ])),
                if (wahl != null) Haken(wahl!),
              ]),
            ),
          ),
        ),
        ?right,
      ]),
    );
  }
}

/// Großes Titelbild, das nach unten in den Grund ausläuft.
class Titelbild extends StatelessWidget {
  const Titelbild(this.url, {super.key, this.ersatz});
  final String? url, ersatz;
  @override
  Widget build(BuildContext context) {
    final f = Farben.of(context);
    return Statusleiste(
      hell: true,
      child: Stack(fit: StackFit.expand, children: [
      ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: const [Color(0xFF000000), Color(0xFF000000), Color(0x00000000)], stops: f.dark ? const [0, .42, .97] : const [0, .34, .78]).createShader(r),
        child: Bild(url, ersatz: ersatz),
      ),
      const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x80080C14), Color(0x00080C14)], stops: [0, .26]))),
    ]));
  }
}

class Restzeit extends StatelessWidget {
  const Restzeit(this.m, {super.key});
  final Media m;
  @override
  Widget build(BuildContext context) => Row(spacing: 12, children: [Expanded(child: Balken(m.progress)), Text('noch ${m.restMin} Min', style: txt(13, line: 18, color: Farben.of(context).dim, ziffern: true))]);
}
