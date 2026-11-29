import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, String)>[
      (Icons.directions_car_rounded, 'Vehicles', '/vehicles'),
      (Icons.build_circle_rounded, 'Planner', '/planner'),
      (Icons.insights_rounded, 'Analytics', '/analytics'),
      (Icons.folder_rounded, 'Documents', '/documents'),
      (Icons.qr_code_2_rounded, 'Service Passport', '/passport'),
      (Icons.handyman_rounded, 'Garage entries', '/technician'),
      (Icons.settings_rounded, 'Settings', '/settings'),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(children: [for (final i in items) ListTile(leading: Icon(i.$1), title: Text(i.$2), trailing: const Icon(Icons.chevron_right_rounded), onTap: () => context.push(i.$3))]),
    );
  }
}
