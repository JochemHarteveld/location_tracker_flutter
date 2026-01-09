import 'package:flutter/material.dart';
import 'foreground_location_tab.dart';
import 'background_location_tab.dart';

class LocationPage extends StatefulWidget {
  const LocationPage({super.key});

  @override
  State<LocationPage> createState() => _LocationPageState();
}

class _LocationPageState extends State<LocationPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _simulateNoGPS = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('GPS Location Tracker'),
        elevation: 2,
        bottom: TabBar(
          controller: _tabController,
          indicatorWeight: 3,
          tabs: const [
            Tab(icon: Icon(Icons.touch_app), text: 'Foreground'),
            Tab(icon: Icon(Icons.loop), text: 'Background'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          ForegroundLocationTab(simulateNoGPS: _simulateNoGPS),
          BackgroundLocationTab(simulateNoGPS: _simulateNoGPS),
        ],
      ),
      bottomNavigationBar: BottomAppBar(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Row(
            children: [
              Icon(
                _simulateNoGPS ? Icons.gps_off : Icons.gps_fixed,
                color: _simulateNoGPS ? Colors.red : Colors.green,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _simulateNoGPS
                      ? 'Simulating no GPS signal (underground/tunnel)'
                      : 'GPS signal available',
                  style: TextStyle(
                    color: _simulateNoGPS ? Colors.red : Colors.green,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Switch(
                value: _simulateNoGPS,
                onChanged: (value) {
                  setState(() {
                    _simulateNoGPS = value;
                  });
                },
                activeColor: Colors.red,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
