// ==========================================
// APARTADO: Ayudante de Fotos del Vehículo
// DESCRIPCIÓN: Utilidades para renderizar, procesar y seleccionar las fotos del estado físico del vehículo.
// ==========================================

import 'package:shared_preferences/shared_preferences.dart';

class VehiclePhotoHelper {
  static const String _prefix = 'vehicle_photo_';

  /// Guarda la ruta local de la foto del vehículo.
  static Future<void> savePhotoPath(String vehicleId, String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_prefix$vehicleId', path);
  }

  /// Recupera la ruta local de la foto del vehículo, si existe.
  static Future<String?> getPhotoPath(String vehicleId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_prefix$vehicleId');
  }

  /// Elimina la ruta de la foto asociada al vehículo.
  static Future<void> deletePhotoPath(String vehicleId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_prefix$vehicleId');
  }
}
