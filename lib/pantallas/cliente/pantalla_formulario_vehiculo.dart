// ==========================================
// APARTADO: Formulario de Registro de Vehículo
// DESCRIPCIÓN: Permite al cliente añadir un nuevo vehículo al garaje del taller completando marca, modelo, placa, año e imágenes.
// ==========================================

import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import '../../entidades/vehiculo.dart';
import '../../repositorios/repositorio_vehiculo.dart';
import '../../ayudantes/ayudante_foto_vehiculo.dart';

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
  final _colorController = TextEditingController();
  final _kilometrajeController = TextEditingController();

  final _vehiculoRepository = VehiculoRepository();
  bool _isLoading = false;
  bool _esAutoSelected = true;

  XFile? _selectedImage;
  final ImagePicker _picker = ImagePicker();

  Future<void> _seleccionarFoto() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );
      if (image != null) {
        setState(() {
          _selectedImage = image;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al seleccionar la imagen: $e'),
          backgroundColor: const Color(0xFFD32F2F),
        ),
      );
    }
  }

  // ── Paleta de colores Premium Claro/Azul (Figma) ──────────────────────────
  static const Color _bg = Color(0xFFF3F5F9);
  static const Color _surfaceLight = Color(0xFFEDF3FD);
  static const Color _primary = Color(0xFFFF7A00);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);

  @override
  void initState() {
    super.initState();
    if (widget.vehiculoAEditar != null) {
      final v = widget.vehiculoAEditar!;
      _placaController.text = v['placa']?.toString() ?? '';
      _marcaController.text = v['marca']?.toString() ?? '';
      _modeloController.text = v['modelo']?.toString() ?? '';
      _anioController.text = v['anio']?.toString() ?? '';
      _colorController.text = 'Azul'; // Mock/Default para el campo visual
      _kilometrajeController.text = '45.000'; // Mock/Default para el campo visual
      _loadSavedPhoto(v['id'].toString());
    } else {
      _colorController.text = '';
      _kilometrajeController.text = '';
    }
  }

  Future<void> _loadSavedPhoto(String vehicleId) async {
    final path = await VehiclePhotoHelper.getPhotoPath(vehicleId);
    if (path != null && mounted) {
      setState(() {
        _selectedImage = XFile(path);
      });
    }
  }

  @override
  void dispose() {
    _placaController.dispose();
    _marcaController.dispose();
    _modeloController.dispose();
    _anioController.dispose();
    _colorController.dispose();
    _kilometrajeController.dispose();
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
        if (_selectedImage != null) {
          await VehiclePhotoHelper.savePhotoPath(vehiculoId, _selectedImage!.path);
        } else {
          await VehiclePhotoHelper.deletePhotoPath(vehiculoId);
        }
      } else {
        final nuevoVehiculo = Vehiculo(
          usuarioId: '',
          placa: placa,
          marca: marca,
          modelo: modelo,
          anio: anio,
        );
        final String newId = await _vehiculoRepository.insertarVehiculo(nuevoVehiculo);
        if (_selectedImage != null) {
          await VehiclePhotoHelper.savePhotoPath(newId, _selectedImage!.path);
        }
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
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: _textPrimary, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(esEdicion),
                const SizedBox(height: 24),
                _buildPhotoPlaceholder(),
                const SizedBox(height: 24),
                _buildGridFields(),
                const SizedBox(height: 18),
                _buildPlacaField(),
                const SizedBox(height: 18),
                _buildTipoVehiculo(),
                const SizedBox(height: 18),
                _buildKilometrajeField(),
                const SizedBox(height: 32),
                _buildSubmitButton(esEdicion),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Encabezado (Figma) ───────────────────────────────────────────────────
  Widget _buildHeader(bool esEdicion) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          esEdicion ? 'Editar Vehículo' : 'Registro Vehiculos',
          style: const TextStyle(
            color: _textPrimary,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Completa los datos del Auto',
          style: TextStyle(
            color: _textSecondary,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  // ── Cuadro dashed para fotos (Figma) ──────────────────────────────────────
  Widget _buildPhotoPlaceholder() {
    return GestureDetector(
      onTap: _seleccionarFoto,
      child: CustomPaint(
        painter: DashedBorderPainter(
          color: _primary.withOpacity(0.4),
          gap: 6.0,
          borderRadius: 16,
        ),
        child: Container(
          height: 140,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child: _selectedImage != null
              ? Stack(
                  children: [
                    Positioned.fill(
                      child: kIsWeb
                          ? Image.network(_selectedImage!.path, fit: BoxFit.cover)
                          : Image.file(File(_selectedImage!.path), fit: BoxFit.cover),
                    ),
                    Positioned(
                      right: 8,
                      top: 8,
                      child: CircleAvatar(
                        backgroundColor: Colors.black.withOpacity(0.5),
                        radius: 18,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.close, color: Colors.white, size: 18),
                          onPressed: () {
                            setState(() {
                              _selectedImage = null;
                            });
                          },
                        ),
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.camera_alt_outlined, color: _primary, size: 30),
                    const SizedBox(height: 8),
                    const Text(
                      'Agregar foto del vehículo',
                      style: TextStyle(
                        color: _primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  // ── Grid para Marca, Modelo, Año y Color ──────────────────────────────────
  Widget _buildGridFields() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildFieldLabel('Marca'),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _marcaController,
                    textCapitalization: TextCapitalization.words,
                    style: const TextStyle(color: _textPrimary, fontSize: 15),
                    decoration: _inputDecoration(hint: 'ej. Toyota'),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Ingresa la marca';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildFieldLabel('Modelo'),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _modeloController,
                    textCapitalization: TextCapitalization.words,
                    style: const TextStyle(color: _textPrimary, fontSize: 15),
                    decoration: _inputDecoration(hint: 'Corolla'),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Ingresa el modelo';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildFieldLabel('Año'),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _anioController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: _textPrimary, fontSize: 15),
                    decoration: _inputDecoration(hint: '2020'),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Ingresa el año';
                      }
                      final val = int.tryParse(value.trim());
                      if (val == null || val < 1900 || val > DateTime.now().year + 1) {
                        return 'Año inválido';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildFieldLabel('Color'),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _colorController,
                    textCapitalization: TextCapitalization.words,
                    style: const TextStyle(color: _textPrimary, fontSize: 15),
                    decoration: _inputDecoration(hint: 'Rojo'),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Ingresa el color';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── Placa / Matrícula (Figma) ─────────────────────────────────────────────
  Widget _buildPlacaField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel('Placa'),
        const SizedBox(height: 8),
        TextFormField(
          controller: _placaController,
          textCapitalization: TextCapitalization.characters,
          style: const TextStyle(color: _textPrimary, fontSize: 15),
          decoration: _inputDecoration(hint: 'ABC-1234'),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Ingresa la placa del vehículo';
            }
            return null;
          },
        ),
      ],
    );
  }

  // ── Selección Tipo de Vehículo (Figma) ────────────────────────────────────
  Widget _buildTipoVehiculo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel('Tipo de Vehículo'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _esAutoSelected = true),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  height: 48,
                  decoration: BoxDecoration(
                    color: _esAutoSelected ? _primary : _surfaceLight,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'Auto',
                    style: TextStyle(
                      color: _esAutoSelected ? Colors.white : _textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _esAutoSelected = false),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  height: 48,
                  decoration: BoxDecoration(
                    color: !_esAutoSelected ? _primary : _surfaceLight,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'Camioneta',
                    style: TextStyle(
                      color: !_esAutoSelected ? Colors.white : _textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── Kilometraje (Figma) ───────────────────────────────────────────────────
  Widget _buildKilometrajeField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel('Kilometraje'),
        const SizedBox(height: 8),
        TextFormField(
          controller: _kilometrajeController,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: _textPrimary, fontSize: 15),
          decoration: _inputDecoration(hint: '45.000 km'),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Ingresa el kilometraje';
            }
            return null;
          },
        ),
      ],
    );
  }

  // ── Botón Guardar (Figma) ─────────────────────────────────────────────────
  Widget _buildSubmitButton(bool esEdicion) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: _isLoading ? _surfaceLight : _primary,
        borderRadius: BorderRadius.circular(14),
        boxShadow: _isLoading
            ? []
            : [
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
                : Text(
                    esEdicion ? 'Guardar Cambios' : 'Guardar Vehículo',
                    style: const TextStyle(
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

  Widget _buildFieldLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: _textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  InputDecoration _inputDecoration({required String hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _textSecondary, fontSize: 14),
      filled: true,
      fillColor: _surfaceLight,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.transparent),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFD32F2F), width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFD32F2F), width: 1.5),
      ),
      errorStyle: const TextStyle(color: Color(0xFFD32F2F), fontSize: 12),
    );
  }
}

class DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double gap;
  final double borderRadius;

  DashedBorderPainter({
    required this.color,
    this.strokeWidth = 1.5,
    this.gap = 5.0,
    required this.borderRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(borderRadius));
    final path = Path()..addRRect(rrect);

    final dashPath = Path();
    double distance = 0.0;
    for (final metric in path.computeMetrics()) {
      while (distance < metric.length) {
        dashPath.addPath(
          metric.extractPath(distance, distance + gap),
          Offset.zero,
        );
        distance += gap * 2;
      }
    }
    canvas.drawPath(dashPath, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
