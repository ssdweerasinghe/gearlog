class Vehicle {
  Vehicle({
    required this.id,
    required this.nickname,
    required this.registration,
    required this.make,
    required this.model,
    required this.year,
    required this.fuelType,
    required this.odometerKm,
  });

  final String id;
  final String nickname;
  final String registration;
  final String make;
  final String model;
  final int year;
  final String fuelType;
  final int odometerKm;
}

class ServiceRecord {
  ServiceRecord({
    required this.id,
    required this.type,
    required this.date,
    required this.odometerKm,
    required this.cost,
    required this.workshop,
    required this.description,
    this.verified = true,
  });

  final String id;
  final String type;
  final DateTime date;
  final int odometerKm;
  final double cost;
  final String workshop;
  final String description;
  final bool verified;
}

class ScheduleResult {
  ScheduleResult({
    required this.label,
    required this.status,
    required this.nextDue,
    required this.nextDueKm,
    required this.wear,
    required this.explanation,
  });

  final String label;
  final String status;
  final DateTime nextDue;
  final int nextDueKm;
  final double wear;
  final String explanation;
}
