import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Writes every `binding.takeScreenshot(name)` to captures/CAPTURE_DIR/.
Future<void> main() => integrationDriver(
      onScreenshot: (name, bytes, [args]) async {
        final dir = Directory('captures/${Platform.environment['CAPTURE_DIR'] ?? 'device'}')..createSync(recursive: true);
        File('${dir.path}/$name.png').writeAsBytesSync(bytes);
        return true;
      },
    );
