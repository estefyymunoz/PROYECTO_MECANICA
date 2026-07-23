# Documentación Técnica del Sistema de Gestión de Taller Mecánico

Este documento constituye el registro oficial del desarrollo técnico, arquitectura, diseño de base de datos y especificaciones funcionales del sistema de **Gestión de Taller Mecánico** desarrollado con Flutter y Supabase.

---

## 1. Arquitectura del Sistema

El sistema implementa una arquitectura híbrida cliente-servidor responsiva basada en Flutter para la interfaz multi-plataforma y Supabase como BaaS (Backend as a Service).

```
+-----------------------------------------------------------------------+
|                         APLICACIÓN FLUTTER                            |
|                                                                       |
|   [ Módulo Administrador ]                [ Módulo Cliente ]          |
|   - Directorio de Clientes                - Mi Garaje                 |
|   - Ficha & Garaje del Cliente            - Historial Mantenimiento   |
|   - Cierre & Modal de Cobro               - Pagos & Abonos            |
|   - Finanzas & Caja Diaria                - Campanita Notificaciones  |
+-----------------------------------++----------------------------------+
                                    || (Peticiones HTTPS & WebSockets)
                                    \/
+-----------------------------------------------------------------------+
|                           SUPABASE BACKEND                            |
|                                                                       |
|   - PostgreSQL (Tablas: usuarios, vehiculos, ordenes_trabajo)         |
|   - GoTrue Authentication (Manejo de Sesión JWT)                       |
|   - Realtime Engine (WebSocket Channels: ordenes_trabajo)             |
+-----------------------------------------------------------------------+
```

### Tecnologías Clave:
- **Frontend / Cliente Mobile & Web:** Flutter (Dart 3.x), arquitectura basada en repositorios y gestión de estado local con `StatefulWidget`.
- **Base de Datos Relacional:** PostgreSQL alojado en Supabase con restricciones de integridad referencial.
- **Autenticación & Seguridad:** Supabase Auth con tokens JWT y verificación de sesión activa (`currentSession`).
- **Sincronización en Tiempo Real:** Supabase Realtime via WebSockets (`RealtimeChannel` listening `PostgresChangeEvent.all`).
- **Diseño Visual:** Tema oscuro dinámico (*Dark Theme*) con colores Tailored (`#0F1117`, `#1A1D27`, `#252836`) y acentos de color naranja (`#FF6B35`).

---

## 2. Esquema de Base de Datos (`ordenes_trabajo`)

La tabla principal `ordenes_trabajo` almacena la bitácora de servicios, estados operativos y transacciones financieras del taller.

| Columna | Tipo de Dato | Restricción | Descripción |
| :--- | :--- | :--- | :--- |
| `id` | `UUID` | Primary Key, `default gen_random_uuid()` | Identificador único universal de la orden. |
| `vehiculo_id` | `UUID` | Foreign Key (`vehiculos.id`) | Identificador del vehículo asociado. |
| `fecha_ingreso` | `TIMESTAMPTZ` | Default `now()` | Fecha y hora de recepción del auto. |
| `estado` / `estado_servicio` | `VARCHAR` | Enum / Check | Estado operativo (`'Pendiente'`, `'En Progreso'`, `'Terminado'`, `'Entregado'`). |
| `observaciones` | `TEXT` | Nullable | Descripción de fallas o trabajos requeridos. |
| `monto_total` | `NUMERIC(10,2)` | Default `0.00` | Presupuesto total asignado a la reparación. |
| `monto_pagado` | `NUMERIC(10,2)` | Default `0.00` | Monto acumulado de cobros/anticipos/abonos realizados. |
| `saldo_restante` | `NUMERIC(10,2)` | Default `0.00` | Diferencia computable (`monto_total - monto_pagado`). |
| `estado_pago` | `VARCHAR` | Default `'Pendiente'` | Estatus financiero (`'Pendiente'`, `'Abonado'`, `'Pagado'`). |
| `metodo_pago` | `VARCHAR` | Nullable | Método de pago registrado (`'Efectivo'`, `'Transferencia'`, `'Tarjeta'`, `'Otro'`). |

---

## 3. Módulos Principales del Sistema

### 3.1. Sistema de Pagos y Abonos (Cliente y Admin)
- **Flujo Bidireccional:** El cliente puede registrar pagos o abonos desde su app eligiendo el monto e indicando su método de pago (`Transferencia`, `Tarjeta`, `Efectivo en Taller`).
- **Cálculo Automático en Backend/App:**
  - `saldo_restante = max(0, monto_total - nuevo_monto_pagado)`
  - `estado_pago`:
    - `monto_pagado == 0` $\rightarrow$ `'Pendiente'`
    - `0 < monto_pagado < monto_total` $\rightarrow$ `'Abonado'`
    - `monto_pagado >= monto_total` $\rightarrow$ `'Pagado'`
