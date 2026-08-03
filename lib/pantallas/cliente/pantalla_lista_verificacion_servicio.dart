// ==========================================
// APARTADO: Checklist del Servicio
// DESCRIPCIÓN: Muestra los puntos de revisión técnica evaluados en el vehículo durante el mantenimiento.
// ==========================================

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../repositorios/repositorio_vehiculo.dart';
import '../../repositorios/repositorio_orden_trabajo.dart';
import '../../entidades/orden_trabajo.dart';

class ServicioChecklistScreen extends StatefulWidget {
  final String serviceType; // 'mecanica', 'llantas', 'aceite', 'bateria'

  const ServicioChecklistScreen({super.key, required this.serviceType});

  @override
  State<ServicioChecklistScreen> createState() => _ServicioChecklistScreenState();
}

class _ServicioChecklistScreenState extends State<ServicioChecklistScreen> {
  String? _selectedArea; // Para 'mecanica': 'motor', 'frenos', 'radiador', 'suspension'
  final _commentsController = TextEditingController();

  // Estados de los checklist
  final Map<String, bool> _checklistState = {};

  // Gestión de Vehículos
  final _vehiculoRepository = VehiculoRepository();
  final _ordenTrabajoRepository = OrdenTrabajoRepository();
  List<Map<String, dynamic>> _userVehicles = [];
  String? _selectedVehicleId;
  bool _isLoadingVehicles = true;
  bool _isSaving = false;
  String _userRol = 'CLIENTE';

  // ── Precios de Tareas homologados con el Taller ──────────────────────────
  static const Map<String, double> _preciosTareas = {
    'amortiguadores delanteros': 110.0,
    'amortiguadores traseros': 90.0,
    'pastillas delanteras': 45.0,
    'pastillas traseras': 40.0,
    'discos de freno': 130.0,
    'líquido de frenos': 25.0,
    'batería nueva': 95.0,
    'bornes de batería': 15.0,
    'limpieza de alternador': 45.0,
    'cambio de aceite': 55.0,
    'filtro de aceite': 15.0,
    'lavado de motor': 20.0,
    'aditivo de motor': 12.0,
    'rotación de llantas': 18.0,
    'alineación': 35.0,
    'balanceo': 20.0,
    'presión de aire': 5.0,
    'suspensión delantera': 150.0,
    'amortiguador': 80.0,
  };

  double _obtenerPrecioTarea(String tarea) {
    final cleanName = tarea.toLowerCase().trim();
    for (final key in _preciosTareas.keys) {
      if (cleanName.contains(key) || key.contains(cleanName)) {
        return _preciosTareas[key]!;
      }
    }
    return 45.0; // Valor por defecto
  }

  // Colores
  static const Color _bg = Color(0xFFF3F5F9);
  static const Color _surface = Colors.white;
  static const Color _surfaceLight = Color(0xFFEDF3FD);
  static const Color _primary = Color(0xFFFF7A00);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _border = Color(0xFFD0DBEC);

  @override
  void initState() {
    super.initState();
    _loadVehicles();
  }

  @override
  void dispose() {
    _commentsController.dispose();
    super.dispose();
  }

  // Carga de vehículos del cliente o mecánico
  Future<void> _loadVehicles() async {
    try {
      final session = Supabase.instance.client.auth.currentSession;
      String rol = 'CLIENTE';
      List<Map<String, dynamic>> vehicles = [];

      if (session != null) {
        final profile = await Supabase.instance.client
            .from('usuarios')
            .select('rol')
            .eq('id', session.user.id)
            .single();
        rol = profile['rol']?.toString() ?? 'CLIENTE';
      }

      if (rol == 'MECANICO' || rol == 'ADMIN') {
        vehicles = await _ordenTrabajoRepository.obtenerTodosLosVehiculos();
      } else {
        vehicles = await _vehiculoRepository.obtenerMisVehiculosConEstado();
      }

      if (mounted) {
        setState(() {
          _userRol = rol;
          _userVehicles = vehicles;
          if (vehicles.isNotEmpty) {
            _selectedVehicleId = vehicles.first['id'] as String?;
          }
          _isLoadingVehicles = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingVehicles = false;
        });
      }
    }
  }

