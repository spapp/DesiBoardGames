import 'dart:io';

import 'package:flutter/foundation.dart';

bool _started = false;

/// Prints a line of the 3D trial and also keeps it in a small file in the
/// app's own temporary folder. An iPhone does not hand over what a release
/// app prints, so the trial script copies this file from the phone instead.
void trialLog(String line) {
  debugPrint(line);
  try {
    File('${Directory.systemTemp.path}/trial3d.txt').writeAsStringSync(
      '$line\n',
      mode: _started ? FileMode.append : FileMode.write,
      flush: true,
    );
    _started = true;
  } on FileSystemException catch (error) {
    debugPrint('Trial log not saved: $error');
  }
}
