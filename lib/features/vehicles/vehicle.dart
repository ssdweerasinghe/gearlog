import '../../core/format.dart';

class Vehicle {
  const Vehicle({
    required this.id,
    required this.nickname,
    required this.regNo,
    required this.make,
    required this.model,
    required this.year,
    required this.fuelType,
    required this.odometerKm,
    this.odometerUpdatedAt,
    this.avgKmPerMonth = 1000,
    this.conditions = const [],
    this.archived = false,
  });

  final String id;
  final String nickname;
  final String regNo;
  final String make;
  final String model;
  final int year;
  final String fuelType;
  final double odometerKm;
  final DateTime? odometerUpdatedAt;
  final double avgKmPerMonth;
  final List<String> conditions;
  final bool archived;

  Vehicle withOdometer(double km) => Vehicle(
        id: id, nickname: nickname, regNo: regNo, make: make, model: model, year: year, fuelType: fuelType,
        odometerKm: km, odometerUpdatedAt: DateTime.now(), avgKmPerMonth: avgKmPerMonth, conditions: conditions, archived: archived,
      );

  String get title => nickname.isNotEmpty ? nickname : '$make $model';
  String get subtitle => '$make $model $year';

  factory Vehicle.fromMap(String id, Map<String, dynamic> m) {
    final usage = (m['usageProfile'] as Map?)?.cast<String, dynamic>() ?? const {};
    return Vehicle(
      id: id,
      nickname: (m['nickname'] ?? '') as String,
      regNo: (m['regNo'] ?? '') as String,
      make: (m['make'] ?? '') as String,
      model: (m['model'] ?? '') as String,
      year: (m['year'] as num?)?.toInt() ?? 0,
      fuelType: (m['fuelType'] ?? 'Petrol') as String,
      odometerKm: (m['odometerKm'] as num?)?.toDouble() ?? 0,
      odometerUpdatedAt: m['odometerUpdatedAt'] == null ? null : asDate(m['odometerUpdatedAt']),
      avgKmPerMonth: (usage['avgKmPerMonth'] as num?)?.toDouble() ?? 1000,
      conditions: ((usage['conditions'] as List?) ?? const []).cast<String>(),
      archived: (m['archived'] ?? false) as bool,
    );
  }

  Map<String, dynamic> usageMap() => {'avgKmPerMonth': avgKmPerMonth, 'conditions': conditions};
}
