import 'package:flutter/material.dart';
import '../../entities/vehiculo.dart';
import '../../repositories/vehiculo_repository.dart';

class VehiculoFormScreen extends StatefulWidget {
  final Map<String, dynamic>? vehiculoAEditar;

  const VehiculoFormScreen({super.key, this.vehiculoAEditar});

  @override
  State<VehiculoFormScreen> createState() => _VehiculoFormScreenState();
}

class _VehiculoFormScreenState extends State<VehiculoFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _placaController = TextEditingController();
  final _marcaController = TextEditingController();
  final _modeloController = TextEditingController();
  final _anioController = TextEditingController();

  final _vehiculoRepository = VehiculoRepository();
  bool _isLoading = false;

  // ── Paleta de colores ────────────────────────────────────────────────────
  static const Color _bg = Color(0xFF0F1117);
  static const Color _surface = Color(0xFF1A1D27);
  static const Color _surfaceLight = Color(0xFF252836);
  static const Color _primary = Color(0xFFFF6B35);
  static const Color _primaryDark = Color(0xFFE85D25);
  static const Color _textPrimary = Color(0xFFF0F0F0);
  static const Color _textSecondary = Color(0xFF9A9DB0);
  static const Color _border = Color(0xFF2E3246);

  @override
  void initState() {
    super.initState();
    if (widget.vehiculoAEditar != null) {
      final v = widget.vehiculoAEditar!;
      _placaController.text = v['placa']?.toString() ?? '';
      _marcaController.text = v['marca']?.toString() ?? '';
      _modeloController.text = v['modelo']?.toString() ?? '';
      _anioController.text = v['anio']?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    _placaController.dispose();
    _marcaController.dispose();
    _modeloController.dispose();
    _anioController.dispose();
    super.dispose();
  }

  // ── Lógica de Guardado (Creación / Edición) ──────────────────────────────
  Future<void> _guardarVehiculo() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);

    try {
      final String placa = _placaController.text.trim().toUpperCase();
      final String marca = _marcaController.text.trim();
      final String modelo = _modeloController.text.trim();
      final int anio = int.parse(_anioController.text.trim());

      final bool esEdicion = widget.vehiculoAEditar != null;

      if (esEdicion) {
        final String vehiculoId = widget.vehiculoAEditar!['id'].toString();
        await _vehiculoRepository.actualizarVehiculo(vehiculoId, {
          'placa': placa,
          'marca': marca,
          'modelo': modelo,
          'anio': anio,
        });
      } else {
        final nuevoVehiculo = Vehiculo(
          usuarioId: '', // El repositorio asigna el usuario_id del usuario en sesión
          placa: placa,
          marca: marca,
          modelo: modelo,
          anio: anio,
        );
        await _vehiculoRepository.insertarVehiculo(nuevoVehiculo);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_outline,
                  color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  esEdicion
                      ? 'Vehículo actualizado con éxito.'
                      : 'Vehículo registrado con éxito.',
                  style: const TextStyle(color: Colors.white, fontSize: 13.5),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF2E7D32),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(16),
          duration: const Duration(seconds: 3),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  e.toString().replaceFirst('Exception: ', ''),
                  style: const TextStyle(color: Colors.white, fontSize: 13.5),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFFD32F2F),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(16),
          duration: const Duration(seconds: 4),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── Build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final bool esEdicion = widget.vehiculoAEditar != null;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: _textPrimary, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          esEdicion ? 'Editar Vehículo' : 'Registrar Vehículo',
          style: const TextStyle(
            color: _textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeaderInfo(esEdicion),
              const SizedBox(height: 24),
              _buildFormCard(),
              const SizedBox(height: 28),
              _buildSubmitButton(esEdicion),
            ],
          ),
        ),
      ),
    );
  }

  // ── Header Informativo ───────────────────────────────────────────────────
  Widget _buildHeaderInfo(bool esEdicion) {
    return Row(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: _primary.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _primary.withValues(alpha: 0.3)),
          ),
          child: Icon(
            esEdicion ? Icons.edit_note : Icons.directions_car_filled,
            color: _primary,
            size: 28,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                esEdicion ? 'Modificar Vehículo' : 'Datos del Automóvil',
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                esEdicion
                    ? 'Actualiza los datos de tu vehículo registrado.'
                    : 'Ingresa la información básica para vincularlo a tu garaje.',
                style: const TextStyle(color: _textSecondary, fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Card del Formulario ──────────────────────────────────────────────────
  Widget _buildFormCard() {
    final currentYear = DateTime.now().year;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Campo Placa
            _buildFieldLabel('Placa / Matrícula'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _placaController,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(color: _textPrimary, fontSize: 15),
              decoration: _inputDecoration(
                hint: 'ej. ABC-1234',
                icon: Icons.subtitles_outlined,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Ingresa la placa del vehículo';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),

            // Campo Marca
            _buildFieldLabel('Marca'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _marcaController,
              textCapitalization: TextCapitalization.words,
              style: const TextStyle(color: _textPrimary, fontSize: 15),
              decoration: _inputDecoration(
                hint: 'ej. Toyota, Chevrolet, Ford',
                icon: Icons.directions_car_outlined,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Ingresa la marca del vehículo';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),

            // Campo Modelo
            _buildFieldLabel('Modelo'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _modeloController,
              textCapitalization: TextCapitalization.words,
              style: const TextStyle(color: _textPrimary, fontSize: 15),
              decoration: _inputDecoration(
                hint: 'ej. Corolla, Aveo, Mustang',
                icon: Icons.model_training,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Ingresa el modelo del vehículo';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),

            // Campo Año
            _buildFieldLabel('Año de Fabricación'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _anioController,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: _textPrimary, fontSize: 15),
              decoration: _inputDecoration(
                hint: 'ej. 2020',
                icon: Icons.calendar_today_outlined,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Ingresa el año del vehículo';
                }
                final anioParsed = int.tryParse(value.trim());
                if (anioParsed == null) {
                  return 'Ingresa un número entero válido';
                }
                if (anioParsed < 1900 || anioParsed > currentYear + 1) {
                  return 'Año fuera de rango (1900 - ${currentYear + 1})';
                }
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }

  // ── Botón de Guardar ─────────────────────────────────────────────────────
  Widget _buildSubmitButton(bool esEdicion) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        gradient: _isLoading
            ? null
            : const LinearGradient(
                colors: [_primary, _primaryDark],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
        color: _isLoading ? _surfaceLight : null,
        borderRadius: BorderRadius.circular(14),
        boxShadow: _isLoading
            ? []
            : [
                BoxShadow(
                  color: _primary.withValues(alpha: 0.4),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _isLoading ? null : _guardarVehiculo,
          child: Center(
            child: _isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(_textSecondary),
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        esEdicion ? Icons.check_rounded : Icons.save_outlined,
                        color: Colors.white,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        esEdicion ? 'Guardar Cambios' : 'Guardar Vehículo',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: _textSecondary,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _textSecondary, fontSize: 14),
      prefixIcon: Icon(icon, color: _textSecondary, size: 20),
      filled: true,
      fillColor: _surfaceLight,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _border, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFD32F2F), width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFD32F2F), width: 1.5),
      ),
      errorStyle: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 12),
    );
  }
}
