// ==========================================
// APARTADO: Pantalla de Gestión de Clientes
// DESCRIPCIÓN: Interfaz del administrador que muestra y busca la lista de clientes registrados en el taller.
// ==========================================

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../repositorios/repositorio_autenticacion.dart';
import '../../repositorios/repositorio_cliente.dart';
import 'pantalla_detalle_cliente.dart';

class AdminClientsScreen extends StatefulWidget {
  const AdminClientsScreen({super.key});

  @override
  State<AdminClientsScreen> createState() => _AdminClientsScreenState();
}

class _AdminClientsScreenState extends State<AdminClientsScreen> {
  final _clienteRepository = ClienteRepository();
  final _authRepository = AuthRepository();
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _todosLosClientes = [];
  List<Map<String, dynamic>> _clientesFiltrados = [];
  bool _isLoading = true;
  String? _errorMessage;
  RealtimeChannel? _realtimeChannel;

  // ── Paleta de colores Premium Claro/Naranja (Homologado con Cliente) ─────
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
    _cargarClientes();
    _searchController.addListener(_filtrarClientes);
    _suscribirRealtime();
  }

  void _suscribirRealtime() {
    try {
      _realtimeChannel = Supabase.instance.client
          .channel('public:ordenes_trabajo:admin_clients')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'ordenes_trabajo',
            callback: (payload) {
              if (mounted) {
                _cargarClientes();
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'vehiculos',
            callback: (payload) {
              if (mounted) {
                _cargarClientes();
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'usuarios',
            callback: (payload) {
              if (mounted) {
                _cargarClientes();
              }
            },
          )
          .subscribe();
    } catch (_) {}
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (_realtimeChannel != null) {
      Supabase.instance.client.removeChannel(_realtimeChannel!);
    }
    super.dispose();
  }

  // ── Cargar Lista de Clientes ─────────────────────────────────────────────
  Future<void> _cargarClientes() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final clientes = await _clienteRepository.obtenerTodosLosClientes();
      if (mounted) {
        setState(() {
          _todosLosClientes = clientes;
          _clientesFiltrados = clientes;
          _isLoading = false;
        });
      }
    } catch (e) {
      final errorText = e.toString().replaceFirst('Exception: ', '');
      if (errorText.contains('No hay una sesión de usuario activa')) {
        if (mounted) {
          Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
        }
        return;
      }
      if (mounted) {
        setState(() {
          _errorMessage = errorText;
          _isLoading = false;
        });
      }
    }
  }

  // ── Filtro en Tiempo Real ────────────────────────────────────────────────
  void _filtrarClientes() {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) {
      setState(() => _clientesFiltrados = _todosLosClientes);
    } else {
      setState(() {
        _clientesFiltrados = _todosLosClientes.where((cliente) {
          final nombre = (cliente['nombre']?.toString() ?? '').toLowerCase();
          final email = (cliente['email']?.toString() ?? '').toLowerCase();
          final telefono = (cliente['telefono']?.toString() ?? '').toLowerCase();
          return nombre.contains(query) ||
              email.contains(query) ||
              telefono.contains(query);
        }).toList();
      });
    }
  }

  // ── Logout ───────────────────────────────────────────────────────────────
  Future<void> _handleLogout() async {
    try {
      await _authRepository.logout();
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/login');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al cerrar sesión: $e'),
            backgroundColor: const Color(0xFFD32F2F),
          ),
        );
      }
    }
  }

  // ── Build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _surface,
        elevation: 0,
        centerTitle: false,
        title: const Row(
          children: [
            Icon(Icons.supervisor_account_rounded,
                color: _primary, size: 28),
            SizedBox(width: 10),
            Text(
              'Directorio de Clientes',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: _primary),
            tooltip: 'Cerrar Sesión',
            onPressed: _handleLogout,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _cargarClientes,
        color: _primary,
        backgroundColor: _surface,
        child: Column(
          children: [
            _buildSearchBar(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _mostrarDialogoCrearCliente,
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text(
          'Agregar Cliente',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  // ── Barra de Búsqueda Rápida ─────────────────────────────────────────────
  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      color: _surface,
      child: TextField(
        controller: _searchController,
        style: const TextStyle(color: _textPrimary, fontSize: 14.5),
        decoration: InputDecoration(
          hintText: 'Buscar por nombre, correo o teléfono...',
          hintStyle: const TextStyle(color: _textSecondary, fontSize: 14),
          prefixIcon: const Icon(Icons.search_rounded,
              color: _textSecondary, size: 22),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear_rounded,
                      color: _textSecondary, size: 18),
                  onPressed: () => _searchController.clear(),
                )
              : null,
          filled: true,
          fillColor: _surfaceLight,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _primary, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: _primary),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, color: Color(0xFFD32F2F), size: 54),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _textSecondary, fontSize: 14),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _cargarClientes,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Reintentar'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_clientesFiltrados.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 100),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.person_search_outlined,
                    color: _textSecondary, size: 68),
                const SizedBox(height: 16),
                Text(
                  _searchController.text.isNotEmpty
                      ? 'No se encontraron clientes para "${_searchController.text}"'
                      : 'No hay clientes registrados en el sistema',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      itemCount: _clientesFiltrados.length,
      itemBuilder: (context, index) {
        final cliente = _clientesFiltrados[index];
        return _buildClienteCard(cliente);
      },
    );
  }

  // ── Tarjeta de Cliente ───────────────────────────────────────────────────
  Widget _buildClienteCard(Map<String, dynamic> cliente) {
    final String nombre = cliente['nombre']?.toString() ?? 'Sin Nombre';
    final String email = cliente['email']?.toString() ?? 'Sin correo';
    final String telefono = cliente['telefono']?.toString() ?? 'Sin teléfono';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ClientDetailScreen(cliente: cliente),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                // Avatar con la primera letra del nombre
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [_primary, _primaryDark],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: _primary.withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      nombre.isNotEmpty ? nombre[0].toUpperCase() : 'C',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                // Información del Cliente
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nombre,
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 16.5,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.email_outlined,
                              color: _textSecondary, size: 14),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              email,
                              style: const TextStyle(
                                color: _textSecondary,
                                fontSize: 13,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(Icons.phone_outlined,
                              color: _textSecondary, size: 14),
                          const SizedBox(width: 6),
                          Text(
                            telefono,
                            style: const TextStyle(
                              color: _textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                 const SizedBox(width: 8),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert,
                      color: _textSecondary, size: 22),
                  color: _surfaceLight,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: _border),
                  ),
                  onSelected: (option) {
                    if (option == 'editar') {
                      _mostrarDialogoEditarCliente(cliente);
                    } else if (option == 'eliminar') {
                      _mostrarConfirmacionEliminar(cliente);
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
                          Icon(Icons.delete_outline,
                              color: Color(0xFFFF6B6B), size: 18),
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
          ),
        ),
      ),
    );
  }

  // ── Diálogo: Crear Cliente ───────────────────────────────────────────────
  void _mostrarDialogoCrearCliente() {
    final formKey = GlobalKey<FormState>();
    final nombreCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final telefonoCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    bool obscurePassword = true;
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
                  Icon(Icons.person_add_alt_1_rounded, color: _primary, size: 26),
                  SizedBox(width: 10),
                  Text(
                    'Registrar Cliente',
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
                        'Completa los campos del cliente para registrar su perfil y credenciales de acceso.',
                        style: TextStyle(color: _textSecondary, fontSize: 13, height: 1.4),
                      ),
                      const SizedBox(height: 16),
                      _buildFieldLabel('Nombre Completo'),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: nombreCtrl,
                        style: const TextStyle(color: _textPrimary, fontSize: 14.5),
                        decoration: _inputDecoration(hint: 'ej. Juan Pérez', icon: Icons.person_outline),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Ingresa el nombre' : null,
                      ),
                      const SizedBox(height: 14),
                      _buildFieldLabel('Correo Electrónico'),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        style: const TextStyle(color: _textPrimary, fontSize: 14.5),
                        decoration: _inputDecoration(hint: 'ej. juan@correo.com', icon: Icons.email_outlined),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Ingresa el correo';
                          if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(v.trim())) {
                            return 'Ingresa un correo válido';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      _buildFieldLabel('Teléfono de Contacto'),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: telefonoCtrl,
                        keyboardType: TextInputType.phone,
                        style: const TextStyle(color: _textPrimary, fontSize: 14.5),
                        decoration: _inputDecoration(hint: 'ej. 0998877665', icon: Icons.phone_outlined),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Ingresa el teléfono';
                          final clean = v.trim();
                          if (clean.length != 10 || !RegExp(r'^\d+$').hasMatch(clean)) {
                            return 'Debe tener exactamente 10 dígitos numéricos';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      _buildFieldLabel('Contraseña de Acceso'),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: passwordCtrl,
                        obscureText: obscurePassword,
                        style: const TextStyle(color: _textPrimary, fontSize: 14.5),
                        decoration: InputDecoration(
                          hintText: 'Mínimo 6 caracteres',
                          hintStyle: const TextStyle(color: _textSecondary, fontSize: 13.5),
                          prefixIcon: const Icon(Icons.lock_outline, color: _textSecondary, size: 20),
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                              color: _textSecondary,
                              size: 18,
                            ),
                            onPressed: () => setStateModal(() => obscurePassword = !obscurePassword),
                          ),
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
                          errorBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Colors.redAccent),
                          ),
                          focusedErrorBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
                          ),
                        ),
                        validator: (v) => (v == null || v.length < 6) ? 'Debe tener al menos 6 caracteres' : null,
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
                            await _clienteRepository.crearCliente(
                              email: emailCtrl.text.trim(),
                              password: passwordCtrl.text,
                              nombre: nombreCtrl.text.trim(),
                              telefono: telefonoCtrl.text.trim(),
                            );
                            if (context.mounted) {
                              Navigator.pop(context);
                              _mostrarSnackBar('Cliente creado con éxito', false);
                              _cargarClientes();
                            }
                          } catch (e) {
                            setStateModal(() => isSavingLocal = false);
                            _mostrarSnackBar(e.toString().replaceFirst('Exception: ', ''), true);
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

  // ── Diálogo: Editar Cliente ───────────────────────────────────────────────
  void _mostrarDialogoEditarCliente(Map<String, dynamic> cliente) {
    final formKey = GlobalKey<FormState>();
    final nombreCtrl = TextEditingController(text: cliente['nombre']?.toString() ?? '');
    final emailCtrl = TextEditingController(text: cliente['email']?.toString() ?? '');
    final telefonoCtrl = TextEditingController(text: cliente['telefono']?.toString() ?? '');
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
                    'Editar Cliente',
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
                        'Actualiza la información básica del perfil del cliente.',
                        style: TextStyle(color: _textSecondary, fontSize: 13, height: 1.4),
                      ),
                      const SizedBox(height: 16),
                      _buildFieldLabel('Nombre Completo'),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: nombreCtrl,
                        style: const TextStyle(color: _textPrimary, fontSize: 14.5),
                        decoration: _inputDecoration(hint: 'ej. Juan Pérez', icon: Icons.person_outline),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Ingresa el nombre' : null,
                      ),
                      const SizedBox(height: 14),
                      _buildFieldLabel('Correo Electrónico'),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        style: const TextStyle(color: _textPrimary, fontSize: 14.5),
                        decoration: _inputDecoration(hint: 'ej. juan@correo.com', icon: Icons.email_outlined),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Ingresa el correo';
                          if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(v.trim())) {
                            return 'Ingresa un correo válido';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      _buildFieldLabel('Teléfono de Contacto'),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: telefonoCtrl,
                        keyboardType: TextInputType.phone,
                        style: const TextStyle(color: _textPrimary, fontSize: 14.5),
                        decoration: _inputDecoration(hint: 'ej. 0998877665', icon: Icons.phone_outlined),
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
                            final String clienteId = cliente['id']?.toString() ?? '';
                            await _clienteRepository.actualizarCliente(
                              clienteId,
                              nombre: nombreCtrl.text.trim(),
                              email: emailCtrl.text.trim(),
                              telefono: telefonoCtrl.text.trim(),
                            );
                            if (context.mounted) {
                              Navigator.pop(context);
                              _mostrarSnackBar('Cliente actualizado con éxito', false);
                              _cargarClientes();
                            }
                          } catch (e) {
                            setStateModal(() => isSavingLocal = false);
                            _mostrarSnackBar(e.toString().replaceFirst('Exception: ', ''), true);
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
  void _mostrarConfirmacionEliminar(Map<String, dynamic> cliente) {
    final String clienteId = cliente['id']?.toString() ?? '';
    final String nombre = cliente['nombre']?.toString() ?? 'Cliente';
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
                    'Eliminar Cliente',
                    style: TextStyle(color: _textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              content: Text(
                '¿Estás seguro de que deseas eliminar permanentemente a "$nombre"? '
                'Esta acción eliminará todos sus vehículos registrados y órdenes de trabajo de forma irreversible.',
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
                            await _clienteRepository.eliminarCliente(clienteId);
                            if (context.mounted) {
                              Navigator.pop(context);
                              _mostrarSnackBar('Cliente eliminado con éxito', false);
                              _cargarClientes();
                            }
                          } catch (e) {
                            setStateModal(() => isDeletingLocal = false);
                            _mostrarSnackBar(e.toString().replaceFirst('Exception: ', ''), true);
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

  // ── Utilidades de UI ───────────────────────────────────────────────────────
  Widget _buildFieldLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        color: _textPrimary,
        fontWeight: FontWeight.bold,
        fontSize: 13,
      ),
    );
  }

  InputDecoration _inputDecoration({required String hint, required IconData icon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _textSecondary, fontSize: 13.5),
      prefixIcon: Icon(icon, color: _textSecondary, size: 20),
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
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }

  void _mostrarSnackBar(String mensaje, bool esError) {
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
}
