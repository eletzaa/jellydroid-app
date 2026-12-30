import 'dart:io';

/// Nur für Bildschirmfotos lässt sich das Aussehen erzwingen: --dart-define=AUSSEHEN=ios
const _wie = String.fromEnvironment('AUSSEHEN');
bool get istIos => _wie.isEmpty ? Platform.isIOS : _wie == 'ios';

File datei(String path) => File(path);
