import 'package:flutter/widgets.dart';
import '../network/cloud_client.dart';

enum AppLanguage { english, spanish }

extension AppLanguageCode on AppLanguage {
  String get code => this == AppLanguage.spanish ? 'es' : 'en';

  /// en_US (por defecto) o es_419.
  Locale get locale => this == AppLanguage.spanish
      ? const Locale('es', '419')
      : const Locale('en', 'US');
}

class ZenroomI18n extends InheritedWidget {
  const ZenroomI18n({super.key, required this.language, required super.child});

  final AppLanguage language;

  static AppLanguage languageOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ZenroomI18n>()?.language ??
      AppLanguage.english;

  @override
  bool updateShouldNotify(ZenroomI18n oldWidget) =>
      language != oldWidget.language;
}

String tr(BuildContext context, String source) =>
    translate(ZenroomI18n.languageOf(context), source);

String translate(AppLanguage language, String source) {
  if (language == AppLanguage.english) {
    final failed = RegExp(
      r'^Error (\d+) al consultar Cloud API\.$',
    ).firstMatch(source);
    if (failed != null) {
      return 'Error ${failed.group(1)} while querying Cloud API.';
    }
    return _esToEn[source] ?? source;
  }
  final exact = _enToEs[source];
  if (exact != null) return exact;

  final active = RegExp(r'^Active \((\d+)\)$').firstMatch(source);
  if (active != null) return 'Activas (${active.group(1)})';
  final sent = RegExp(r'^(\d+) sent$').firstMatch(source);
  if (sent != null) return '${sent.group(1)} enviados';
  final ofRooms = RegExp(r'^of (\d+)$').firstMatch(source);
  if (ofRooms != null) return 'de ${ofRooms.group(1)}';
  final updated = RegExp(r'^Updated (\d+) min ago$').firstMatch(source);
  if (updated != null) return 'Actualizado hace ${updated.group(1)} min';
  final live = RegExp(r'^Live · (\d+)s$').firstMatch(source);
  if (live != null) return 'En vivo · hace ${live.group(1)} s';
  final people = RegExp(r'^(\d+) people$').firstMatch(source);
  if (people != null) return '${people.group(1)} personas';
  final minutes = RegExp(r'^(\d+) minutes detected$').firstMatch(source);
  if (minutes != null) return '${minutes.group(1)} min detectados';
  final classify = RegExp(r'^Classify (.+)$').firstMatch(source);
  if (classify != null) return 'Clasificar ${classify.group(1)}';
  final noiseAbove = RegExp(r'^Noise above (\d+(?:\.\d+)?) dB\(A\)$').firstMatch(
    source,
  );
  if (noiseAbove != null) {
    return 'Ruido superior a ${noiseAbove.group(1)} dB(A)';
  }
  final tempAbove = RegExp(r'^Temperature above (\d+(?:\.\d+)?) °C$').firstMatch(
    source,
  );
  if (tempAbove != null) {
    return 'Temperatura superior a ${tempAbove.group(1)} °C';
  }
  final rhAbove = RegExp(r'^Humidity above (\d+(?:\.\d+)?) %$').firstMatch(
    source,
  );
  if (rhAbove != null) return 'Humedad superior a ${rhAbove.group(1)} %';
  final floor = RegExp(r'^Floor (\d+)(.*)$').firstMatch(source);
  if (floor != null) {
    final detail = floor
        .group(2)!
        .replaceAll('open area', 'área abierta')
        .replaceAll('meeting room', 'sala de reuniones')
        .replaceAll('call booth', 'cabina de llamadas')
        .replaceAll('focus room', 'sala de concentración')
        .replaceAll('study room', 'sala de estudio');
    return 'Piso ${floor.group(1)}$detail';
  }
  return source;
}

const _esToEn = <String, String>{
  'No se pudo conectar con Cloud API.': 'Could not connect to Cloud API.',
  'Token inválido.': 'Invalid token.',
  invalidCredentialsMessage: 'Invalid email or password.',
  accountDisabledMessage:
      'This account is deactivated. Contact an administrator.',
  'Ingresa tu correo y contraseña.': 'Enter your email and password.',
  'Completa los campos, usa 8 caracteres y acepta los términos.':
      'Complete the fields, use at least 8 characters and accept the terms.',
  'Cuenta de demostración lista. Inicia sesión para explorar.':
      'Demo account ready. Sign in to explore.',
  'Cuenta creada como miembro. Inicia sesión.':
      'Member account created. Sign in.',
  'Completa los campos y usa al menos 8 caracteres.':
      'Complete the fields and use at least 8 characters.',
};

