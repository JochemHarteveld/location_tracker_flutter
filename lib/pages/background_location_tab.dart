import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../widgets/gradient_icon_container.dart';
import '../widgets/tracking_indicator.dart';

const platform = MethodChannel(
  'com.example.location_app_demo/location_service',
);

class BackgroundLocationTab extends StatefulWidget {
  final bool simulateNoGPS;

  const BackgroundLocationTab({super.key, this.simulateNoGPS = false});

  @override
  State<BackgroundLocationTab> createState() => _BackgroundLocationTabState();
}

class _BackgroundLocationTabState extends State<BackgroundLocationTab>
    with AutomaticKeepAliveClientMixin {
  double? _latitude;
  double? _longitude;
  DateTime? _timestamp;
  bool _isTracking = false;
  bool _simulateNoGPS = false;
  String _statusMessage =
      'Start native background tracking to receive location updates even when app is closed';
  final List<Map<String, dynamic>> _locationHistory = [];
  Timer? _pollingTimer;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _simulateNoGPS = widget.simulateNoGPS;
    _loadTrackingState();
    _loadStoredLocations();
  }

  Future<void> _loadTrackingState() async {
    final prefs = await SharedPreferences.getInstance();
    final isTracking = prefs.getBool('native_tracking_active') ?? false;

    if (mounted) {
      setState(() {
        _isTracking = isTracking;
        if (_isTracking) {
          _statusMessage =
              'Background tracking active (restored from previous session)';
          _startPolling();
        }
      });
    }
  }

  @override
  void didUpdateWidget(BackgroundLocationTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.simulateNoGPS != widget.simulateNoGPS) {
      setState(() {
        _simulateNoGPS = widget.simulateNoGPS;
      });
    }
  }

  Future<void> _loadStoredLocations() async {
    try {
      final Map<dynamic, dynamic> result = await platform.invokeMethod(
        'getStoredLocations',
      );

      if (mounted) {
        setState(() {
          _latitude = result['latitude'] != null
              ? double.parse(result['latitude'])
              : null;
          _longitude = result['longitude'] != null
              ? double.parse(result['longitude'])
              : null;

          final timestamp = result['timestamp'] as int?;
          if (timestamp != null && timestamp > 0) {
            _timestamp = DateTime.fromMillisecondsSinceEpoch(timestamp);
          }

          // Parse history
          final historyJson = result['history'] as String?;
          if (historyJson != null) {
            _locationHistory.clear();
            final List<dynamic> historyList = jsonDecode(historyJson);
            for (var item in historyList.take(10)) {
              _locationHistory.add({
                'latitude': item['latitude'],
                'longitude': item['longitude'],
                'timestamp': DateTime.fromMillisecondsSinceEpoch(
                  item['timestamp'],
                ),
              });
            }
          }

          if (_latitude != null && _longitude != null) {
            _statusMessage = _isTracking
                ? 'Background tracking active - last update received'
                : 'Location data loaded from storage';
          }
        });
      }
    } catch (e) {
      print('Error loading stored locations: $e');
    }
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  Future<void> _startTracking() async {
    setState(() {
      _statusMessage = 'Starting native background location service...';
    });

    try {
      await platform.invokeMethod('startNativeLocationService');

      // Save tracking state
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('native_tracking_active', true);

      setState(() {
        _isTracking = true;
        _statusMessage =
            'Native background tracking active - updates every 10 seconds';
      });

      // Poll for updates every 5 seconds to refresh UI
      _startPolling();
    } catch (e) {
      setState(() {
        _isTracking = false;
        _statusMessage = 'Failed to start tracking: ${e.toString()}';
      });
      print('Error starting native location service: $e');
    }
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(
      const Duration(seconds: 5),
      (timer) => _loadStoredLocations(),
    );
  }

  Future<void> _stopTracking() async {
    try {
      await platform.invokeMethod('stopNativeLocationService');
      _pollingTimer?.cancel();

      // Clear tracking state
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('native_tracking_active', false);

      setState(() {
        _isTracking = false;
        _statusMessage = 'Background tracking stopped';
      });
    } catch (e) {
      print('Error stopping native location service: $e');
    }
  }

  Widget _buildLocationHistoryTable() {
    if (_locationHistory.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: Center(
            child: Text(
              'No location history yet',
              style: TextStyle(color: Colors.grey),
            ),
          ),
        ),
      );
    }

    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 20,
          headingRowHeight: 40,
          dataRowMinHeight: 32,
          dataRowMaxHeight: 40,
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
                'Time',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
          rows: List.generate(_locationHistory.length, (index) {
            final location = _locationHistory[index];
            final timestamp = location['timestamp'] as DateTime;
            return DataRow(
              cells: [
                DataCell(Text('${index + 1}')),
                DataCell(Text(location['latitude'].toStringAsFixed(6))),
                DataCell(Text(location['longitude'].toStringAsFixed(6))),
                DataCell(
                  Text(
                    '${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}:${timestamp.second.toString().padLeft(2, '0')}',
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Action Button at Top
          Center(
            child: ElevatedButton.icon(
              onPressed: _isTracking ? _stopTracking : _startTracking,
              icon: Icon(_isTracking ? Icons.stop : Icons.play_arrow, size: 20),
              label: Text(_isTracking ? 'Stop Tracking' : 'Start Tracking'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _isTracking ? Colors.red : Colors.green,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Status Message
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 20, color: Colors.blue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _statusMessage,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 8),

          // Info Card
          Card(
            color: Colors.green.shade50,
            child: const Padding(
              padding: EdgeInsets.all(12.0),
              child: Row(
                children: [
                  Icon(Icons.check_circle, size: 20, color: Colors.green),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Native service: Works even when app is completely closed',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 8),

          // Tracking Indicator
          if (_isTracking && !_simulateNoGPS) const TrackingIndicator(),

          const SizedBox(height: 8),

          // GPS Icon and Current Location
          GradientIconContainer(
            icon: Icons.cloud_done,
            color: Colors.purple,
            gradientColors: const [Colors.purple, Colors.deepPurple],
            size: 40,
            padding: 12,
          ),

          const SizedBox(height: 8),

          // Latitude Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Row(
                children: [
                  const Icon(Icons.place, size: 20),
                  const SizedBox(width: 8),
                  const Text(
                    'Latitude:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _latitude?.toStringAsFixed(6) ?? 'N/A',
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Longitude Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Row(
                children: [
                  const Icon(Icons.place, size: 20),
                  const SizedBox(width: 8),
                  const Text(
                    'Longitude:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _longitude?.toStringAsFixed(6) ?? 'N/A',
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Timestamp Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Row(
                children: [
                  const Icon(Icons.access_time, size: 20),
                  const SizedBox(width: 8),
                  const Text(
                    'Timestamp:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _timestamp != null
                          ? '${_timestamp!.day.toString().padLeft(2, '0')}/${_timestamp!.month.toString().padLeft(2, '0')}/${_timestamp!.year} ${_timestamp!.hour.toString().padLeft(2, '0')}:${_timestamp!.minute.toString().padLeft(2, '0')}:${_timestamp!.second.toString().padLeft(2, '0')}'
                          : 'N/A',
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Location History Table
          const Text(
            'Last 10 Locations',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          _buildLocationHistoryTable(),
        ],
      ),
    );
  }
}
