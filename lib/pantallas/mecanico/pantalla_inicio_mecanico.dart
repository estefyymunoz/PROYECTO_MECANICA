// ==========================================
// APARTADO: Pantalla de Inicio del Mecánico (Dashboard)
// DESCRIPCIÓN: Panel de control de los mecánicos para ver órdenes activas, autoasignarse vehículos y acceder al checklist de reparación.
// ==========================================

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../repositorios/repositorio_autenticacion.dart';
import '../../repositorios/repositorio_orden_trabajo.dart';
import 'pantalla_detalle_servicio_mecanico.dart';

class PantallaInicioMecanico extends StatefulWidget {
  const PantallaInicioMecanico({super.key});

  @override
  State<PantallaInicioMecanico> createState() => _PantallaInicioMecanicoState();
}

class _PantallaInicioMecanicoState extends State<PantallaInicioMecanico> {
  final _authRepository = AuthRepository();
  final _ordenRepository = OrdenTrabajoRepository();

  int _currentIndex = 0;
  bool _isLoading = false;
  String _nombreMecanico = 'Mecánico';
  String _mecanicoId = '';
  List<Map<String, dynamic>> _todasLasOrdenes = [];

  // ── Paleta de colores Premium Claro/Naranja (AutoMecanic) ─────────────────
  static const Color _bg = Color(0xFFF3F5F9);
  static const Color _surface = Colors.white;
  static const Color _surfaceLight = Color(0xFFEDF3FD);
  static const Color _primary = Color(0xFFFF7A00);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _border = Color(0xFFD0DBEC);

  RealtimeChannel? _realtimeChannel;

  @override
  void initState() {
    super.initState();
    _obtenerDatosMecanico();
    _cargarOrdenes();
    _suscribirRealtime();
  }