  DateTime? _selectedDateTime;

  Future<void> _selectDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _primary,
              onPrimary: Colors.white,
              onSurface: _textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (date == null) return;

    if (!mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _primary,
              onPrimary: Colors.white,
              onSurface: _textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (time == null) return;

    setState(() {
      _selectedDateTime = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Widget _buildDateTimeSelector() {
    final formatStr = _selectedDateTime == null
        ? 'Presiona para programar fecha y hora'
        : "${_selectedDateTime!.day.toString().padLeft(2, '0')}/${_selectedDateTime!.month.toString().padLeft(2, '0')}/${_selectedDateTime!.year} a las ${_selectedDateTime!.hour.toString().padLeft(2, '0')}:${_selectedDateTime!.minute.toString().padLeft(2, '0')}";

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.01),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Fecha y hora de la cita',
            style: TextStyle(
              color: _textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: _selectDateTime,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: _selectedDateTime == null ? _bg : _surfaceLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _selectedDateTime == null ? _border : _primary.withOpacity(0.3),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_month_rounded,
                    color: _selectedDateTime == null ? _textSecondary : _primary,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      formatStr,
                      style: TextStyle(
                        color: _selectedDateTime == null ? _textSecondary : _primary,
                        fontSize: 14,
                        fontWeight: _selectedDateTime == null ? FontWeight.normal : FontWeight.bold,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.edit_calendar_rounded,
                    color: _selectedDateTime == null ? _textSecondary : _primary,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Obtener título según tipo
  String _getScreenTitle() {
    if (widget.serviceType == 'mecanica') {
      if (_selectedArea == null) return 'Mantenimiento General';
      switch (_selectedArea) {
        case 'motor':
          return 'Motor';
        case 'frenos':
          return 'Frenos';
        case 'radiador':
          return 'Refrigeración / Radiador';
        case 'suspension':
          return 'Suspensión / Amortiguadores';
      }
    }
    switch (widget.serviceType) {
      case 'llantas':
        return 'Cambio de Llantas';
      case 'aceite':
        return 'Cambio de Aceite';
      case 'bateria':
        return 'Revisión de Batería';
    }
    return 'Servicios';
  }

  // Obtener subtítulo según tipo
  String _getScreenSubtitle() {
    if (widget.serviceType == 'mecanica') {
      if (_selectedArea == null) return 'Selecciona el área que necesitas revisar';
      return 'Marca lo que necesitas revisar o cambiar';
    }
    return 'Selecciona lo que necesitas para este servicio';
  }

  // Obtener lista de items
  List<String> _getChecklistItems() {
    String key = widget.serviceType;
    if (widget.serviceType == 'mecanica' && _selectedArea != null) {
      key = _selectedArea!;
    }
    switch (key) {
      case 'motor':
        return [
          'Filtro de Gasolina',
          'Bujías',
          'Correa de distribución',
          'Nivel de refrigerante',
          'Filtro de aire'
        ];
      case 'frenos':
        return [
          'Pastillas delanteras',
          'Pastillas traseras',
          'Discos de freno',
          'Líquido de frenos',
          'Sensores de desgaste'
        ];
      case 'radiador':
        return [
          'Nivel de refrigerante',
          'Fugas en el sistema',
          'Termostato',
          'Mangueras',
          'Tapa del radiador'
        ];
      case 'suspension':
        return [
          'Amortiguadores delanteros',
          'Amortiguadores traseros',
          'Rótulas',
          'Terminales de dirección',
          'Bujes de suspensión'
        ];
      case 'llantas':
        return [
          'Delantera izquierda',
          'Delantera derecha',
          'Trasera izquierda',
          'Trasera derecha',
          'Alineación',
          'Balanceo'
        ];
      case 'aceite':
        return [
          'Aceite sintético',
          'Aceite semisintético',
          'Aceite mineral',
          'Filtro de aceite'
        ];
      case 'bateria':
        return [
          'Prueba de carga',
          'Limpieza de terminales',
          'Cambio de batería',
          'Revisión de alternador',
          'Nivel de electrolito'
        ];
    }
    return [];
  }

  Future<void> _handleSubmit() async {
    if (_selectedVehicleId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Por favor, selecciona un vehículo para continuar.'),
          backgroundColor: const Color(0xFFD32F2F),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    if (_userRol == 'CLIENTE' && _selectedDateTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Por favor, selecciona la fecha y hora de tu cita.'),
          backgroundColor: const Color(0xFFD32F2F),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    final checkedItems = _getChecklistItems().where((item) => _checklistState[item] == true).toList();
    if (checkedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Por favor, selecciona al menos una tarea del checklist.'),
          backgroundColor: const Color(0xFFD32F2F),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final serviceTitle = _getScreenTitle();
      String observationsStr = "[Servicio: $serviceTitle] Tareas: ${checkedItems.join(', ')}."
          "${_commentsController.text.isNotEmpty ? ' Observaciones: ${_commentsController.text}' : ''}";

      double totalPresupuesto = 0.0;
      for (final item in checkedItems) {
        totalPresupuesto += _obtenerPrecioTarea(item);
      }

      String estadoInicial = 'Ingresado';
      DateTime fechaCita = _selectedDateTime ?? DateTime.now();

      if (_userRol == 'MECANICO' || _userRol == 'ADMIN') {
        final session = Supabase.instance.client.auth.currentSession;
        if (session != null) {
          final profile = await Supabase.instance.client
              .from('usuarios')
              .select('nombre')
              .eq('id', session.user.id)
              .single();
          final String name = profile['nombre']?.toString() ?? 'Mecánico';
          observationsStr = "[Mecanico: ${session.user.id} | $name] $observationsStr";
          estadoInicial = 'reparacion'; // Auto-asignado y en reparación
        }
      }

      final orden = OrdenTrabajo(
        vehiculoId: _selectedVehicleId!,
        estado: estadoInicial,
        presupuestoAprobado: _userRol == 'MECANICO' || _userRol == 'ADMIN',
        fechaIngreso: fechaCita,
        montoTotal: totalPresupuesto,
        montoPagado: 0.0,
        observaciones: observationsStr,
      );

      await _ordenTrabajoRepository.crearOrdenTrabajo(orden);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '¡Servicio de $serviceTitle registrado con éxito!',
                  style: const TextStyle(color: Colors.white, fontSize: 13.5),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF2E7D32),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(16),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al agendar servicio: $e'),
            backgroundColor: const Color(0xFFD32F2F),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _getScreenTitle();
    final subtitle = _getScreenSubtitle();
    final isMecanicaSelector = widget.serviceType == 'mecanica' && _selectedArea == null;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: _textPrimary, size: 20),
          onPressed: () {
            if (widget.serviceType == 'mecanica' && _selectedArea != null) {
              setState(() {
                _selectedArea = null;
                _checklistState.clear();
                _commentsController.clear();
              });
            } else {
              Navigator.pop(context);
            }
          },
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(
                  color: _textSecondary,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 24),
              
              // Selector de vehículo siempre visible al inicio del formulario
              if (!isMecanicaSelector) ...[
                _buildVehicleSelector(),
                if (_userRol == 'CLIENTE') _buildDateTimeSelector(),
                _buildChecklistForm(),
                const SizedBox(height: 24),
                _buildCommentsField(),
                const SizedBox(height: 32),
                _buildSubmitButton(),
              ] else ...[
                _buildVehicleSelector(),
                _buildMecanicaAreas(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ── Selector de Vehículo con Carga desde Supabase ─────────────────────────
  Widget _buildVehicleSelector() {
    if (_isLoadingVehicles) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: CircularProgressIndicator(color: _primary),
        ),
      );
    }

    if (_userVehicles.isEmpty) {
      return Container(
        margin: const EdgeInsets.only(bottom: 24),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF9C4),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFFBC02D)),
        ),
        child: Column(
          children: [
            const Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: Color(0xFFF57F17), size: 24),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'No tienes vehículos registrados. Debes registrar un vehículo antes de poder solicitar un servicio.',
                    style: TextStyle(
                      color: Color(0xFF5D4037),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pushNamed(context, '/agregar_vehiculo').then((_) => _loadVehicles());
              },
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Registrar mi vehículo'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.01),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Vehículo a recibir el servicio',
            style: TextStyle(
              color: _textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedVehicleId,
              isExpanded: true,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, color: _primary),
              style: const TextStyle(color: _textPrimary, fontSize: 14.5, fontWeight: FontWeight.w500),
              dropdownColor: _surface,
              borderRadius: BorderRadius.circular(16),
              items: _userVehicles.map((v) {
                final modelStr = "${v['marca']} ${v['modelo']} (${v['anio']})";
                final plateStr = v['placa']?.toString().toUpperCase() ?? '';
                return DropdownMenuItem<String>(
                  value: v['id'] as String?,
                  child: Row(
                    children: [
                      const Icon(Icons.directions_car_filled_rounded, color: _primary, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          modelStr,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: _surfaceLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          plateStr,
                          style: const TextStyle(
                            color: _primary,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (val) {
                setState(() {
                  _selectedVehicleId = val;
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  // ── Lista de Áreas de Mantenimiento General (Image 3 Left) ────────────────
  Widget _buildMecanicaAreas() {
    final areas = [
      {
        'id': 'motor',
        'title': 'Motor',
        'subtitle': 'Aceite, filtros, bujías y correas',
        'icon': Icons.settings_rounded,
      },
      {
        'id': 'frenos',
        'title': 'Frenos',
        'subtitle': 'Pastillas, discos y líquido de frenos',
        'icon': Icons.album_rounded,
      },
      {
        'id': 'radiador',
        'title': 'Refrigeración / Radiador',
        'subtitle': 'Nivel, fugas y termostato',
        'icon': Icons.thermostat_rounded,
      },
      {
        'id': 'suspension',
        'title': 'Suspensión / Amortiguadores',
        'subtitle': 'Amortiguadores, rótulas y terminales',
        'icon': Icons.build_circle_rounded,
      },
    ];

    return Column(
      children: areas.map((a) {
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                setState(() {
                  _selectedArea = a['id'] as String;
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        color: _surfaceLight,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(a['icon'] as IconData, color: _primary, size: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a['title'] as String,
                            style: const TextStyle(
                              color: _textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            a['subtitle'] as String,
                            style: const TextStyle(
                              color: _textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios_rounded, color: _textSecondary, size: 14),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── Formulario del Checklist (Image 3/4 Forms) ───────────────────────────
  Widget _buildChecklistForm() {
    final items = _getChecklistItems();
    return Column(
      children: items.map((item) {
        final bool isSelected = _checklistState[item] ?? false;
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: isSelected ? _surfaceLight : _surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? _primary.withOpacity(0.4) : _border,
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: CheckboxListTile(
            value: isSelected,
            onChanged: (val) {
              setState(() {
                _checklistState[item] = val ?? false;
              });
            },
            title: Text(
              item,
              style: TextStyle(
                color: _textPrimary,
                fontSize: 14.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            controlAffinity: ListTileControlAffinity.trailing,
            activeColor: _primary,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          ),
        );
      }).toList(),
    );
  }

  // ── Campo de Observaciones Opcional ──────────────────────────────────────
  Widget _buildCommentsField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Observaciones (opcional)',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _commentsController,
          maxLines: 4,
          style: const TextStyle(color: _textPrimary, fontSize: 14.5),
          decoration: InputDecoration(
            hintText: 'Describe algún detalle adicional...',
            hintStyle: const TextStyle(color: _textSecondary, fontSize: 14),
            filled: true,
            fillColor: _surface,
            contentPadding: const EdgeInsets.all(16),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: _border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: _primary, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  // ── Botón Agregar al Servicio (Figma) ────────────────────────────────────
  Widget _buildSubmitButton() {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: _primary,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: _primary.withOpacity(0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _isSaving ? null : _handleSubmit,
          child: Center(
            child: _isSaving
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.5,
                    ),
                  )
                : const Text(
                    'Agregar al servicio',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
