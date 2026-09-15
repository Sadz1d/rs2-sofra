import 'package:flutter/material.dart';

class Shift {
  const Shift({
    required this.id,
    required this.employeeId,
    required this.userId,
    required this.userName,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.note,
  });

  final int id;
  final int employeeId;
  final int userId;
  final String userName;
  final DateTime date;
  final TimeOfDay startTime;
  final TimeOfDay endTime;
  final String? note;

  factory Shift.fromJson(Map<String, dynamic> json) => Shift(
        id: json['id'] as int,
        employeeId: json['employeeId'] as int,
        userId: json['userId'] as int,
        userName: json['userName'] as String,
        date: DateTime.parse(json['date'] as String),
        startTime: _parseTime(json['startTime'] as String),
        endTime: _parseTime(json['endTime'] as String),
        note: json['note'] as String?,
      );

  static TimeOfDay _parseTime(String value) {
    final parts = value.split(':');
    return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
  }
}

String formatTimeOfDay(TimeOfDay time) => '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
