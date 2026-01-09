import 'package:flutter/material.dart';

class GradientIconContainer extends StatelessWidget {
  final IconData icon;
  final Color color;
  final List<Color> gradientColors;
  final double size;
  final double padding;

  const GradientIconContainer({
    super.key,
    required this.icon,
    required this.color,
    required this.gradientColors,
    this.size = 80,
    this.padding = 24,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Icon(icon, size: size, color: color),
    );
  }
}