- **Comportamiento Visual Dinámico:** En las tarjetas del garaje del cliente, si el `saldo_restante` es $0.00$ o el estatus es `'Pagado'`, el botón *"Pagar / Abonar"* se oculta automáticamente y es sustituido por una etiqueta verde destacada: **`✅ Pagado al 100%`**.

### 3.2. Campanita de Notificaciones Inteligente (`NotificationBell`)
- **Badge Flotante con Contador:** En la barra superior (`AppBar`) del Dashboard del Cliente se presenta un icono de campanita con un punto/contador rojo en tiempo real.
- **Filtro Estricto de Alertas:** Filtra activamente para incluir **únicamente** órdenes en las que exista un saldo por cobrar (`saldo_restante > 0` o `estado_pago != 'Pagado'`).
- **Navegación Interactiva Directa:** Al presionar cualquier notificación de la pantalla `ClientNotificationsScreen`, redirige al cliente al garaje con la opción inmediata de abonar o cancelar su cuenta.

### 3.3. Validación de Entrega y Despacho Bloqueante (Admin)
- **Control de Seguridad Financiera:** En `ClientDetailScreen`, si el administrador intenta modificar el estado de la orden a **"Entregado"** y el vehículo aún registra un `saldo_restante > 0`:
  - La aplicación **bloquea la operación** mediante el cuadro de diálogo bloqueante `_mostrarAlertaDespachoBloqueado`.
  - Muestra un mensaje explicativo: `⛔ Por políticas de seguridad del taller, no puedes entregar un vehículo con cuentas por cobrar abiertas.`
  - Ofrece la acción directa **"Registrar Cobro Ahora"** para abrir el modal `CloseOrderDialog`.

### 3.4. Módulo de Finanzas y Caja Diaria (`AdminFinanceScreen`)
- **Indicadores KPIs en Tiempo Real:**
  - **Ingresos del Día:** Suma acumulada de cobros registrados en la fecha actual (`monto_pagado`).
  - **Ingresos del Mes:** Suma de cobros del mes en curso.
  - **Cuentas por Cobrar:** Suma total de saldos pendientes por liquidar (`saldo_restante`).
- **Sincronización Supabase Realtime:** A través de canales WebSocket (`RealtimeChannel.onPostgresChanges`), cualquier abono o pago realizado por el cliente o administrador impacta en vivo las métricas financieras sin necesidad de reiniciar la app.

---

## 4. Garantía de Integridad y Saneamiento de Datos

- **Saneamiento UUID:** Para evitar excepciones del tipo `invalid input syntax for type uuid: ""`, todas las funciones de actualización y entidades (`Vehiculo`, `OrdenTrabajo`) convierten explícitamente cadenas vacías (`""`) a `null` antes de enviarlas a las consultas de Supabase.
- **Verificación de Sesión Activa:** Todos los repositorios validan la existencia de `currentSession` previa a cualquier consulta SQL o llamada API.

---

## 5. Registro de Archivos Principales del Proyecto

```
PROYECTO_MECANICA/
├── lib/
│   ├── Api/
│   │   └── supabase_config.dart          # Inicializador centralizado de Supabase
│   ├── entities/
│   │   ├── orden_trabajo.dart            # Entidad OrdenTrabajo con campos financieros
│   │   ├── vehiculo.dart                 # Entidad Vehiculo saneada
│   │   └── usuario.dart                  # Entidad Usuario
│   ├── repositories/
│   │   ├── orden_trabajo_repository.dart # Consultas y mutaciones de órdenes
│   │   ├── vehiculo_repository.dart      # Historial de cliente y pagos
│   │   ├── cliente_repository.dart       # Directorio de clientes
│   │   └── auth_repository.dart          # Gestión de autenticación
│   ├── screen/
│   │   ├── admin/
│   │   │   ├── admin_dashboard_screen.dart # Menú principal del Administrador
│   │   │   ├── admin_clients_screen.dart   # Directorio de clientes con buscador
│   │   │   ├── client_detail_screen.dart   # Ficha de cliente, validación entrega y cobros
│   │   │   ├── admin_finance_screen.dart   # Finanzas, caja diaria y Realtime
│   │   │   └── orden_form_screen.dart      # Creación/edición con cobro inicial
│   │   ├── cliente/
│   │   │   ├── client_dashboard_screen.dart# Panel principal del cliente y alertas
│   │   │   ├── cliente_home_screen.dart    # Garaje, pagos y badge "Pagado al 100%"
│   │   │   ├── client_notifications_screen.dart # Campanita de notificaciones
│   │   │   ├── vehicle_history_screen.dart # Linea de tiempo de mantenimientos
│   │   │   └── vehiculo_form_screen.dart   # Registro y edición de autos
│   │   └── auth/
│   │       ├── login_screen.dart           # Inicio de sesión por roles
│   │       └── register_screen.dart        # Registro con confirmación de clave
│   └── main.dart                           # Rutas y punto de entrada de la aplicación
└── DOCUMENTACION_TECNICA.md                 # Documento técnico oficial
```
