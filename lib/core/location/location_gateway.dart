import 'package:geolocator/geolocator.dart';

import 'geo.dart';

enum LocationAccess { granted, denied, deniedForever, serviceDisabled }

/// Acceso a la ubicación del dispositivo.
abstract class LocationGateway {
  Future<LocationAccess> check();
  Future<LocationAccess> request();
  Future<void> openSettings();

  /// Posiciones del dispositivo mientras la app está en primer plano.
  Stream<GeoSample> watchPositions();
}

class GeolocatorLocationGateway implements LocationGateway {
  @override
  Future<LocationAccess> check() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationAccess.serviceDisabled;
      }
      return _map(await Geolocator.checkPermission());
    } on Object {
      return LocationAccess.denied;
    }
  }

  @override
  Future<LocationAccess> request() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationAccess.serviceDisabled;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return _map(permission);
    } on Object {
      return LocationAccess.denied;
    }
  }

  @override
  Future<void> openSettings() async {
    await Geolocator.openAppSettings();
  }

  @override
  Stream<GeoSample> watchPositions() => Geolocator.getPositionStream(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 0,
          intervalDuration: const Duration(seconds: 5),
        ),
      ).map((p) => GeoSample(
            latitude: p.latitude,
            longitude: p.longitude,
            accuracyMeters: p.accuracy,
            capturedAt: p.timestamp,
          ));

  LocationAccess _map(LocationPermission permission) => switch (permission) {
        LocationPermission.always ||
        LocationPermission.whileInUse =>
          LocationAccess.granted,
        LocationPermission.deniedForever => LocationAccess.deniedForever,
        _ => LocationAccess.denied,
      };
}
