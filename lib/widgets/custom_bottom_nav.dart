import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:ai_interview/config/app_icons.dart';
import 'package:ai_interview/config/app_routes.dart';

class CustomBottomNav extends StatelessWidget {
  final String activeRoute;

  const CustomBottomNav({
    super.key,
    required this.activeRoute,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 75,
      margin: const EdgeInsets.only(top: 8, bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(100),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D173674),
            blurRadius: 9.15,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildNavItem(
            context,
            iconPath: AppIcons.icHome,
            label: 'Home',
            route: AppRoutes.home,
          ),
          _buildNavItem(
            context,
            iconPath: AppIcons.icProgress,
            label: 'Progress',
            route: AppRoutes.progress,
          ),
          _buildNavItem(
            context,
            iconPath: AppIcons.icHistory,
            label: 'History',
            route: AppRoutes.history,
          ),
          _buildNavItem(
            context,
            iconPath: AppIcons.icUser,
            label: 'Profile',
            route: AppRoutes.profile,
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem(
    BuildContext context, {
    required String iconPath,
    required String label,
    required String route,
  }) {
    final bool isActive = activeRoute == route;
    final color =
        isActive ? const Color(0xFF48AAFF) : const Color(0xFF9CA3AF);

    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: isActive
            ? null
            : () {
                if (route == AppRoutes.home) {
                  Navigator.pushReplacementNamed(context, route);
                } else {
                  Navigator.pushNamed(context, route);
                }
              },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset(
              iconPath,
              height: 24,
              width: 24,
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                fontFamily: 'Inter',
                height: 1,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
