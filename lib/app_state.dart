import 'package:flutter/foundation.dart';
import 'models.dart';

class GearLogState extends ChangeNotifier {
  bool signedIn = false;
  String displayName = 'GearLog User';
  String selectedVehicleId = 'v1';
  bool kmUnit = true;
  bool darkMode = false;

  final List<Vehicle> vehicles = [
    Vehicle(
      id: 'v1',
      nickname: 'Daily Car',
      registration: 'ABC-1234',
      make: 'Toyota',
      model: 'Corolla',
      year: 2021,
      fuelType: 'Petrol',
      odometerKm: 45000,
    ),
  ];

  final List<ServiceRecord> records = [
    ServiceRecord(
      id: 'r1',
      type: 'service',
      date: DateTime(2026, 1, 1),
      odometerKm: 40000,
      cost: 18500,
      workshop: 'Central Auto',
      description: 'Engine oil and filter',
    ),
  ];

  final List<String> alerts = [
    'Engine oil: estimated to be due in 89 days',
  ];

  Vehicle get selectedVehicle =>
      vehicles.firstWhere((vehicle) => vehicle.id == selectedVehicleId);

  void signIn() {
    signedIn = true;
    notifyListeners();
  }

  void signOut() {
    signedIn = false;
    notifyListeners();
  }

  void addVehicle(Vehicle vehicle) {
    vehicles.add(vehicle);
    selectedVehicleId = vehicle.id;
    notifyListeners();
  }

  void addRecord(ServiceRecord record) {
    records.add(record);
    records.sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();
  }

  void toggleUnit() {
    kmUnit = !kmUnit;
    notifyListeners();
  }

  void toggleTheme() {
    darkMode = !darkMode;
    notifyListeners();
  }

  void selectVehicle(String vehicleId) {
    selectedVehicleId = vehicleId;
    notifyListeners();
  }
}
