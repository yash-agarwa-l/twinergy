import '../entities/alert.dart';
import '../entities/enums.dart';

abstract class AlertRepository {
  Future<List<Alert>> getAlerts(AlertStatus status);

  Future<Alert> acknowledge(int id, {required String by});
}
