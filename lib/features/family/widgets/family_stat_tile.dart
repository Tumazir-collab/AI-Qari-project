import 'package:flutter/material.dart';
import '../../../shared/index.dart';

class FamilyStatTile extends StatelessWidget {
  const FamilyStatTile({
    required this.icon,
    required this.label,
    required this.value,
    super.key,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return AppStatCard(
      icon: icon,
      label: label,
      value: value,
    );
  }
}