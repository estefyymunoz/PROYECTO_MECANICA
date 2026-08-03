// ==========================================
// APARTADO: Pantalla de Gestión de Mecánicos (Administrador)
// DESCRIPCIÓN: Interfaz del administrador que permite ver la lista de mecánicos registrados, buscar, ver estadísticas de trabajo, y registrar nuevos mecánicos.
// ==========================================

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../repositorios/repositorio_autenticacion.dart';
import '../../repositorios/repositorio_cliente.dart';

class AdminMecanicosScreen extends StatefulWidget {
  const AdminMecanicosScreen({super.key});

  @override
  State<AdminMecanicosScreen> createState() => _AdminMecanicosScreenState();
}

class _AdminMecanicosScreenState extends State<AdminMecanicosScreen> {
  final _authRepository = AuthRepository();
  final _clienteRepository = ClienteRepository();
  final _searchController = TextEditingController();
  final SupabaseClient _client = Supabase.instance.client;

  List<Map<String, dynamic>> _todosLosMecanicos = [];
  List<Map<String, dynamic>> _mecanicosFiltrados = [];
  Map<String, Map<String, int>> _statsTrabajos = {}; // {mecanicoId: {activos: X, completados: Y}}
  bool _isLoading = true;
  String? _errorMessage;

  // ── Paleta de colores Premium Claro/Naranja ───────────────────────────────
  static const Color _bg = Color(0xFFF3F5F9);
  static const Color _surface = Colors.white;
  static const Color _surfaceLight = Color(0xFFEDF3FD);
  static const Color _primary = Color(0xFFFF7A00);
  static const Color _primaryDark = Color(0xFFE06C00);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _border = Color(0xFFD0DBEC);

