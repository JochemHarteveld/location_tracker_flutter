import 'package:flutter/material.dart';

class TrackingIndicator extends StatelessWidget {
  const TrackingIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.green.shade900.withOpacity(0.3),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.green.shade300,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'Tracking in progress...',
              style: TextStyle(
                color: Colors.green.shade300,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
