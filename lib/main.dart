import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'Api/supabase_config.dart';
import 'screen/admin/admin_clients_screen.dart';
import 'screen/admin/admin_dashboard_screen.dart';
import 'screen/admin/admin_finance_screen.dart';
import 'screen/admin/orden_form_screen.dart';
import 'screen/auth/login_screen.dart';
import 'screen/auth/register_screen.dart';
import 'screen/cliente/client_dashboard_screen.dart';
import 'screen/cliente/client_notifications_screen.dart';
import 'screen/cliente/cliente_home_screen.dart';
import 'screen/cliente/vehicle_history_screen.dart';
import 'screen/cliente/vehiculo_form_screen.dart';
import 'screen/cliente/servicio_checklist_screen.dart';

Future<void> main() async {
  // Garantiza que los bindings de Flutter estén inicializados
  // antes de ejecutar cualquier código asíncrono.
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializa Supabase usando la clase de configuración centralizada.
  await SupabaseConfig.initialize();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mecánica Automotriz',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepOrange),
        useMaterial3: true,
      ),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('es', ''),
      ],
      locale: const Locale('es', ''),
      initialRoute: '/login',
      routes: {
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/admin_home': (context) => const AdminDashboardScreen(),
        '/admin_clientes': (context) => const AdminClientsScreen(),
        '/admin_finanzas': (context) => const AdminFinanceScreen(),
        '/cliente_home': (context) => const ClientDashboardScreen(),
        '/cliente_garaje': (context) => const ClienteHomeScreen(),
        '/cliente_historial': (context) => const VehicleHistoryScreen(),
        '/cliente_notificaciones': (context) => const ClientNotificationsScreen(),
        '/agregar_vehiculo': (context) => const VehiculoFormScreen(),
        '/crear_orden': (context) => const OrdenFormScreen(),
        '/servicio_checklist': (context) => ServicioChecklistScreen(
              serviceType: ModalRoute.of(context)!.settings.arguments as String,
            ),
      },
    );
  }
}
