import 'package:flutter/material.dart';

import '../../../../core/design_system/foundations/zora_colors.dart';

class OnboardingStatusBanner extends StatelessWidget {
  const OnboardingStatusBanner({
    super.key,
    required this.icon,
    required this.color,
    required this.message,
    required this.padding,
    required this.isTvLayout,
    required this.typographyScale,
  });

  final IconData icon;
  final Color color;
  final String message;
  final double padding;
  final bool isTvLayout;
  final double typographyScale;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: padding * 0.75),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 3,
            height: 23.5,
            margin: EdgeInsets.only(top: 2, right: 10.1),
            color: color,
          ),
          Icon(icon, color: color, size: 23.5),
          SizedBox(width: 8.4),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: ZoraColors.textSecondary,
                fontSize: 14.4,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