  @override
  void initState() {
    super.initState();
    _cargarMecanicos();
    _searchController.addListener(_filtrarMecanicos);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ── Cargar Lista de Mecánicos y Estadísticas ──────────────────────────────
  Future<void> _cargarMecanicos() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 1. Obtener todos los usuarios con rol 'MECANICO'
      final List<dynamic> usuarios = await _client
          .from('usuarios')
          .select()
          .eq('rol', 'MECANICO');

      final List<Map<String, dynamic>> mecanicos =
          List<Map<String, dynamic>>.from(usuarios);

      // 2. Obtener todas las órdenes de trabajo para calcular estadísticas en memoria
      final List<dynamic> ordenesData = await _client
          .from('ordenes_trabajo')
          .select('id, estado, observaciones');

      final Map<String, Map<String, int>> stats = {};

      // Inicializar estadísticas para cada mecánico
      for (final mec in mecanicos) {
        stats[mec['id'].toString()] = {'activos': 0, 'completados': 0};
      }

      // Procesar órdenes
      for (final o in ordenesData) {
        final String obs = o['observaciones']?.toString() ?? '';
        final String estado = (o['estado']?.toString() ?? 'Ingresado').toLowerCase();

        // Buscar ID del mecánico en observaciones: [Mecanico: <id> | <nombre>]
        final match = RegExp(r'\[Mecanico:\s*([^\s|]+)\s*\|').firstMatch(obs);
        if (match != null) {
          final String mecId = match.group(1)!.trim();
          if (stats.containsKey(mecId)) {
            if (estado == 'terminado') {
              stats[mecId]!['completados'] = stats[mecId]!['completados']! + 1;
            } else if (estado != 'cancelado') {
              stats[mecId]!['activos'] = stats[mecId]!['activos']! + 1;
            }
          }
        }
      }

      if (mounted) {
        setState(() {
          _todosLosMecanicos = mecanicos;
          _mecanicosFiltrados = mecanicos;
          _statsTrabajos = stats;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  // ── Filtro en Tiempo Real ────────────────────────────────────────────────
  void _filtrarMecanicos() {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) {
      setState(() => _mecanicosFiltrados = _todosLosMecanicos);
    } else {
      setState(() {
        _mecanicosFiltrados = _todosLosMecanicos.where((mec) {
          final nombre = (mec['nombre']?.toString() ?? '').toLowerCase();
          final email = (mec['email']?.toString() ?? '').toLowerCase();
          final telefono = (mec['telefono']?.toString() ?? '').toLowerCase();
          return nombre.contains(query) ||
              email.contains(query) ||
              telefono.contains(query);
        }).toList();
      });
    }
  }

  // ── Dialogo de Registro de Nuevo Mecánico ──────────────────────────────────
  Future<void> _mostrarDialogoRegistrar() async {
    final formKey = GlobalKey<FormState>();
    final nombreController = TextEditingController();
    final telefonoController = TextEditingController();
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    bool dialogLoading = false;

    final bool? registrado = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: _surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _primary.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.badge_outlined, color: _primary, size: 22),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Nuevo Mecánico',
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              content: dialogLoading
                  ? const SizedBox(
                      height: 150,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : SingleChildScrollView(
                      child: Form(
                        key: formKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Campo Nombre
                            TextFormField(
                              controller: nombreController,
                              textCapitalization: TextCapitalization.words,
                              decoration: InputDecoration(
                                labelText: 'Nombre Completo',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
                              ),
                              validator: (val) => val == null || val.trim().isEmpty ? 'Ingresa el nombre' : null,
                            ),
                            const SizedBox(height: 14),

                            // Campo Teléfono
                            TextFormField(
                              controller: telefonoController,
                              keyboardType: TextInputType.phone,
                              decoration: InputDecoration(
                                labelText: 'Teléfono',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) return 'Ingresa el teléfono';
                                final clean = val.trim();
                                if (clean.length != 10 || !RegExp(r'^\d+$').hasMatch(clean)) {
                                  return 'Debe tener exactamente 10 dígitos numéricos';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),

                            // Campo Email
                            TextFormField(
                              controller: emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: InputDecoration(
                                labelText: 'Correo Electrónico',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                prefixIcon: const Icon(Icons.email_outlined, size: 20),
                              ),
                              validator: (val) => val == null || !val.contains('@') ? 'Ingresa un correo válido' : null,
                            ),
                            const SizedBox(height: 14),

                            // Campo Contraseña
                            TextFormField(
                              controller: passwordController,
                              obscureText: true,
                              decoration: InputDecoration(
                                labelText: 'Contraseña temporal',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                              ),
                              validator: (val) => val == null || val.trim().length < 6 ? 'Mínimo 6 caracteres' : null,
                            ),
                          ],
                        ),
                      ),
                    ),
              actions: [
                if (!dialogLoading) ...[
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancelar', style: TextStyle(color: _textSecondary)),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;

                      setDialogState(() => dialogLoading = true);
                      try {
                        // 1. Crear en Supabase Auth y Tabla Usuarios con rol MECANICO sin alterar la sesion del admin
                        await _clienteRepository.crearCliente(
                          email: emailController.text.trim(),
                          password: passwordController.text.trim(),
                          nombre: nombreController.text.trim(),
                          telefono: telefonoController.text.trim(),
                          rol: 'MECANICO',
                        );
                        
                        if (context.mounted) {
                          Navigator.pop(context, true);
                        }
                      } catch (e) {
                        setDialogState(() => dialogLoading = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(e.toString().replaceFirst('Exception: ', '')),
                            backgroundColor: Colors.redAccent,
                          ),
                        );
                      }
                    },
                    child: const Text('Registrar', style: TextStyle(color: Colors.white)),
                  ),
                ],
              ],
            );
          },
        );
      },
    );

    if (registrado == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mecánico registrado con éxito.'),
          backgroundColor: Color(0xFF2E7D32),
        ),
      );
      _cargarMecanicos();
    }
  }

  // ── Diálogo: Editar Mecánico ───────────────────────────────────────────────
  void _mostrarDialogoEditarMecanico(Map<String, dynamic> mec) {
    final formKey = GlobalKey<FormState>();
    final nombreCtrl = TextEditingController(text: mec['nombre']?.toString() ?? '');
    final emailCtrl = TextEditingController(text: mec['email']?.toString() ?? '');
    final telefonoCtrl = TextEditingController(text: mec['telefono']?.toString() ?? '');
    bool isSavingLocal = false;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            return AlertDialog(
              backgroundColor: _surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: _border),
              ),
              title: const Row(
                children: [
                  Icon(Icons.mode_edit_outline_outlined, color: _primary, size: 26),
                  SizedBox(width: 10),
                  Text(
                    'Editar Mecánico',
                    style: TextStyle(color: _textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Actualiza la información básica del perfil del mecánico.',
                        style: TextStyle(color: _textSecondary, fontSize: 13, height: 1.4),
                      ),
                      const SizedBox(height: 16),
                      const Text('Nombre Completo', style: TextStyle(color: _textPrimary, fontSize: 13, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: nombreCtrl,
                        style: const TextStyle(color: _textPrimary, fontSize: 14.5),
                        decoration: InputDecoration(
                          hintText: 'ej. Juan Pérez',
                          prefixIcon: const Icon(Icons.person_outline, size: 20),
                          filled: true,
                          fillColor: _surfaceLight,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _primary, width: 1.5),
                          ),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Ingresa el nombre' : null,
                      ),
                      const SizedBox(height: 14),
                      const Text('Correo Electrónico', style: TextStyle(color: _textPrimary, fontSize: 13, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        style: const TextStyle(color: _textPrimary, fontSize: 14.5),
                        decoration: InputDecoration(
                          hintText: 'ej. juan@correo.com',
                          prefixIcon: const Icon(Icons.email_outlined, size: 20),
                          filled: true,
                          fillColor: _surfaceLight,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _primary, width: 1.5),
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Ingresa el correo';
                          if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(v.trim())) {
                            return 'Ingresa un correo válido';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      const Text('Teléfono de Contacto', style: TextStyle(color: _textPrimary, fontSize: 13, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: telefonoCtrl,
                        keyboardType: TextInputType.phone,
                        style: const TextStyle(color: _textPrimary, fontSize: 14.5),
                        decoration: InputDecoration(
                          hintText: 'ej. 0998877665',
                          prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                          filled: true,
                          fillColor: _surfaceLight,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _primary, width: 1.5),
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Ingresa el teléfono';
                          final clean = v.trim();
                          if (clean.length != 10 || !RegExp(r'^\d+$').hasMatch(clean)) {
                            return 'Debe tener exactamente 10 dígitos numéricos';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSavingLocal ? null : () => Navigator.pop(context),
                  child: const Text('Cancelar', style: TextStyle(color: _textSecondary)),
                ),
                ElevatedButton(
                  onPressed: isSavingLocal
                      ? null
                      : () async {
                          if (!(formKey.currentState?.validate() ?? false)) return;
                          setStateModal(() => isSavingLocal = true);
                          try {
                            final String mecId = mec['id']?.toString() ?? '';
                            await _client.from('usuarios').update({
                              'nombre': nombreCtrl.text.trim(),
                              'email': emailCtrl.text.trim(),
                              'telefono': telefonoCtrl.text.trim(),
                            }).eq('id', mecId);
                            
                            if (context.mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Mecánico actualizado con éxito.'),
                                  backgroundColor: Color(0xFF2E7D32),
                                ),
                              );
                              _cargarMecanicos();
                            }
                          } catch (e) {
                            setStateModal(() => isSavingLocal = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Error: $e'),
                                backgroundColor: Colors.redAccent,
                              ),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: isSavingLocal
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Text('Guardar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ── Diálogo: Confirmar Eliminación ─────────────────────────────────────────
  void _mostrarConfirmacionEliminar(Map<String, dynamic> mec) {
    final String mecId = mec['id']?.toString() ?? '';
    final String nombre = mec['nombre']?.toString() ?? 'Mecánico';
    bool isDeletingLocal = false;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            return AlertDialog(
              backgroundColor: _surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: Color(0xFFFF6B6B), width: 1.5),
              ),
              title: const Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Color(0xFFFF6B6B), size: 28),
                  SizedBox(width: 10),
                  Text(
                    'Eliminar Mecánico',
                    style: TextStyle(color: _textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              content: Text(
                '¿Estás seguro de que deseas eliminar permanentemente a "$nombre"? Esta acción revocará su acceso al taller y no podrá ser revertida.',
                style: const TextStyle(color: _textSecondary, fontSize: 14, height: 1.4),
              ),
              actions: [
                TextButton(
                  onPressed: isDeletingLocal ? null : () => Navigator.pop(context),
                  child: const Text('Cancelar', style: TextStyle(color: _textSecondary)),
                ),
                ElevatedButton(
                  onPressed: isDeletingLocal
                      ? null
                      : () async {
                          setStateModal(() => isDeletingLocal = true);
                          try {
                            await _client.from('usuarios').delete().eq('id', mecId);
                            if (context.mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Mecánico eliminado con éxito.'),
                                  backgroundColor: Color(0xFF2E7D32),
                                ),
                              );
                              _cargarMecanicos();
                            }
                          } catch (e) {
                            setStateModal(() => isDeletingLocal = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Error al eliminar: $e'),
                                backgroundColor: Colors.redAccent,
                              ),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6B6B),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: isDeletingLocal
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Text('Eliminar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: _textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Personal Técnico / Mecánicos',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Caja de Búsqueda
            _buildSearchBox(),
            
            // Listado de Mecánicos
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _errorMessage != null
                      ? _buildErrorWidget()
                      : _mecanicosFiltrados.isEmpty
                          ? _buildEmptyState()
                          : _buildMecanicosList(),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _mostrarDialogoRegistrar,
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_rounded),
        label: const Text(
          'Agregar Mecánico',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildSearchBox() {
    return Container(
      color: _surface,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: TextField(
        controller: _searchController,
        style: const TextStyle(color: _textPrimary, fontSize: 14.5),
        decoration: InputDecoration(
          hintText: 'Buscar por nombre, correo o teléfono...',
          hintStyle: const TextStyle(color: _textSecondary, fontSize: 13.5),
          prefixIcon: const Icon(Icons.search_rounded, color: _primary, size: 22),
          filled: true,
          fillColor: _bg,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Colors.transparent),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: _primary, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 48),
            const SizedBox(height: 16),
            Text(
              _errorMessage ?? 'Ocurrió un error inesperado.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _textSecondary, fontSize: 14.5),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: _cargarMecanicos,
              style: ElevatedButton.styleFrom(backgroundColor: _primary),
              child: const Text('Reintentar', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(color: _surfaceLight, shape: BoxShape.circle),
              child: const Icon(Icons.badge_outlined, color: _textSecondary, size: 48),
            ),
            const SizedBox(height: 16),
            const Text(
              'No se encontraron mecánicos registrados.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _textSecondary, fontSize: 14.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMecanicosList() {
    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: _mecanicosFiltrados.length,
      itemBuilder: (context, index) {
        final mec = _mecanicosFiltrados[index];
        final String mecId = mec['id'].toString();
        final String nombre = mec['nombre']?.toString() ?? 'Técnico';
        final String email = mec['email']?.toString() ?? 'Sin Correo';
        final String telefono = mec['telefono']?.toString() ?? 'Sin Teléfono';

        final int activos = _statsTrabajos[mecId]?['activos'] ?? 0;
        final int completados = _statsTrabajos[mecId]?['completados'] ?? 0;

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _border, width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.015),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _primary.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.badge_rounded, color: _primary, size: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nombre,
                            style: const TextStyle(
                              color: _textPrimary,
                              fontSize: 15.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            email,
                            style: const TextStyle(color: _textSecondary, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert, color: _textSecondary, size: 22),
                      color: _surfaceLight,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: _border),
                      ),
                      onSelected: (option) {
                        if (option == 'editar') {
                          _mostrarDialogoEditarMecanico(mec);
                        } else if (option == 'eliminar') {
                          _mostrarConfirmacionEliminar(mec);
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem<String>(
                          value: 'editar',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined, color: _primary, size: 18),
                              SizedBox(width: 10),
                              Text(
                                'Editar',
                                style: TextStyle(
                                  color: _textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'eliminar',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline, color: Color(0xFFFF6B6B), size: 18),
                              SizedBox(width: 10),
                              Text(
                                'Eliminar',
                                style: TextStyle(
                                  color: Color(0xFFFF6B6B),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(color: _border, height: 1),
                const SizedBox(height: 14),
                
                // Detalles de contacto y estadísticas
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Teléfono:', style: TextStyle(color: _textSecondary, fontSize: 11)),
                        const SizedBox(height: 2),
                        Text(
                          telefono,
                          style: const TextStyle(color: _textPrimary, fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        _buildStatIndicator(label: 'Activos', count: activos, color: const Color(0xFFFF7A00)),
                        const SizedBox(width: 12),
                        _buildStatIndicator(label: 'Hechos', count: completados, color: const Color(0xFF66BB6A)),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatIndicator({required String label, required int count, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Text(
            '$count',
            style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
