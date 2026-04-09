import 'package:flutter/material.dart';

enum AlarmTrigger { onEntry, onExit }

class AlarmModel {
  final String id;
  final String name;
  final int radiusMeters;
  final AlarmTrigger trigger;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  bool isActive;

  AlarmModel({
    required this.id,
    required this.name,
    required this.radiusMeters,
    required this.trigger,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    this.isActive = false,
  });

  String get radiusLabel {
    if (radiusMeters >= 1000) {
      return '${(radiusMeters / 1000).toStringAsFixed(0)}km';
    }
    return '${radiusMeters}m';
  }

  String get triggerLabel =>
      trigger == AlarmTrigger.onEntry ? 'On Entry' : 'On Exit';
}
