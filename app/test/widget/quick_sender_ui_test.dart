import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quick_sender_app/config/theme.dart';
import 'package:quick_sender_app/model/persistence/color_mode.dart';
import 'package:quick_sender_app/widget/device_radar.dart';
import 'package:quick_sender_app/widget/quick_sender_ui.dart';
import 'package:quick_sender_isolates/model/device.dart';

void main() {
  testWidgets('QuickSenderSegmentedControl switches value on tap', (tester) async {
    String selected = 'Off';
    await tester.pumpWidget(
      MaterialApp(
        theme: getTheme(ColorMode.quickSender, Colors.indigo, Brightness.light, null, isTv: false),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return QuickSenderSegmentedControl<String>(
                value: selected,
                options: const [('Off', 'Off'), ('Favorites', 'Favorites'), ('On', 'On')],
                onChanged: (v) => setState(() => selected = v),
              );
            },
          ),
        ),
      ),
    );

    expect(selected, 'Off');
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(selected, 'Favorites');

    await tester.tap(find.text('On'));
    await tester.pumpAndSettle();
    expect(selected, 'On');
  });

  testWidgets('QuickSenderSwitch toggles value on tap', (tester) async {
    bool enabled = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: getTheme(ColorMode.quickSender, Colors.indigo, Brightness.dark, null, isTv: false),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return QuickSenderSwitch(
                value: enabled,
                onChanged: (v) => setState(() => enabled = v),
              );
            },
          ),
        ),
      ),
    );

    expect(enabled, isTrue);
    await tester.tap(find.byType(QuickSenderSwitch));
    await tester.pumpAndSettle();
    expect(enabled, isFalse);
  });

  testWidgets('DeviceRadar renders devices and handles tap, star, and scan', (tester) async {
    Device? tappedDevice;
    Device? toggledFavorite;
    bool scanned = false;

    const device1 = Device(
      signalingId: null,
      ip: '192.168.1.42',
      version: '2.1',
      port: 53317,
      https: true,
      fingerprint: 'FP1',
      alias: 'Pixel 9',
      deviceModel: 'Pixel 9',
      deviceType: DeviceType.mobile,
      download: false,
      channels: [],
    );
    const device2 = Device(
      signalingId: null,
      ip: '192.168.1.43',
      version: '2.1',
      port: 53317,
      https: true,
      fingerprint: 'FP2',
      alias: 'MacBook Pro',
      deviceModel: 'MacBook',
      deviceType: DeviceType.desktop,
      download: false,
      channels: [],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: getTheme(ColorMode.quickSender, Colors.indigo, Brightness.light, null, isTv: false),
        home: Scaffold(
          body: Center(
            child: DeviceRadar(
              devices: const [
                RadarDeviceEntry(device: device1, isFavorite: false),
                RadarDeviceEntry(device: device2, isFavorite: true),
              ],
              animations: false,
              onScan: () => scanned = true,
              onTapDevice: (d) => tappedDevice = d,
              onToggleFavorite: (d) => toggledFavorite = d,
              onDetailsTap: (_) {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Pixel 9'), findsOneWidget);
    expect(find.text('MacBook Pro'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.refresh_rounded));
    expect(scanned, isTrue);

    await tester.tap(find.text('Pixel 9'));
    expect(tappedDevice, device1);

    await tester.tap(find.byIcon(Icons.star_rounded).first);
    expect(toggledFavorite, device1);
  });
}