  void _suscribirRealtime() {
    try {
      _realtimeChannel = Supabase.instance.client
          .channel('public:ordenes_trabajo:mecanico')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'ordenes_trabajo',
            callback: (payload) {
              if (mounted) {
                _cargarOrdenes();
              }
            },
          )
          .subscribe();
    } catch (_) {}
  }

  @override
  void dispose() {
    if (_realtimeChannel != null) {
      Supabase.instance.client.removeChannel(_realtimeChannel!);
    }
    super.dispose();
  }

  void _obtenerDatosMecanico() {
    final user = _authRepository.currentUser;
    if (user != null) {
      _mecanicoId = user.id;
      final metadata = user.userMetadata;
      if (metadata != null && metadata['nombre'] != null) {
        setState(() {
          _nombreMecanico = metadata['nombre'].toString();
        });
      } else {
        setState(() {
          _nombreMecanico = user.email?.split('@').first ?? 'Mecánico';
        });
      }
    }
  }

  Future<void> _cargarOrdenes() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final List<Map<String, dynamic>> data =
          await _ordenRepository.obtenerOrdenesConVehiculos();
      if (mounted) {
        setState(() {
          _todasLasOrdenes = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _mostrarSnackBar(
          mensaje: 'Error al cargar las órdenes: ${e.toString().replaceFirst('Exception: ', '')}',
          esError: true,
        );
      }
    }
  }

  // ── Métodos Auxiliares de Extracción ─────────────────────────────────────
  Map<String, String>? _extraerMecanico(String observaciones) {
    final match = RegExp(r'\[Mecanico:\s*([^\s|]+)\s*\|\s*([^\]]+)\]')
        .firstMatch(observaciones);
    if (match != null) {
      return {
        'id': match.group(1)!.trim(),
        'nombre': match.group(2)!.trim(),
      };
    }
    return null;
  }

  Future<void> _autoasignarMecanico(String ordenId) async {
    setState(() => _isLoading = true);
    try {
      await _ordenRepository.asignarMecanicoAOrden(ordenId, _mecanicoId, _nombreMecanico);
      _mostrarSnackBar(mensaje: 'Te has asignado correctamente a esta orden.', esError: false);
      _cargarOrdenes();
    } catch (e) {
      setState(() => _isLoading = false);
      _mostrarSnackBar(mensaje: e.toString().replaceFirst('Exception: ', ''), esError: true);
    }
  }

  void _mostrarSnackBar({required String mensaje, required bool esError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(esError ? Icons.error_outline : Icons.check_circle_outline, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                mensaje,
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
              ),
            ),
          ],
        ),
        backgroundColor: esError ? const Color(0xFFD32F2F) : const Color(0xFF2E7D32),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // ── Lógica de Listado de Órdenes Según Pestaña ──────────────────────────
  List<Map<String, dynamic>> _filtrarOrdenes() {
    if (_currentIndex == 0) {
      // Todos los trabajos activos en el taller
      return _todasLasOrdenes.where((o) {
        final estado = (o['estado']?.toString() ?? '').toLowerCase();
        return estado != 'terminado' && estado != 'cancelado' && estado != 'entregado';
      }).toList();
    } else if (_currentIndex == 1) {
      // Mis trabajos pendientes
      return _todasLasOrdenes.where((o) {
        final estado = (o['estado']?.toString() ?? '').toLowerCase();
        final observaciones = o['observaciones']?.toString() ?? '';
        final mec = _extraerMecanico(observaciones);
        return estado != 'terminado' && estado != 'cancelado' && estado != 'entregado' && mec != null && mec['id'] == _mecanicoId;
      }).toList();
    } else {
      // Mi historial de trabajos completados
      return _todasLasOrdenes.where((o) {
        final estado = (o['estado']?.toString() ?? '').toLowerCase();
        final observaciones = o['observaciones']?.toString() ?? '';
        final mec = _extraerMecanico(observaciones);
        return (estado == 'terminado' || estado == 'entregado') && mec != null && mec['id'] == _mecanicoId;
      }).toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> ordenesAMostrar = _filtrarOrdenes();

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _surface,
        elevation: 0,
        title: Row(
          children: [
            const Icon(Icons.handyman_outlined, color: _primary),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Panel Técnico',
                  style: TextStyle(color: _textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Text(
                  'Hola, $_nombreMecanico',
                  style: const TextStyle(color: _textSecondary, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: _textPrimary),
            onPressed: _cargarOrdenes,
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
            onPressed: () async {
              await _authRepository.logout();
              if (context.mounted) {
                Navigator.pushReplacementNamed(context, '/login');
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildTabsNavigator(),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : (ordenesAMostrar.isEmpty ? _buildEmptyState() : _buildOrdersList(ordenesAMostrar)),
            ),
          ],
        ),
      ),
      floatingActionButton: _currentIndex == 0
          ? FloatingActionButton.extended(
              onPressed: _mostrarSelectorServicio,
              backgroundColor: _primary,
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text('Nueva Orden', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            )
          : null,
    );
  }

  void _mostrarSelectorServicio() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: _surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'Selecciona el Tipo de Servicio',
            style: TextStyle(color: _textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.handyman_rounded, color: _primary),
                title: const Text('🛠 Mecánica General', style: TextStyle(color: _textPrimary, fontWeight: FontWeight.bold)),
                subtitle: const Text('Motor, frenos, radiador, suspensión'),
                onTap: () {
                  Navigator.pop(context);
                  _abrirChecklist('mecanica');
                },
              ),
              const Divider(color: _border),
              ListTile(
                leading: const Icon(Icons.adjust_rounded, color: _primary),
                title: const Text('🛞 Cambio de Llantas / Alineación', style: TextStyle(color: _textPrimary, fontWeight: FontWeight.bold)),
                subtitle: const Text('Llantas, alineación, balanceo, presión'),
                onTap: () {
                  Navigator.pop(context);
                  _abrirChecklist('llantas');
                },
              ),
              const Divider(color: _border),
              ListTile(
                leading: const Icon(Icons.opacity_rounded, color: _primary),
                title: const Text('🛢 Cambio de Aceite / Filtros', style: TextStyle(color: _textPrimary, fontWeight: FontWeight.bold)),
                subtitle: const Text('Aceite, filtros de aceite y motor, aditivos'),
                onTap: () {
                  Navigator.pop(context);
                  _abrirChecklist('aceite');
                },
              ),
              const Divider(color: _border),
              ListTile(
                leading: const Icon(Icons.battery_charging_full_rounded, color: _primary),
                title: const Text('🔋 Revisión de Batería / Alternador', style: TextStyle(color: _textPrimary, fontWeight: FontWeight.bold)),
                subtitle: const Text('Batería, bornes, alternador, electrolito'),
                onTap: () {
                  Navigator.pop(context);
                  _abrirChecklist('bateria');
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _abrirChecklist(String serviceType) {
    Navigator.pushNamed(
      context,
      '/servicio_checklist',
      arguments: serviceType,
    ).then((value) {
      if (value == true) {
        _cargarOrdenes();
      }
    });
  }

  Widget _buildTabsNavigator() {
    return Container(
      color: _surface,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildTabButton(0, 'Pendientes', Icons.pending_actions_rounded),
          _buildTabButton(1, 'Mis Trabajos', Icons.construction_outlined),
          _buildTabButton(2, 'Completados', Icons.check_circle_outline_rounded),
        ],
      ),
    );
  }

  Widget _buildTabButton(int index, String label, IconData icon) {
    final bool isSelected = _currentIndex == index;
    return InkWell(
      onTap: () {
        setState(() {
          _currentIndex = index;
        });
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? _primary.withOpacity(0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? _primary : _textSecondary, size: 18),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? _primary : _textSecondary,
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    String msg = 'No hay vehículos pendientes en este momento.';
    if (_currentIndex == 1) msg = 'No tienes vehículos asignados en este momento.';
    if (_currentIndex == 2) msg = 'Aún no tienes trabajos completados.';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: _surfaceLight, shape: BoxShape.circle),
              child: Icon(
                _currentIndex == 2 ? Icons.folder_off_outlined : Icons.construction_outlined,
                color: _textSecondary,
                size: 48,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              msg,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _textSecondary, fontSize: 14.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrdersList(List<Map<String, dynamic>> ordenes) {
    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: ordenes.length,
      itemBuilder: (context, index) {
        final o = ordenes[index];
        final vehiculo = o['vehiculos'] as Map<String, dynamic>? ?? {};
        final cliente = vehiculo['usuarios'] as Map<String, dynamic>? ?? {};

        final String marca = vehiculo['marca']?.toString() ?? 'Auto';
        final String modelo = vehiculo['modelo']?.toString() ?? '';
        final String placa = vehiculo['placa']?.toString() ?? 'SIN PLACA';
        final String clienteNombre = cliente['nombre']?.toString() ?? 'Cliente Desconocido';
        final String observaciones = o['observaciones']?.toString() ?? '';
        
        final mec = _extraerMecanico(observaciones);
        final bool estaAsignadoAMi = mec != null && mec['id'] == _mecanicoId;

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _border, width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Encabezado con datos del auto
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _primary.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.directions_car_rounded, color: _primary, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$marca $modelo'.trim(),
                            style: const TextStyle(color: _textPrimary, fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Placa: $placa  •  Cliente: $clienteNombre',
                            style: const TextStyle(color: _textSecondary, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(color: _border, height: 1),
              
              // Estado y Asignación
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Responsable:', style: TextStyle(color: _textSecondary, fontSize: 11)),
                        const SizedBox(height: 2),
                        Text(
                          mec == null ? 'Sin Asignar 🛠️' : (estaAsignadoAMi ? 'Tú 👤' : mec['nombre']!),
                          style: TextStyle(
                            color: mec == null
                                ? Colors.redAccent
                                : (estaAsignadoAMi ? _primary : _textPrimary),
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        _buildPaymentStatusChip(o['estado_pago']?.toString() ?? 'Pendiente'),
                        const SizedBox(width: 8),
                        _buildStatusChip(o['estado']?.toString() ?? 'Ingresado'),
                      ],
                    ),
                  ],
                ),
              ),

              // Botones de acción
              Padding(
                padding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
                child: Row(
                  children: [
                    if (mec == null)
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => _autoasignarMecanico(o['id'].toString()),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            elevation: 0,
                          ),
                          child: const Text('Asignarme Trabajo', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                        ),
                      )
                    else if (estaAsignadoAMi)
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => PantallaDetalleServicioMecanico(
                                  vehiculo: vehiculo,
                                  orden: o,
                                ),
                              ),
                            ).then((value) {
                              if (value == true) {
                                _cargarOrdenes();
                              }
                            });
                          },
                          icon: const Icon(Icons.construction_rounded, size: 16),
                          label: Text(
                            o['estado']?.toString().toLowerCase() == 'terminado'
                                ? 'Ver Resumen'
                                : 'Gestionar Servicio',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _surfaceLight,
                            foregroundColor: _primary,
                            side: const BorderSide(color: _primary, width: 1.2),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            elevation: 0,
                          ),
                        ),
                      )
                    else
                      const Expanded(
                        child: Center(
                          child: Text(
                            'Asignado a otro compañero',
                            style: TextStyle(color: _textSecondary, fontSize: 12.5, fontStyle: FontStyle.italic),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPaymentStatusChip(String estadoPago) {
    final Color colorBg;
    final Color colorText;
    final String label;

    switch (estadoPago.toLowerCase()) {
      case 'pagado':
        colorBg = const Color(0xFFE8F5E9);
        colorText = const Color(0xFF1B5E20);
        label = 'Pagado';
        break;
      case 'abonado':
        colorBg = const Color(0xFFE0F7FA);
        colorText = const Color(0xFF006064);
        label = 'Abonado';
        break;
      default:
        colorBg = const Color(0xFFFFEBEE);
        colorText = const Color(0xFFC62828);
        label = 'Pago Pendiente';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colorBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(color: colorText, fontSize: 11.5, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildStatusChip(String estado) {
    final Color colorBg;
    final Color colorText;
    final String label;

    switch (estado.toLowerCase()) {
      case 'pendiente':
        colorBg = const Color(0xFFFFF9C4);
        colorText = const Color(0xFFF57F17);
        label = 'Pendiente';
        break;
      case 'reparacion':
      case 'reparación':
      case 'en progreso':
        colorBg = const Color(0xFFE0F7FA);
        colorText = const Color(0xFF006064);
        label = 'En Reparación';
        break;
      case 'terminado':
        colorBg = const Color(0xFFE8F5E9);
        colorText = const Color(0xFF1B5E20);
        label = 'Completado';
        break;
      default:
        colorBg = const Color(0xFFECEFF1);
        colorText = const Color(0xFF37474F);
        label = estado;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colorBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(color: colorText, fontSize: 11.5, fontWeight: FontWeight.bold),
      ),
    );
  }
}
