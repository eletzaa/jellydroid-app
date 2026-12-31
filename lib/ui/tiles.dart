import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/models.dart';
import '../pages/detail.dart';
import '../pages/routes.dart';
import '../pages/start_playback.dart';
import 'components.dart';

void openDetail(Media m) => openPage(DetailPage(m));

/// Tile with a 16:9 picture, title and one line below. In the grid (without [w]) the title may take two lines.
class MediaTile extends StatelessWidget {
  const MediaTile(this.m, {super.key, this.w, this.sub, this.showProgress = false, this.plays = false, this.onTap, this.title});
  final Media m;
  final double? w;
  final String? sub, title;

  /// [plays]: a tap starts right away, holding opens the details.
  final bool showProgress, plays;
  final VoidCallback? onTap;

  static double heightOf(double w) => w * 9 / 16 + 9 + 19 + 18 + 2;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context), missing = m.isSeerr && !m.inLibrary, status = m.statusLabel, t = title ?? m.title;
    return SizedBox(
      width: w,
      child: Pressable(
        label: [t, sub ?? m.subtitle].join(', '),
        onTap: onTap ?? (plays ? () => startPlayback(m) : () => openDetail(m)), onLong: () => openDetail(m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          PictureTile(m.image, fallback: m.backdrop, children: [
            if (plays) const Positioned(right: 10, top: 10, child: FrostedGlass(r: 18, blur: 10, border: Color(0x00000000), child: SizedBox.square(dimension: 36, child: Center(child: Ic('play', size: 18, color: Palette.white))))),
            if (missing && status != null) Positioned(left: 8, top: 8, child: StatusBadge(status, available: m.seerr == 5)),
            if (!missing && m.played) const Positioned(right: 8, top: 8, child: WatchedMark()),
            if (showProgress && m.progress > 0) Positioned(left: 10, right: 10, bottom: 10, child: ProgressLine(m.progress, color: Palette.white, back: Palette.white.withValues(alpha: .32))),
          ]),
          const SizedBox(height: 9),
          Text(t, maxLines: w == null ? 2 : 1, overflow: TextOverflow.ellipsis, style: disp(15, line: 19, color: f.ink)),
          Text(sub ?? m.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(13, line: 18, color: f.dim, tabular: true)),
        ]),
      ),
    );
  }
}

class WatchedMark extends StatelessWidget {
  const WatchedMark({super.key});
  @override
  Widget build(BuildContext context) => Container(width: 24, height: 24, alignment: Alignment.center, decoration: const BoxDecoration(shape: BoxShape.circle, color: Palette.ok), child: const Ic('check', size: 13, color: Palette.okInk));
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.text, {super.key, this.available = false});
  final bool available;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        height: 24, padding: const EdgeInsets.fromLTRB(6, 0, 9, 0), decoration: BoxDecoration(color: const Color(0xC7141821), borderRadius: BorderRadius.circular(12)),
        child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [Ic(available ? 'check' : 'clock', size: 12, color: available ? Palette.night.okText : Palette.night.warm), Text(text, style: txt(12, w: FontWeight.w500, line: 16, color: available ? Palette.night.okText : Palette.night.warm))]),
      );
}

/// List row with a small picture on the left: search, downloads, episodes.
class ImageRow extends StatelessWidget {
  const ImageRow({super.key, required this.image, required this.title, required this.sub, this.onTap, this.right, this.overlays = const [], this.below, this.current = false, this.fallback, this.checked});
  final String? image, fallback;
  final String title, sub;

  /// Row to tick, the check mark then belongs to the tap area.
  final bool? checked;
  final VoidCallback? onTap;
  final Widget? right, below;
  final List<Widget> overlays;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 76),
      child: Row(spacing: 6, children: [
        Expanded(
          child: Pressable(
            onTap: onTap, scale: .98, selected: checked,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(spacing: 14, children: [
                SizedBox(width: 112, child: PictureTile(image, r: 12, fallback: fallback, children: overlays)),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: disp(16, line: 21, color: current ? (f.dark ? Palette.ok : f.okText) : f.ink)),
                  Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: txt(13, line: 18, color: f.dim, tabular: true)),
                  ?below,
                ])),
                if (checked != null) CheckMark(checked!),
              ]),
            ),
          ),
        ),
        ?right,
      ]),
    );
  }
}

/// Large title picture that fades into the background at the bottom.
class HeroImage extends StatelessWidget {
  const HeroImage(this.url, {super.key, this.fallback});
  final String? url, fallback;
  @override
  Widget build(BuildContext context) {
    final f = Palette.of(context);
    return StatusBarStyle(
      light: true,
      child: Stack(fit: StackFit.expand, children: [
      ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: const [Color(0xFF000000), Color(0xFF000000), Color(0x00000000)], stops: f.dark ? const [0, .42, .97] : const [0, .34, .78]).createShader(r),
        child: RemoteImage(url, fallback: fallback),
      ),
      const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x80080C14), Color(0x00080C14)], stops: [0, .26]))),
    ]));
  }
}

class RemainingTime extends StatelessWidget {
  const RemainingTime(this.m, {super.key});
  final Media m;
  @override
  Widget build(BuildContext context) => Row(spacing: 12, children: [Expanded(child: ProgressLine(m.progress)), Text('noch ${m.restMin} Min', style: txt(13, line: 18, color: Palette.of(context).dim, tabular: true))]);
}
