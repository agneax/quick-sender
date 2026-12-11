import 'dart:async';

import 'package:quick_sender_app/provider/favorites_provider.dart';
import 'package:quick_sender_app/provider/local_ip_provider.dart';
import 'package:quick_sender_app/provider/network/nearby_devices_provider.dart';
import 'package:quick_sender_app/provider/settings_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Discovers devices in stages, cheapest first:
/// 1. Refreshes local network interfaces if none are cached yet.
/// 2. Sends multicast announcement and probes favorite devices immediately.
/// 3. Falls back to HTTP subnet scanning if no devices were found within [grace].
class StartSmartScan extends AsyncGlobalAction {
  /// Maximum number of interfaces to scan (5 handles VPN/Docker adapters alongside Wi-Fi/Ethernet).
  static const maxInterfaces = 5;

  @override
  Future<void> reduce() async {
    var localIps = ref.read(localIpProvider).localIps;
    if (localIps.isEmpty) {
      await ref.redux(localIpProvider).dispatchAsync(FetchLocalIpAction());
      localIps = ref.read(localIpProvider).localIps;
    }

    final favorites = ref.read(favoritesProvider);
    final settings = ref.read(settingsProvider);
    final networkInterfaces = localIps.take(maxInterfaces).toList();

    await ref
        .redux(nearbyDevicesProvider)
        .dispatchAsync(
          StartStagedScan(
            favorites: favorites,
            interfaces: networkInterfaces,
            port: settings.port,
            https: settings.https,
            grace: const Duration(milliseconds: 800),
          ),
        );

    // If multicast/favorites yielded zero devices and we have interfaces, run a direct subnet scan fallback.
    if (ref.read(nearbyDevicesProvider).devices.isEmpty && networkInterfaces.isNotEmpty) {
      await dispatchAsync(StartLegacySubnetScan(subnets: networkInterfaces.take(2).toList()));
    }
  }
}

/// HTTP based discovery on a fixed set of subnets.
class StartLegacySubnetScan extends AsyncGlobalAction {
  final List<String> subnets;

  StartLegacySubnetScan({
    required this.subnets,
  });

  @override
  Future<void> reduce() async {
    final settings = ref.read(settingsProvider);
    final port = settings.port;
    final https = settings.https;

    // send announcement in parallel
    ref.redux(nearbyDevicesProvider).dispatch(StartMulticastScan());

    await Future.wait<void>([
      for (final subnet in subnets) ref.redux(nearbyDevicesProvider).dispatchAsync(StartLegacyScan(port: port, localIp: subnet, https: https)),
    ]);
  }
}
