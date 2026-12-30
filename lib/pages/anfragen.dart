import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/app.dart';
import '../core/models.dart';
import '../ui/bausteine.dart';
import '../ui/kacheln.dart';
import 'shell.dart';

class AnfragenSeite extends StatelessWidget {
  const AnfragenSeite({super.key});
  static const _st = ['Angefragt', 'Genehmigt', 'Lädt', 'Verfügbar'];
  static int _stufe(Media m) => m.seerr! >= 5 ? 3 : m.seerr! >= 3 ? 2 : m.requestStatus == 2 ? 1 : 0;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final f = Farben.of(context);
          return Seite(schmal: true, onRefresh: app.loadRequests, children: [
            const Unterkopf('Deine Anfragen'),
            if (app.requests.isEmpty) const Leer('clock', 'Noch keine Anfragen'),
            for (final (i, m) in app.requests.indexed)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Auftritt(i, child: Druck(
                  onTap: () => zeigeDetail(m), scale: .985,
                  child: Container(
                    padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: f.a(.07), borderRadius: BorderRadius.circular(26)),
                    child: Row(spacing: 14, children: [
                      SizedBox(width: 124, child: Bildkachel(m.image, r: 14)),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(m.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: disp(16, line: 21, color: f.ink)),
                        Text(m.seerr == 4 ? 'Einige Staffeln sind verfügbar' : m.kind, maxLines: 2, overflow: TextOverflow.ellipsis, style: txt(13, line: 18, color: f.dim, ziffern: true)),
                        const SizedBox(height: 8),
                        Row(spacing: 4, children: [
                          for (var n = 0; n < 4; n++)
                            Expanded(child: Container(height: 4, decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), color: m.requestStatus == 3 ? f.a(.16) : _stufe(m) == 3 ? Farben.ok : n <= _stufe(m) ? f.warm : f.a(.16)))),
                        ]),
                        const SizedBox(height: 4),
                        Text(m.requestStatus == 3 ? 'Abgelehnt' : _st[_stufe(m)], style: txt(13, line: 18, color: m.requestStatus == 3 ? f.erText : f.ink)),
                      ])),
                    ]),
                  ),
                )),
              ),
          ]);
        },
      );
}
