import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  await integrationDriver(
    onScreenshot: (name, bytes, [args]) async {
      final dir = Directory(
        Platform.environment['STORE_LISTING_DIR'] ??
            '/Users/nc23896-mithun/Downloads/smart_bottle_store',
      );
      dir.createSync(recursive: true);
      final file = File('${dir.path}/$name.png');
      file.writeAsBytesSync(bytes);
      // ignore: avoid_print
      print('wrote ${file.path} (${bytes.length} bytes)');
      return true;
    },
  );
}
