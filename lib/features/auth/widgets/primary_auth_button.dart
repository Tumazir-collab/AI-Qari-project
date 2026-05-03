import 'package:flutter/material.dart';
import '../../../shared/index.dart';

class PrimaryAuthButton extends StatelessWidget {
  const PrimaryAuthButton({
    required this.label,
    required this.onPressed,
    this.loading = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return AppPrimaryAuthButton(
      label: label,
      onPressed: onPressed,
      loading: loading,
    );
  }
}