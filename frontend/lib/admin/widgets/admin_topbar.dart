import 'package:flutter/material.dart';

class AdminTopbar extends StatelessWidget {
  final VoidCallback onMenuTap;
  final String? adminName;
  final bool showMenu;

  const AdminTopbar({
    super.key,
    required this.onMenuTap,
    this.adminName,
    this.showMenu = true,
  });

  @override
  Widget build(BuildContext context) {
    const inkBlue = Color(0xFF17324D);

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 520;
        return Container(
          height: 64,
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              if (showMenu) ...[
                IconButton(
                  icon: const Icon(Icons.menu, color: inkBlue),
                  onPressed: onMenuTap,
                  tooltip: 'Open navigation',
                ),
                const SizedBox(width: 8),
              ],
              const Expanded(
                child: Text(
                  'Platform Administration',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: inkBlue,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (!compact) ...[
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    adminName ?? 'Administrator',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: inkBlue,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              CircleAvatar(
                radius: 18,
                backgroundColor: const Color(0xFF1565C0),
                child: Text(
                  (adminName?.isNotEmpty == true
                          ? adminName![0]
                          : 'A')
                      .toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
