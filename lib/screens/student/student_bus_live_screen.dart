import 'package:studentapp_new/core/session/session_vault.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:url_launcher/url_launcher.dart';

import '../../core/design/components.dart';
import '../../core/design/family_kit.dart';
import '../../core/design/tokens.dart';
import '../../core/util/json.dart';
import '../../services/api_service.dart';

class StudentBusLiveScreen extends StatefulWidget {
  const StudentBusLiveScreen({super.key});

  @override
  State<StudentBusLiveScreen> createState() => _StudentBusLiveScreenState();
}

class _StudentBusLiveScreenState extends State<StudentBusLiveScreen> {
  static const Duration _pollInterval = Duration(seconds: 20);

  bool _loading = true;
  bool _socketConnected = false;

  /// The last refresh failed; what is shown may be old.
  bool _offline = false;

  String? _error;
  String? _joinedBusId;
  String? _locationName;
  String? _lastGeocodedPosition;
  bool _locationNameLoading = false;

  Map<String, dynamic>? _payload;

  Timer? _timer;
  io.Socket? _socket;
  final MapController _mapController = MapController();
  late final AppLifecycleListener _life;
  bool _mapReady = false;

  /// The map keeps the bus in view until the parent moves it by hand.
  bool _follow = true;
  DateTime _lastGeocodedAt = DateTime(0);

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
        onHide: () => _timer?.cancel(),
        onShow: () {
          if (_payload == null && _loading) return; // still opening
          _startPolling();
          _load(silent: true);
        });
    _initialize();
  }

  Future<void> _initialize() async {
    await _load();

    if (!mounted) return;

    await _connectSocket();

    if (mounted) _startPolling();
  }

  /// Stands in for the live connection whenever that is down.
  void _startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(_pollInterval, (_) {
      if (!_socketConnected || _payload == null) _load(silent: true);
    });
  }

  void _centre(double latitude, double longitude) {
    if (_follow && _mapReady) {
      _mapController.move(
          LatLng(latitude, longitude), _mapController.camera.zoom);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _life.dispose();

    if (_joinedBusId != null) {
      _socket?.emit('leaveBusRoom', {'busId': _joinedBusId});
    }

    _socket?.off('connect');
    _socket?.off('disconnect');
    _socket?.off('connect_error');
    _socket?.off('busLocationUpdated');
    _socket?.off('busTripStarted');
    _socket?.off('busTripEnded');
    _socket?.dispose();
    _mapController.dispose();

    super.dispose();
  }

  Future<String?> _getAuthToken() async {
    final token = SessionVault.token?.trim();
    return token == null || token.isEmpty ? null : token;
  }

  Future<void> _connectSocket() async {
    final token = await _getAuthToken();

    if (!mounted) return;

    if (token == null) {
      setState(() {
        _socketConnected = false;
      });
      return;
    }

    final origin = Uri.parse(ApiService.baseUrl).origin;

    _socket?.dispose();

    _socket = io.io(
      origin,
      <String, dynamic>{
        'transports': ['websocket'],
        'autoConnect': false,
        'reconnection': true,
        'reconnectionAttempts': 1000000,
        'reconnectionDelay': 2000,
        'auth': {'token': token},
        'extraHeaders': {
          'Authorization': 'Bearer $token',
        },
      },
    );

    _socket!
      ..on('connect', (_) {
        if (!mounted) return;

        final again = _joinedBusId != null;
        setState(() {
          _socketConnected = true;
          _joinedBusId = null; // the server forgets rooms on disconnect
        });

        _joinAssignedBusRoom();
        if (again) _load(silent: true); // what was missed
      })
      ..on('disconnect', (_) {
        if (!mounted) return;

        setState(() {
          _socketConnected = false;
        });
      })
      ..on('connect_error', (error) {
        debugPrint('Bus socket connection error: $error');

        if (!mounted) return;

        setState(() {
          _socketConnected = false;
        });
      })
      ..on('busLocationUpdated', _handleBusLocationUpdated)
      ..on('busTripStarted', (_) {
        _load(silent: true);
      })
      ..on('busTripEnded', (data) {
        final event = _asStringMap(data);
        final currentBusId = _payload?['bus']?['id'];

        if (event == null ||
            currentBusId == null ||
            event['busId']?.toString() == currentBusId.toString()) {
          _load(silent: true);
        }
      })
      ..connect();
  }

  Map<String, dynamic>? _asStringMap(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    }

    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    return null;
  }

  void _joinAssignedBusRoom() {
    if (_socket?.connected != true) return;

    final busId = _payload?['bus']?['id'];
    if (busId == null) return;

    final nextBusId = busId.toString();

    if (_joinedBusId == nextBusId) return;

    if (_joinedBusId != null) {
      _socket?.emit('leaveBusRoom', {'busId': _joinedBusId});
    }

    _socket?.emit('joinBusRoom', {'busId': busId});
    _joinedBusId = nextBusId;
  }

  void _handleBusLocationUpdated(dynamic data) {
    final event = _asStringMap(data);

    if (event == null || !mounted) return;

    final assignedBusId = _payload?['bus']?['id'];
    final eventBusId = event['busId'];
    final activeTripId = _payload?['trip']?['id'];
    final eventTripId = event['tripId'];

    if (assignedBusId == null ||
        eventBusId == null ||
        eventBusId.toString() != assignedBusId.toString() ||
        activeTripId == null ||
        eventTripId == null ||
        eventTripId.toString() != activeTripId.toString()) {
      return;
    }

    final latitude = _toDouble(event['latitude']);
    final longitude = _toDouble(event['longitude']);

    if (latitude == null || longitude == null) return;

    setState(() {
      _payload ??= <String, dynamic>{};

      _payload!['tracking_status'] = 'live';
      _payload!['location'] = {
        'latitude': latitude,
        'longitude': longitude,
        'accuracy_meters': event['accuracyMeters'] ?? event['accuracy_meters'],
        'recorded_at': event['recordedAt'] ??
            event['recorded_at'] ??
            DateTime.now().toIso8601String(),
        'is_fresh': true,
      };

      final currentTrip = _asStringMap(_payload!['trip']);
      if (currentTrip != null) {
        currentTrip['status'] = 'started';
        _payload!['trip'] = currentTrip;
      }
    });

    _centre(latitude, longitude);
    _updateLocationDetails(latitude, longitude);
  }

  Future<void> _updateLocationDetails(double latitude, double longitude) async {
    final positionKey =
        '${latitude.toStringAsFixed(3)},${longitude.toStringAsFixed(3)}';
    if (_lastGeocodedPosition == positionKey) return;
    // OpenStreetMap allows light use only; a moving bus needs no more.
    final now = DateTime.now();
    if (now.difference(_lastGeocodedAt).inSeconds < 30) return;
    _lastGeocodedAt = now;

    _lastGeocodedPosition = positionKey;
    if (mounted) setState(() => _locationNameLoading = true);

    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': latitude.toString(),
        'lon': longitude.toString(),
        'zoom': '18',
        'addressdetails': '1',
      });
      final response = await http.get(
        uri,
        headers: const {
          'User-Agent': 'Pathseekers-School-App/1.0',
          'Accept-Language': 'en',
        },
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode != 200) return;
      final result = _asStringMap(jsonDecode(response.body));
      final name = result?['display_name']?.toString().trim();
      if (!mounted || name == null || name.isEmpty) return;
      setState(() => _locationName = name);
    } catch (error) {
      debugPrint('Unable to resolve bus location name: $error');
    } finally {
      if (mounted) setState(() => _locationNameLoading = false);
    }
  }

  Future<void> _load({bool silent = false}) async {
    if (!mounted) return;

    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final response = await ApiService.rawGet('/bus-trips/my-bus-live');

      dynamic decoded;

      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        decoded = null;
      }

      if (response.statusCode == 403) {
        throw const _BusTrackingException(
          'Bus tracking is not switched on for this account.',
        );
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final responseMap = _asStringMap(decoded);
        final message = responseMap?['message'] ??
            responseMap?['error'] ??
            'Live bus tracking is temporarily unavailable.';

        throw _BusTrackingException(message.toString());
      }

      final responseMap = _asStringMap(decoded);

      if (responseMap == null) {
        throw const _BusTrackingException(
          'The server returned an invalid tracking response.',
        );
      }

      if (!mounted) return;

      setState(() {
        _payload = responseMap;
        _loading = false;
        _error = null;
        _offline = false;
      });

      _joinAssignedBusRoom();

      final location = _asStringMap(_payload?['location']);
      final latitude = _toDouble(location?['latitude']);
      final longitude = _toDouble(location?['longitude']);
      if (latitude != null && longitude != null) {
        _centre(latitude, longitude);
        _updateLocationDetails(latitude, longitude);
      }
    } catch (error) {
      if (!mounted) return;
      debugPrint('Bus tracking failed: ${error.runtimeType}');
      setState(() {
        _loading = false;
        _offline = _payload != null;
        if (_payload == null) {
          _error = switch (error) {
            _BusTrackingException(:final message) => message,
            TimeoutException() =>
              'The server took too long to answer. Please try again.',
            _ => 'Bus tracking could not be loaded. Please try again.',
          };
        }
      });
    }
  }

  double? _toDouble(dynamic value) {
    if (value == null) return null;
    return double.tryParse(value.toString());
  }

  String _friendlyTrackingStatus({
    required String trackingStatus,
    required Map<String, dynamic>? trip,
    required bool hasLocation,
  }) {
    switch (trackingStatus) {
      case 'not_assigned':
        return 'Bus not assigned';
      case 'trip_not_started':
        return 'Trip not started';
      case 'waiting_for_location':
        return 'Waiting for driver location';
      case 'stale':
        return 'Location may be delayed';
      case 'live':
        return 'Bus is on the way';
      default:
        if (trip == null) return 'Trip not started';
        if (hasLocation) return 'Bus is on the way';
        return 'Location temporarily unavailable';
    }
  }

  static Tone _tone(String status) => switch (status) {
        'live' => Tone.success,
        'waiting_for_location' => Tone.info,
        'not_assigned' => Tone.neutral,
        _ => Tone.warning,
      };

  Future<void> _openMaps(String query) async {
    var ok = false;
    try {
      ok = await launchUrl(
          Uri.https(
              'www.google.com', '/maps/search/', {'api': '1', 'query': query}),
          mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && mounted) {
      toast(context, 'Google Maps could not be opened.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Bus tracking')),
        body: FamilyPage(
          onRefresh: () => _load(silent: _payload != null),
          children: _payload == null
              ? [
                  if (_error != null)
                    ErrorState(_error!, onRetry: _load)
                  else
                    const Skeleton(count: 4, height: 120)
                ]
              : _content(context, _payload!),
        ),
      );

  List<Widget> _content(BuildContext context, Json d) {
    final person = _asStringMap(d['person']) ??
        _asStringMap(d['employee']) ??
        _asStringMap(d['student']) ??
        const <String, dynamic>{};
    final bus = _asStringMap(d['bus']);
    final trip = _asStringMap(d['trip']);
    final location = _asStringMap(d['location']);
    final stops = _asStringMap(d['assignment']);
    final latitude = _toDouble(location?['latitude']);
    final longitude = _toDouble(location?['longitude']);
    final hasLocation = latitude != null && longitude != null;
    final status = d['tracking_status']?.toString().trim().toLowerCase() ??
        (hasLocation ? 'live' : 'trip_not_started');
    final label = _friendlyTrackingStatus(
        trackingStatus: status, trip: trip, hasLocation: hasLocation);
    final busName = bus == null
        ? null
        : [
            if (J.str(bus, 'bus_no') case final String n) 'Bus $n',
            if (J.str(bus, 'reg_no') case final String r) r,
          ].join(' · ');
    final tripName = switch (J.token(trip ?? const {}, 'trip_type')) {
      'pickup' => 'Pickup trip',
      'drop' => 'Drop trip',
      _ => 'Trip'
    };
    return [
      PageHero(
        title: label,
        subtitle: [
          if (busName != null && busName.isNotEmpty) busName,
          if (J.str(person, 'name') case final String n) n,
        ].join('\n'),
        icon: Icons.directions_bus_rounded,
      ),
      const SizedBox(height: Space.m),
      if (_offline)
        const Padding(
          padding: EdgeInsets.only(bottom: Space.m),
          child: ToneNote(Icons.cloud_off_rounded,
              'The school server cannot be reached. This may be out of date.',
              tone: Tone.warning),
        ),
      if (hasLocation)
        TCard(
          padding: EdgeInsets.zero,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
                height: context.isWide ? 420 : 280,
                child: _map(context, latitude, longitude)),
            Padding(
              padding: const EdgeInsets.all(Space.l),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_locationName != null)
                      Text(_locationName!, style: context.text.titleSmall)
                    else if (_locationNameLoading)
                      const Text('Finding the place name…'),
                    const SizedBox(height: Space.xs),
                    Text(
                        [
                          'Updated ${J.dayTime(location?['recorded_at'])}',
                          if (trip != null)
                            '$tripName started ${J.dayTime(trip['started_at'])}',
                        ].join('\n'),
                        style: context.text.bodySmall
                            ?.copyWith(color: context.tpis.textSoft)),
                    const SizedBox(height: Space.s),
                    Wrap(
                        spacing: Space.s,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          StatusPill(
                              status == 'live' && !_offline
                                  ? 'Live'
                                  : 'May be delayed',
                              tone: _offline ? Tone.warning : _tone(status)),
                          TextButton.icon(
                              onPressed: () =>
                                  _openMaps('$latitude,$longitude'),
                              icon: const Icon(Icons.map_rounded),
                              label: const Text('Open in Google Maps')),
                        ]),
                  ]),
            ),
          ]),
        )
      else
        TCard(
          child: EmptyState(
              icon: Icons.location_off_rounded,
              title: 'No live location now',
              message: status == 'not_assigned'
                  ? 'The school has not assigned a bus yet.'
                  : 'The map appears here when the driver starts the trip.'),
        ),
      if (stops != null) ...[
        const SectionTitle('Your stops'),
        _stop(context, 'Pickup', Icons.login_rounded, stops),
        _stop(context, 'Drop', Icons.logout_rounded, stops),
        Text(
            'You are alerted when the bus is within '
            '${J.str(stops, 'notification_radius_meters') ?? '1500'} m of the stop.',
            style:
                context.text.bodySmall?.copyWith(color: context.tpis.textSoft)),
      ],
    ];
  }

  Widget _map(BuildContext context, double latitude, double longitude) =>
      Stack(children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: LatLng(latitude, longitude),
            initialZoom: 15,
            minZoom: 4,
            maxZoom: 19,
            onMapReady: () => _mapReady = true,
            onPositionChanged: (_, byHand) {
              if (byHand && _follow) setState(() => _follow = false);
            },
          ),
          children: [
            TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.pathseeker.international',
                maxZoom: 19),
            MarkerLayer(markers: [
              Marker(
                point: LatLng(latitude, longitude),
                width: 52,
                height: 52,
                child: Semantics(
                  label: 'Bus',
                  child: Container(
                    decoration: BoxDecoration(
                        color: Brand.pathseeker,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3)),
                    child: const Icon(Icons.directions_bus_rounded,
                        color: Colors.white, size: 26),
                  ),
                ),
              ),
            ]),
            const RichAttributionWidget(attributions: [
              TextSourceAttribution('OpenStreetMap contributors')
            ]),
          ],
        ),
        if (!_follow)
          Positioned(
            top: Space.m,
            right: Space.m,
            child: FilledButton.icon(
                onPressed: () {
                  setState(() => _follow = true);
                  _centre(latitude, longitude);
                },
                icon: const Icon(Icons.my_location_rounded, size: 18),
                label: const Text('Follow bus')),
          ),
      ]);

  Widget _stop(BuildContext context, String title, IconData icon, Json a) {
    final k = title.toLowerCase();
    final address = J.str(a, '${k}_address');
    final latitude = _toDouble(a['${k}_latitude']);
    final longitude = _toDouble(a['${k}_longitude']);
    final query = latitude != null && longitude != null
        ? '$latitude,$longitude'
        : address;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s),
      child: TCard(
        onTap: query == null ? null : () => _openMaps(query),
        padding: const EdgeInsets.all(Space.m),
        child: Row(children: [
          IconBadge(icon, size: 40),
          const SizedBox(width: Space.m),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: context.text.bodySmall
                      ?.copyWith(color: context.tpis.textSoft)),
              Text(J.str(a, '${k}_stop') ?? 'Not set',
                  style: context.text.titleSmall),
              if (address != null) Text(address),
            ]),
          ),
          if (query != null)
            Icon(Icons.map_rounded,
                semanticLabel: 'Open in Google Maps',
                color: context.scheme.primary),
        ]),
      ),
    );
  }
}

class _BusTrackingException implements Exception {
  final String message;

  const _BusTrackingException(this.message);

  @override
  String toString() => message;
}
