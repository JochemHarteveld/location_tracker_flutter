import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../widgets/gradient_icon_container.dart';
import '../widgets/tracking_indicator.dart';

class ForegroundLocationTab extends StatefulWidget {
  final bool simulateNoGPS;

  const ForegroundLocationTab({super.key, this.simulateNoGPS = false});

  @override
  State<ForegroundLocationTab> createState() => _ForegroundLocationTabState();
}

class _ForegroundLocationTabState extends State<ForegroundLocationTab>
    with AutomaticKeepAliveClientMixin {
  StreamSubscription<Position>? _positionStreamSubscription;
  double? _latitude;
  double? _longitude;
  DateTime? _timestamp;
  String _statusMessage = 'Get a single location or start continuous tracking';
  bool _isLoading = false;
  bool _isTracking = false;
  bool _simulateNoGPS = false;
  final List<Map<String, dynamic>> _locationHistory = [];

  @override
  bool get wantKeepAlive => true;

  @override
  void didUpdateWidget(ForegroundLocationTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.simulateNoGPS != widget.simulateNoGPS) {
      setState(() {
        _simulateNoGPS = widget.simulateNoGPS;
      });
      if (_simulateNoGPS) {
        _showLastKnownPosition();
      } else if (_isTracking) {
        setState(() {
          _statusMessage = 'Tracking active - receiving updates...';
        });
      } else {
        setState(() {
          _statusMessage = 'Get a single location or start continuous tracking';
        });
      }
    }
  }

  Future<void> _showLastKnownPosition() async {
    final position = await Geolocator.getLastKnownPosition();
    if (position != null) {
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
        _timestamp = position.timestamp;
        _statusMessage = 'No GPS signal - Showing last known position (cached)';
      });
    } else {
      setState(() {
        _statusMessage = 'No GPS signal - No last known position available';
      });
    }
  }

  @override
  void dispose() {
    _positionStreamSubscription?.cancel();
    super.dispose();
  }

  Future<bool> _checkPermissions() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      setState(() {
        _statusMessage = 'Opening location settings...';
      });
      await Geolocator.openLocationSettings();
      setState(() {
        _statusMessage = 'Please enable location services and try again.';
      });
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        setState(() {
          _statusMessage = 'Location permissions are denied.';
        });
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      setState(() {
        _statusMessage = 'Location permissions are permanently denied.';
      });
      return false;
    }

    return true;
  }

  Future<void> _getCurrentLocation() async {
    if (!await _checkPermissions()) return;

    if (_simulateNoGPS) {
      await _showLastKnownPosition();
      return;
    }

    setState(() {
      _isLoading = true;
      _statusMessage = 'Fetching location...';
    });

    try {
      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
        _timestamp = position.timestamp;
        _statusMessage = 'Location retrieved successfully';
        _isLoading = false;

        // Add to history
        _locationHistory.insert(0, {
          'latitude': position.latitude,
          'longitude': position.longitude,
          'timestamp': position.timestamp,
        });
        if (_locationHistory.length > 10) {
          _locationHistory.removeLast();
        }
      });
    } catch (e) {
      setState(() {
        _statusMessage = 'Error: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _startTracking() async {
    if (!await _checkPermissions()) return;

    final locationSettings = Platform.isAndroid
        ? AndroidSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 0,
            forceLocationManager: false,
            intervalDuration: const Duration(seconds: 5),
          )
        : AppleSettings(
            accuracy: LocationAccuracy.high,
            activityType: ActivityType.other,
            distanceFilter: 0,
            pauseLocationUpdatesAutomatically: false,
            showBackgroundLocationIndicator: true,
          );

    setState(() {
      _isTracking = true;
      _statusMessage = 'Tracking active - receiving updates...';
    });

    _positionStreamSubscription?.cancel();

    _positionStreamSubscription =
        Geolocator.getPositionStream(locationSettings: locationSettings).listen(
          (Position position) {
            if (mounted && !_simulateNoGPS) {
              setState(() {
                _latitude = position.latitude;
                _longitude = position.longitude;
                _timestamp = position.timestamp;
                _statusMessage = 'Tracking active - last update received';

                // Add to history (keep only last 10)
                _locationHistory.insert(0, {
                  'latitude': position.latitude,
                  'longitude': position.longitude,
                  'timestamp': position.timestamp,
                });
                if (_locationHistory.length > 10) {
                  _locationHistory.removeLast();
                }
              });
            } else if (mounted && _simulateNoGPS) {
              _showLastKnownPosition();
            }
          },
          onError: (error) {
            if (mounted) {
              setState(() {
                _statusMessage = 'Error: $error';
              });
            }
          },
          cancelOnError: false,
        );
  }

  void _stopTracking() {
    _positionStreamSubscription?.cancel();
    setState(() {
      _isTracking = false;
      _statusMessage = 'Tracking stopped';
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Action Buttons at Top
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              ElevatedButton.icon(
                onPressed: _isLoading || _isTracking
                    ? null
                    : _getCurrentLocation,
                icon: _isLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location, size: 20),
                label: Text(_isLoading ? 'Loading...' : 'Get Location'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                ),
              ),
              if (!_isTracking)
                ElevatedButton.icon(
                  onPressed: _startTracking,
                  icon: const Icon(Icons.play_arrow, size: 20),
                  label: const Text('Start Tracking'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                  ),
                )
              else
                ElevatedButton.icon(
                  onPressed: _stopTracking,
                  icon: const Icon(Icons.stop, size: 20),
                  label: const Text('Stop Tracking'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                  ),
                ),
            ],
          ),
          if (_isTracking) ...[
            const SizedBox(height: 12),
            const Center(child: TrackingIndicator()),
          ],
          const SizedBox(height: 20),

          // Compact Icon and Current Location
          Row(
            children: [
              GradientIconContainer(
                icon: _isTracking
                    ? Icons.gps_fixed
                    : _isLoading
                    ? Icons.gps_not_fixed
                    : Icons.location_searching,
                color: _isTracking
                    ? Colors.green
                    : _isLoading
                    ? Colors.blue
                    : Colors.orange,
                size: 40,
                padding: 12,
                gradientColors: _isTracking
                    ? [
                        Colors.green.shade800.withOpacity(0.3),
                        Colors.green.shade600.withOpacity(0.2),
                      ]
                    : _isLoading
                    ? [
                        Colors.blue.shade800.withOpacity(0.3),
                        Colors.blue.shade600.withOpacity(0.2),
                      ]
                    : [
                        Colors.orange.shade800.withOpacity(0.3),
                        Colors.orange.shade600.withOpacity(0.2),
                      ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_latitude != null && _longitude != null) ...[
                      _buildCompactInfo('Lat', _latitude!.toStringAsFixed(6)),
                      const SizedBox(height: 4),
                      _buildCompactInfo('Lng', _longitude!.toStringAsFixed(6)),
                      const SizedBox(height: 4),
                      if (_timestamp != null)
                        _buildCompactInfo(
                          'Time',
                          '${_timestamp!.toLocal()}'
                              .split('.')[0]
                              .substring(11),
                        ),
                    ] else
                      Text(
                        _statusMessage,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Location History Table
          Text(
            'Location History',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          _buildLocationHistoryTable(),
        ],
      ),
    );
  }

  Widget _buildCompactInfo(String label, String value) {
    return Row(
      children: [
        SizedBox(
          width: 40,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildLocationHistoryTable() {
    if (_locationHistory.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Center(
            child: Text(
              'No location data yet',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ),
      );
    }

    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 40,
          dataRowHeight: 36,
          columnSpacing: 20,
          columns: const [
            DataColumn(
              label: Text('#', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            DataColumn(
              label: Text(
                'Latitude',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            DataColumn(
              label: Text(
                'Longitude',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            DataColumn(
              label: Text(
                'Timestamp',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
          rows: _locationHistory.asMap().entries.map((entry) {
            final index = entry.key;
            final location = entry.value;
            return DataRow(
              cells: [
                DataCell(Text('${index + 1}')),
                DataCell(Text(location['latitude'].toStringAsFixed(6))),
                DataCell(Text(location['longitude'].toStringAsFixed(6))),
                DataCell(
                  Text(
                    '${location['timestamp'].toLocal()}'
                        .split('.')[0]
                        .substring(11),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}
