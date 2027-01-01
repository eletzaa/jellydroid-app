import 'dart:io';

/// The look can be forced, only for screenshots: --dart-define=LOOK=ios
const _look = String.fromEnvironment('LOOK');
bool get isIos => _look.isEmpty ? Platform.isIOS : _look == 'ios';

File file(String path) => File(path);
