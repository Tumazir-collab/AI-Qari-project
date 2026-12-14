import 'package:flutter/material.dart';
import 'flowing_scene_header.dart';

class CourtyardHeader extends StatelessWidget {
  const CourtyardHeader({
    required this.title,
    this.subtitle,
    this.guideAsset,
    this.actionLabel,
    this.onAction,
    super.key,
  });
  final String title;
  final String? subtitle, guideAsset, actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => FlowingSceneHeader(
    title: title,
    subtitle: subtitle,
    guideAsset: guideAsset,
    actionLabel: actionLabel,
    onAction: onAction,
    minHeight: actionLabel == null ? 160 : 210,
  );
}
