import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../theme/hydrate_theme.dart';

Future<void> showConnectSheet(BuildContext context, AppModel model) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      var started = false;
      return StatefulBuilder(
        builder: (context, setState) {
          if (!started) {
            started = true;
            unawaited(() async {
              if (!await model.prepareRadio()) return;
              await model.bottle.startScan();
            }());
          }
          final bottle = model.bottle;
          return ListenableBuilder(
            listenable: bottle,
            builder: (context, _) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Find my bottle',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Choose your bottle. This phone will reconnect to it next time.',
                    ),
                    const SizedBox(height: 16),
                    if (bottle.scanning) const LinearProgressIndicator(minHeight: 3),
                    if (!bottle.scanning && bottle.devices.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 18),
                        child: Text(
                          'No bottle yet. Power it on and stay close, then search again.',
                        ),
                      ),
                    for (final device in bottle.devices)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFE0F2FE),
                          child: Icon(Icons.water_drop, color: HydrateColors.primary),
                        ),
                        title: Text(device.name),
                        subtitle: const Text('Tap to connect'),
                        onTap: bottle.connecting
                            ? null
                            : () async {
                                Navigator.pop(context);
                                await model.bottle.connect(device);
                              },
                      ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: bottle.scanning
                          ? null
                          : () => model.bottle.startScan(),
                      child: const Text('Search again'),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    },
  );
}