const _enToEs = <String, String>{
  'Contents': 'Contenido',
  'Welcome back': 'Bienvenido de nuevo',
  'Your spaces and comfort data are waiting.':
      'Tus espacios y datos de confort te esperan.',
  'Email address': 'Correo electrónico',
  'Demo role': 'Rol de demostración',
  'New to SenseWork?': '¿Eres nuevo en SenseWork?',
  'Sign up': 'Registrarse',
  'By continuing you accept the ': 'Al continuar aceptas los ',
  'SENSEWORK · REAL-TIME COMFORT · CONNECTED SPACES':
      'SENSEWORK · CONFORT EN TIEMPO REAL · ESPACIOS CONECTADOS',
  'Discover the comfort of each room before choosing.':
      'Descubre el confort de cada sala antes de elegirla.',
  'Prepare your administrator account to monitor your spaces.':
      'Prepara tu cuenta de administrador para monitorear tus espacios.',
  'First name': 'Nombre',
  'Last name': 'Apellido',
  'Your first name': 'Tu nombre',
  'Your last name': 'Tu apellido',
  'I manage a coworking space': 'Administro un coworking',
  'Monitor rooms, devices and alerts as an administrator.':
      'Monitorea salas, dispositivos y alertas como administrador.',
  'Administrator access requires backend approval.':
      'El acceso de administrador requiere autorización del backend.',
  'Already have an account?': '¿Ya tienes una cuenta?',
  'Show password': 'Mostrar contraseña',
  'Hide password': 'Ocultar contraseña',
  'Know how every room feels': 'Conoce cómo se siente cada sala',
  'Know how every room feels before your members complain.':
      'Conoce cómo se siente cada sala antes de que los miembros se quejen.',
  'Members and administrators sign in with the same account they use on the web.':
      'Miembros y administradores ingresan con la misma cuenta que usan en la web.',
  'by SenseWork': 'de SenseWork',
  'Email': 'Correo',
  'Password': 'Contraseña',
  'Explore as': 'Explorar como',
  'Member': 'Miembro',
  'Administrator': 'Administrador',
  'Sign in': 'Iniciar sesión',
  'Signing in…': 'Ingresando…',
  'New to Zenroom? ': '¿Nuevo en Zenroom? ',
  'Create an account': 'Crear una cuenta',
  'Forgot your password?': '¿Olvidaste tu contraseña?',
  'By signing in you accept the ': 'Al iniciar sesión aceptas los ',
  ' and the ': ' y la ',
  'Terms of Service': 'Términos del servicio',
  'Privacy Policy': 'Política de privacidad',
  'Create your account': 'Crea tu cuenta',
  'Cloud API creates new accounts as members. An administrator can assign elevated access.':
      'Cloud API crea las cuentas nuevas como miembros. Un administrador puede asignar acceso adicional.',
  'Full name': 'Nombre completo',
  'First and last name': 'Nombre y apellido',
  'Work email': 'Correo de trabajo',
  'At least 8 characters': 'Al menos 8 caracteres',
  'I accept the Terms of Service and Privacy Policy':
      'Acepto los Términos del servicio y la Política de privacidad',
  'Create account': 'Crear cuenta',
  'Creating…': 'Creando…',
  'Already have an account? Sign in': '¿Ya tienes una cuenta? Inicia sesión',
  'Rooms': 'Salas',
  'Room': 'Sala',
  'Report': 'Reportar',
  'Profile': 'Perfil',
  'Overview': 'Resumen',
  'Alerts': 'Alertas',
  'More': 'Más',
  'Search': 'Buscar',
  'Search a room': 'Buscar una sala',
  'Quiet': 'Silenciosa',
  'Cool': 'Fresca',
  'Free now': 'Libre ahora',
  'Floor 2': 'Piso 2',
  'Optimal': 'Óptima',
  'Moderate': 'Moderada',
  'Not recommended': 'No recomendada',
  'No data': 'Sin datos',
  'No recent data': 'Sin datos recientes',
  'No rooms match this search.': 'No hay salas que coincidan con la búsqueda.',
  'Comfort status is an estimate based on the latest values.':
      'El estado de confort se estima con las últimas lecturas.',
  'Noise': 'Ruido',
  'Temp.': 'Temp.',
  'Temperature': 'Temperatura',
  'Early temperature warning': 'Aviso temprano de temperatura',
  'min forecast': 'min de pronóstico',
  'Humidity': 'Humedad',
  'Presence': 'Presencia',
  'Free': 'Libre',
  'Occupied': 'Ocupada',
  'Usual noise by hour': 'Ruido habitual por hora',
  'dB(A) · usual level': 'dB(A) · nivel habitual',
  'History is unavailable.': 'El historial no está disponible.',
  'Not enough readings yet for a reliable hourly profile.':
      'Aún no hay lecturas suficientes para un perfil horario confiable.',
  'No recent data for this room.': 'No hay datos recientes de esta sala.',
  'Door light: green · Auto': 'Luz de puerta: verde · Auto',
  'Door light: amber · Auto': 'Luz de puerta: ámbar · Auto',
  'Door light: red · Auto': 'Luz de puerta: roja · Auto',
  'Door light: off · Auto': 'Luz de puerta: apagada · Auto',
  'Report discomfort': 'Reportar incomodidad',
  'Tell the site team what bothers you. We compare it with the reading of the room at that moment.':
      'Cuéntale al equipo de la sede qué te incomoda. Lo compararemos con la lectura de la sala en ese momento.',
  'Choose a room': 'Elige una sala',
  'What is the problem?': '¿Cuál es el problema?',
  'Too noisy': 'Demasiado ruido',
  'Too warm': 'Demasiado calor',
  'Too cold': 'Demasiado frío',
  'Comment (optional)': 'Comentario (opcional)',
  'Add details': 'Añade detalles',
  'Send report': 'Enviar reporte',
  'Site': 'Sede',
  'Notifications': 'Notificaciones',
  'Language': 'Idioma',
  'My reports': 'Mis reportes',
  'Sign out': 'Cerrar sesión',
  'On': 'Activadas',
  'No demo reports yet.': 'Aún no hay reportes de ejemplo.',
  'Notification preferences': 'Preferencias de notificaciones',
  'Report history': 'Historial de reportes',
  'Password reset': 'Restablecer contraseña',
  'Active': 'Activas',
  'Acknowledged': 'Atendidas',
  'Closed': 'Cerradas',
  'All rooms look calm.': 'Todas las salas están tranquilas.',
  'All calm in this view.': 'Todo está tranquilo en esta vista.',
  'Rooms needing attention': 'Salas que requieren atención',
  'monitored': 'monitoreadas',
  'need attention': 'requieren atención',
  'Conditions are moderate': 'Las condiciones son moderadas',
  'No recent data from this device': 'Sin datos recientes del dispositivo',
  'Noise above 60 dB(A)': 'Ruido superior a 60 dB(A)',
  'Temperature above 25 °C': 'Temperatura superior a 25 °C',
  'Occupancy': 'Ocupación',
  // Rango de cada lectura frente a su umbral.
  'In range': 'En rango',
  'Near the limit': 'Cerca del límite',
  'Out of range': 'Fuera de rango',
  // Sensores del ESP32 en el detalle de sala.
  'ESP32 sensors': 'Sensores del ESP32',
  'Motion': 'Movimiento',
  'Detected': 'Detectado',
  'No motion': 'Sin movimiento',
  'Distance': 'Distancia',
  'Opened': 'Abierta',
  'Duration': 'Duración',
  'Not yet': 'Todavía no',
  'Threshold 60': 'Umbral 60',
  'Max 67': 'Máx. 67',
  'Corrective action': 'Acción correctiva',
  'Acknowledged by': 'Atendida por',
  'Discrepancies': 'Discrepancias',
  'Only discrepancies': 'Solo discrepancias',
  'No reports with discrepancies.': 'No hay reportes con discrepancias.',
  'Discrepancy: the temperature was within the comfort range':
      'Discrepancia: la temperatura estaba dentro del rango de confort',
  'Discrepancy: the noise was within the threshold':
      'Discrepancia: el ruido estaba dentro del umbral',
  'Discrepancy: the reading was within the threshold':
      'Discrepancia: la lectura estaba dentro del umbral',
  'Describe what was done': 'Describe lo que se hizo',
  'Acknowledge and save': 'Atender y guardar',
  'Sites & rooms': 'Sedes y salas',
  'Room types': 'Tipos de sala',
  'Thresholds': 'Umbrales',
  'Edge credentials': 'Credenciales Edge',
  'Insights': 'Análisis',
  'Reports': 'Reportes',
  'Devices': 'Dispositivos',
  'Diagnostics': 'Diagnóstico',
  'Members': 'Miembros',
  'Address': 'Dirección',
  'Name': 'Nombre',
  'Code': 'Código',
  'Status': 'Estado',
  'Classification': 'Clasificación',
  'Add site': 'Añadir sede',
  'Add room': 'Añadir sala',
  'Add room type': 'Añadir tipo de sala',
  'Add type': 'Añadir tipo',
  'Classify room': 'Clasificar sala',
  'Manual room creation': 'Creación manual de sala',
  'Register your sites and classify each room by its use.':
      'Registra tus sedes y clasifica cada sala según su uso.',
  'Each type groups rooms with the same use and thresholds.':
      'Cada tipo agrupa salas con el mismo uso y los mismos umbrales.',
  'New types can have comfort thresholds.':
      'Los tipos nuevos pueden tener umbrales de confort.',
  'Comfort thresholds': 'Umbrales de confort',
  'An alert opens when a value stays above its level for the sustained time.':
      'Se abre una alerta cuando un valor supera su límite durante el tiempo indicado.',
  'Warning': 'Advertencia',
  'Critical': 'Crítico',
  'Sustained (min)': 'Duración (min)',
  'Save thresholds': 'Guardar umbrales',
  'Save': 'Guardar',
  'Saving…': 'Guardando…',
  'Cancel': 'Cancelar',
  'New credential': 'Nueva credencial',
  'Generate key': 'Generar clave',
  'Generating…': 'Generando…',
  'Node name': 'Nombre del nodo',
  'Copy key': 'Copiar clave',
  'Copy this key now. It is shown only once.':
      'Copia esta clave ahora. Solo se muestra una vez.',
  'Revoke credential': 'Revocar credencial',
  'Revoke': 'Revocar',
  'Period': 'Período',
  'Last 7 days': 'Últimos 7 días',
  'Last 30 days': 'Últimos 30 días',
  'Change per hour': 'Cambio por hora',
  'Indoor vs outdoor (r)': 'Interior frente a exterior (r)',
  'Noise vs occupied time (r)': 'Ruido frente a ocupación (r)',
  'Correlation': 'Correlación',
  'Samples': 'Muestras',
  'Noise anomalies': 'Anomalías de ruido',
  'Thermal drift': 'Variación térmica',
  'Historical reports': 'Reportes históricos',
  'Generate historical report': 'Generar reporte histórico',
  'Copy CSV': 'Copiar CSV',
  'Member report': 'Reporte de miembro',
  'Complaint': 'Incomodidad',
  'IoT devices of the site and their connection status.':
      'Dispositivos IoT de la sede y su estado de conexión.',
  'Connection': 'Conexión',
  'Online': 'En línea',
  'Online · demo': 'En línea · demo',
  'Last upload': 'Última carga',
  'Pending readings': 'Lecturas pendientes',
  'Lost batches': 'Lotes perdidos',
  'Identify device': 'Identificar dispositivo',
  'Identify': 'Identificar',
  'Register device': 'Registrar dispositivo',
  'Account active': 'Activa',
  'Account deactivated': 'Desactivada',
  'Credential active': 'Activa',
  'Credential revoked': 'Revocada',
  'Invitations by email are not available yet: accounts are created with a password from the sign-up form.':
      'Las invitaciones por correo aún no están disponibles: las cuentas se crean con contraseña desde el registro.',
  'Never reported': 'Nunca ha reportado',
  'Offline': 'Desconectado',
  'Last seen': 'Última conexión',
  'Pending upload': 'Pendiente de subir',
  'Version': 'Versión',
  'Rooms reported': 'Salas reportadas',
  'Permissions': 'Permisos',
  'Revoked': 'Revocada',
  'Reactivate': 'Reactivar',
  'Admin': 'Administrador',
  'Deactivated': 'Desactivado',
  'Nothing to show yet.': 'Aún no hay nada que mostrar.',
  'No device has reported yet. Devices appear when their first reading arrives.':
      'Ningún dispositivo ha reportado todavía. Aparecen al llegar su primera lectura.',
  'No Edge node has sent a heartbeat yet.':
      'Ningún nodo Edge ha enviado su latido todavía.',
  'No credentials yet.': 'Aún no hay credenciales.',
  'Member invitations': 'Invitaciones a miembros',
  'Invite member': 'Invitar miembro',
  'Send invitation': 'Enviar invitación',
  'Deactivate member': 'Desactivar miembro',
  'Deactivate': 'Desactivar',
  'Role': 'Rol',
  'Yes': 'Sí',
  'No': 'No',
  'Unit': 'Unidad',
  'New': 'Nuevo',
  'Registered': 'Registrado',
  'Select site': 'Seleccionar sede',
  'No sites available.': 'No hay sedes disponibles.',
  'Select room': 'Seleccionar sala',
  'Floor': 'Piso',
  'Capacity': 'Capacidad',
  'Display name': 'Nombre visible',
  'Reliable': 'Confiable',
  'Preparing…': 'Preparando…',
  '1 min ago': 'Hace 1 min',
  'CSV copied to clipboard.': 'CSV copiado al portapapeles.',
  'Choose a site and complete both fields.':
      'Elige una sede y completa ambos campos.',
  'Choose a site from the selector on admin screens.':
      'Elige una sede desde el selector de las pantallas de administración.',
  'Create a room type first.': 'Primero crea un tipo de sala.',
  'Enter a node name.': 'Ingresa un nombre para el nodo.',
  'Credential created': 'Credencial creada',
  'Room classified.': 'Sala clasificada.',
  'Room type saved.': 'Tipo de sala guardado.',
  'Site saved.': 'Sede guardada.',
  'Thresholds saved.': 'Umbrales guardados.',
  'Demo thresholds updated for this screen.':
      'Umbrales de ejemplo actualizados en esta pantalla.',
  'Discomfort (PPD)': 'Incomodidad (PPD)',
  'Discomfort reports': 'Reportes de incomodidad',
  'Noise (LAeq)': 'Ruido (LAeq)',
  'Edge status · demo': 'Estado Edge · demo',
  'Cloud API does not expose a device directory or registration endpoint.':
      'Cloud API aún no ofrece un directorio ni registro de dispositivos.',
  'Cloud API does not expose edge diagnostics yet.':
      'Cloud API aún no ofrece diagnósticos Edge.',
  'Cloud API does not list or revoke existing credentials.':
      'Cloud API no lista ni revoca credenciales existentes.',
  'Cloud API does not list, invite or deactivate members.':
      'Cloud API no lista, invita ni desactiva miembros.',
  'Connection and data quality of the local edge node.':
      'Conexión y calidad de datos del nodo Edge local.',
  'Edge devices download new values so alerts continue working without internet.':
      'Los dispositivos Edge descargan valores nuevos para que las alertas sigan funcionando sin internet.',
  'Historical reports by room and discomfort reports sent by members.':
      'Reportes históricos por sala y reportes de incomodidad enviados por miembros.',
  'Keys that let the local edge node send room readings to the cloud.':
      'Claves que permiten al nodo Edge local enviar lecturas de salas a la nube.',
  'People of your coworking who can check rooms from the web or the mobile app.':
      'Personas del coworking que pueden consultar las salas desde la web o la app.',
  'Reading history can be copied as CSV. PDF export is not available.':
      'El historial de lecturas se puede copiar como CSV. La exportación a PDF no está disponible.',
  'The firmware code must match the code configured in the device.':
      'El código del firmware debe coincidir con el configurado en el dispositivo.',
  'The member receives an email to create a password.':
      'El miembro recibe un correo para crear su contraseña.',
  'Trends by room and their relation with the weather outside.':
      'Tendencias por sala y su relación con el clima exterior.',
  'Warning must be below critical and duration must be positive.':
      'El umbral de advertencia debe ser menor que el crítico y la duración debe ser positiva.',
  'No open alerts.': 'No hay alertas abiertas.',
  'No acknowledged alerts waiting to close.':
      'No hay alertas atendidas pendientes de cierre.',
  'No closed alerts yet.': 'Aún no hay alertas cerradas.',
  'Device offline': 'Dispositivo sin conexión',
  'Occupancy not available': 'Ocupación no disponible',
  '1 person': '1 persona',
  'Sustained noise': 'Ruido sostenido',
  'Thermal discomfort (PPD)': 'Incomodidad térmica (PPD)',
  'Value': 'Valor',
  'Acknowledge': 'Atender',
  'Acknowledge alert': 'Atender alerta',
  'Write the corrective action taken. It is saved with the alert.':
      'Escribe la acción correctiva realizada. Se guarda con la alerta.',
  'Alert acknowledged.': 'Alerta atendida.',
  'Open alert': 'Alerta abierta',
  'Acknowledged alert': 'Alerta atendida',
  'Closed alert': 'Alerta cerrada',
  'Closed at': 'Cerrada',
  'The corrective action must have between 3 and 500 characters.':
      'La acción correctiva debe tener entre 3 y 500 caracteres.',
  'This alert is no longer open. Refresh the list.':
      'Esta alerta ya no está abierta. Actualiza la lista.',
  'Retry': 'Reintentar',
  'Reports by room': 'Reportes por sala',
  'No discomfort reports yet.': 'Aún no hay reportes de incomodidad.',
  'Total': 'Total',
  'Latest reports': 'Últimos reportes',
  'No recent reading': 'Sin lectura reciente',
  'Reason': 'Motivo',
  'Sent': 'Enviado',
  'Reading at that moment': 'Lectura en ese momento',
  'Report sent. Thank you.': 'Reporte enviado. Gracias.',
  'Sending…': 'Enviando…',
  'You have not sent any report yet.': 'Aún no has enviado ningún reporte.',
  'The comment can have up to 500 characters.':
      'El comentario puede tener hasta 500 caracteres.',
  'You already reported this in this room less than 10 minutes ago.':
      'Ya reportaste este motivo en esta sala hace menos de 10 minutos.',
  'This room no longer exists.': 'Esta sala ya no existe.',
  'Create one key per edge node. It sends readings and alerts.':
      'Crea una clave por nodo Edge. Envía lecturas y alertas.',
  'Info': 'Información',
  'This alert no longer exists.': 'Esta alerta ya no existe.',
  // Cuentas por coworking, perfil, salas y ayuda.
  'A device appears as offline. What should I check?':
      'Un dispositivo aparece sin conexión. ¿Qué reviso?',
  'A room with this name already exists in this site.':
      'Ya existe una sala con este nombre en este local.',
  'An alert opens when a value stays above its threshold for the sustained minutes set in Thresholds. It closes automatically when the room returns to normal. You can acknowledge it and record the corrective action from Alerts.':
      'Una alerta se abre cuando un valor se mantiene por encima de su umbral durante los minutos sostenidos definidos en Umbrales. Se cierra sola cuando la sala vuelve a la normalidad. Puedes reconocerla y registrar la acción correctiva desde Alertas.',
  'Any site (previous key)': 'Cualquier local (clave anterior)',
  'Can I change the language?': '¿Puedo cambiar el idioma?',
  'Change password': 'Cambiar contraseña',
  'Confirm new password': 'Confirma la nueva contraseña',
  'Could not change the password': 'No se pudo cambiar la contraseña',
  'Could not delete the room': 'No se pudo eliminar la sala',
  'Could not update the profile': 'No se pudo actualizar el perfil',
  'Could not update your room': 'No se pudo actualizar tu sala',
  'Coworking administrator': 'Administrador de coworking',
  'Create a site before saving thresholds.':
      'Crea un local antes de guardar los umbrales.',
  'Create a site first': 'Primero crea un local',
  'Current password': 'Contraseña actual',
  'Delete room': 'Eliminar sala',
  'Did not find your answer? Contact the administrator of your coworking space.':
      '¿No encontraste tu respuesta? Contacta al administrador de tu coworking.',
  'Edit profile': 'Editar perfil',
  'Edit room': 'Editar sala',
  'Enter a whole number between 1 and 500.':
      'Ingresa un número entero entre 1 y 500.',
  'Frequently asked questions': 'Preguntas frecuentes',
  'Frequently asked questions about SenseWork':
      'Preguntas frecuentes sobre SenseWork',
  'How do I add a room?': '¿Cómo agrego una sala?',
  'How do I change the comfort thresholds?':
      '¿Cómo cambio los umbrales de confort?',
  'How do I choose a room?': '¿Cómo elijo una sala?',
  'How do I choose my room?': '¿Cómo elijo mi sala?',
  'How do I connect a new edge node?': '¿Cómo conecto un nuevo nodo Edge?',
  'How do I give someone access?': '¿Cómo le doy acceso a alguien?',
  'How do I report a problem in a room?':
      '¿Cómo reporto un problema en una sala?',
  'How is occupancy calculated?': '¿Cómo se calcula la ocupación?',
  'How often is the data updated?': '¿Cada cuánto se actualizan los datos?',
  'If a device keeps sending data with this room code, the room will be created again automatically.':
      'Si un dispositivo sigue enviando datos con el código de esta sala, la sala se volverá a crear automáticamente.',
  'In Rooms, compare the noise, temperature and occupancy of each room and open it to see its recent trend. Rooms in green offer the best conditions right now.':
      'En Salas, compara el ruido, la temperatura y la ocupación de cada sala y ábrela para ver su tendencia reciente. Las salas en verde ofrecen las mejores condiciones en este momento.',
  'Members appear here when they press "This is my room" in one of your rooms.':
      'Los miembros aparecen aquí cuando pulsan "Esta es mi sala" en una de tus salas.',
  'Leave empty to use 1 person.': 'Déjalo vacío para usar 1 persona.',
  'Members appear here when they press "Join this coworking" in one of your rooms.':
      'Los miembros aparecen aquí cuando pulsan "Unirme a este coworking" en una de tus salas.',
  'New password': 'Nueva contraseña',
  'No members yet.': 'Aún no hay miembros.',
  'Password changed.': 'Contraseña cambiada.',
  'People saved.': 'Personas guardadas.',
  'People when occupied (1-500)': 'Personas cuando está ocupada (1-500)',
  'Platform administrator': 'Administrador de la plataforma',
  'Profile updated.': 'Perfil actualizado.',
  'Register your sites and rooms': 'Registra tus sedes y salas',
  'Room created.': 'Sala creada.',
  'Room name': 'Nombre de sala',
  'Site created.': 'Sede creada.',
  'The Edge must use this site code': 'El Edge debe usar este código de local',
  'The color compares the latest reading with the comfort thresholds of the site. Green (optimal): every value is below its warning level. Yellow (moderate): a value reached its warning level or the room has an open warning alert. Red (not recommended): a value reached its critical level or the room has an open critical alert. Grey (no data): the room has not reported in the last five minutes.':
      'El color compara la última lectura con los umbrales de confort del local. Verde (óptimo): todos los valores están por debajo de su nivel de advertencia. Amarillo (moderado): un valor alcanzó su nivel de advertencia o la sala tiene una alerta de advertencia abierta. Rojo (no recomendado): un valor alcanzó su nivel crítico o la sala tiene una alerta crítica abierta. Gris (sin datos): la sala no ha enviado datos en los últimos cinco minutos.',
  'The current password is not correct.':
      'La contraseña actual no es correcta.',
  'The device detects presence with a motion sensor and a distance sensor. A room counts as occupied when presence was detected during most of the minute; the number of people shown is the capacity configured for that room.':
      'El dispositivo detecta presencia con un sensor de movimiento y un sensor de distancia. Una sala se considera ocupada cuando se detectó presencia durante la mayor parte del minuto; el número de personas que se muestra es la capacidad configurada para esa sala.',
  'The email is your sign-in and cannot be changed.':
      'El correo es tu usuario de acceso y no se puede cambiar.',
  'The passwords do not match.': 'Las contraseñas no coinciden.',
  'The room disappears from the site together with its devices. Its history of readings, alerts and reports is kept, and you can register the devices again in another room with the same code.':
      'La sala desaparece de la sede junto con sus dispositivos. Se conserva su historial de lecturas, alertas y reportes, y puedes registrar los dispositivos otra vez en otra sala con el mismo código.',
  'This coworking has no rooms yet. Choose another site at the top.':
      'Este coworking aún no tiene salas. Elige otro local arriba.',
  'This site has no rooms yet.': 'Esta sede aún no tiene salas.',
  'Use "Report discomfort", choose the room and describe what bothers you. The site team receives your report and can follow it up.':
      'Usa "Reportar incomodidad", elige la sala y describe qué te molesta. El equipo del local recibe tu reporte y puede darle seguimiento.',
  'Use at least 8 characters.': 'Usa al menos 8 caracteres.',
  'Use the code the device reports (DEVICE_ID in the firmware or --device in the USB bridge). Its readings will go to the room you choose.':
      'Usa el código que envía el dispositivo (DEVICE_ID en el firmware o --device en el puente USB). Sus lecturas irán a la sala que elijas.',
  'What does the color of each room mean?':
      '¿Qué significa el color de cada sala?',
  'When does an alert open and close?':
      '¿Cuándo se abre y se cierra una alerta?',
  'This is your room now. The administrators of its coworking can see you as a member.':
      'Ahora esta es tu sala. Los administradores de su coworking pueden verte como miembro.',
  'You left this room.': 'Saliste de esta sala.',
  'This is my room': 'Esta es mi sala',
  'Your room': 'Tu sala',
  'Your room · Leave': 'Tu sala · Salir',
  'Enter the room name.': 'Escribe el nombre de la sala.',
  'room deleted.': 'sala eliminada.',
  'People when occupied': 'Personas cuando está ocupada',
  'Help': 'Ayuda',
  'Each device measures every few seconds and the cloud keeps one record per minute. The app updates the list of rooms every 10 seconds, and a room detail shows a live sample every 5 seconds.':
      'Cada dispositivo mide cada pocos segundos y la nube guarda un registro por minuto. La app actualiza la lista de salas cada 10 segundos y el detalle de una sala muestra una muestra en vivo cada 5 segundos.',
  'Open a room and press "This is my room". You can have one room at a time, and the administrators of its coworking will see you in their member list.':
      'Abre una sala y pulsa "Esta es mi sala". Puedes tener una sala a la vez, y los administradores de su coworking te verán en su lista de miembros.',
  'Yes. Choose the language in Profile (or in More if you are an administrator). Your choice is kept on this device.':
      'Sí. Elige el idioma en Perfil (o en Más si eres administrador). Tu elección se guarda en este dispositivo.',
  'Go to More → Sites & rooms, press "Add room", choose the site and write its name. You can also set how many people use it when it is occupied. Rooms that a device reports for the first time are added automatically.':
      'Ve a Más → Locales y salas, pulsa "Agregar sala", elige el local y escribe su nombre. También puedes indicar cuántas personas la usan cuando está ocupada. Las salas que un dispositivo reporta por primera vez se agregan automáticamente.',
  'Open More → Thresholds, edit the warning and critical values and press "Save thresholds". The local edge node downloads the new values, so alerts keep working even without internet.':
      'Abre Más → Umbrales, edita los valores de advertencia y crítico y pulsa "Guardar umbrales". El nodo Edge local descarga los nuevos valores, así que las alertas siguen funcionando incluso sin internet.',
  'Check that the device is powered and connected, and that the local edge node is running. In More → Diagnostics you can see the last connection of each edge node and how many minutes are pending upload.':
      'Revisa que el dispositivo tenga energía y esté conectado, y que el nodo Edge local esté funcionando. En Más → Diagnóstico puedes ver la última conexión de cada nodo Edge y cuántos minutos faltan por subir.',
  'In More → Edge credentials, create a key for the node, choose its site and copy the key into its configuration. The key is shown only once.':
      'En Más → Credenciales del Edge, crea una clave para el nodo, elige su local y copia la clave en su configuración. La clave se muestra una sola vez.',
  'Each person creates an account from the sign-up screen and presses "This is my room" in one of your rooms. You can see them in Members and deactivate or reactivate their accounts there.':
      'Cada persona crea su cuenta desde la pantalla de registro y pulsa "Esta es mi sala" en una de tus salas. Puedes verlas en Miembros y desactivar o reactivar sus cuentas desde allí.',
  // Formularios de sedes y salas.
  'Close': 'Cerrar',
  'people': 'personas',
  'Fewer people': 'Menos personas',
  'More people': 'Más personas',
  'Used to show how many people are in the room when it is occupied.':
      'Sirve para mostrar cuántas personas hay en la sala cuando está ocupada.',
  'Sites': 'Sedes',
  'You have no sites yet': 'Aún no tienes sedes',
  'Create your first site to register its rooms.':
      'Crea tu primera sede para registrar sus salas.',
  'Add a room or connect a device: rooms that a device reports for the first time are created automatically.':
      'Agrega una sala o conecta un dispositivo: las salas que un dispositivo reporta por primera vez se crean solas.',
  'Create site': 'Crear sede',
  'A site is one of the locations of your coworking.':
      'Una sede es uno de los locales de tu coworking.',
  'Site name': 'Nombre de la sede',
  'e.g. ZenRoom Miraflores': 'p. ej. ZenRoom Miraflores',
  'Site code': 'Código de la sede',
  'e.g. zenroom-miraflores': 'p. ej. zenroom-miraflores',
  'The edge node uses this code to send the readings of this site.':
      'El nodo Edge usa este código para enviar las lecturas de esta sede.',
  'Address (optional)': 'Dirección (opcional)',
  'e.g. Av. Larco 123, Miraflores': 'p. ej. Av. Larco 123, Miraflores',
  'Enter the site name.': 'Escribe el nombre de la sede.',
  'Enter the site code.': 'Escribe el código de la sede.',
  'Use lowercase letters, numbers and hyphens only.':
      'Usa solo minúsculas, números y guiones.',
  'Rooms get the comfort thresholds of their site.':
      'Las salas usan los umbrales de confort de su sede.',
  'Save changes': 'Guardar cambios',
  'Create room': 'Crear sala',
  'e.g. Focus room 2': 'p. ej. Sala de enfoque 2',
  // Errores de inicio de sesión y registro.
  'Enter your email.': 'Escribe tu correo.',
  'Enter a valid email, for example name@mail.com.':
      'Escribe un correo válido, por ejemplo nombre@correo.com.',
  'Enter your password.': 'Escribe tu contraseña.',
  'Enter your first name.': 'Escribe tu nombre.',
  'Enter your last name.': 'Escribe tu apellido.',
  'An account with this email already exists.':
      'Ya existe una cuenta con este correo.',
  // Registro de administradores.
  'You are creating an administrator account. You will register your coworking space and rooms after signing in.':
      'Estás creando una cuenta de administrador. Registrarás tu coworking y sus salas después de iniciar sesión.',
  'You are creating a member account.': 'Estás creando una cuenta de miembro.',
  // Buscador de coworkings.
  'Choose a coworking': 'Elige un coworking',
  'Choose a site': 'Elige una sede',
  'coworkings': 'coworkings',
  'sites': 'sedes',
  'Search by name or address': 'Busca por nombre o dirección',
  'Clear search': 'Borrar búsqueda',
  'No coworking matches your search.':
      'Ningún coworking coincide con tu búsqueda.',
  'No site matches your search.': 'Ninguna sede coincide con tu búsqueda.',
  'Your coworkings': 'Tus coworkings',
  'All coworkings': 'Todos los coworkings',
  '1 room': '1 sala',
  'rooms': 'salas',
  'High humidity': 'Humedad alta',
  'Edge devices download new values so alerts continue working without internet. Temperature, humidity and noise also set the traffic light and the buzzer of the device in each room.':
      'Los dispositivos Edge descargan los nuevos valores para que las alertas sigan funcionando sin internet. La temperatura, la humedad y el ruido también fijan el semáforo y el buzzer del dispositivo de cada sala.',
};
