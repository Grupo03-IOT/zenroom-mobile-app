import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/config/app_config.dart';
import '../core/l10n/language_preference.dart';
import '../core/l10n/zenroom_i18n.dart';
import '../core/network/cloud_client.dart';
import '../features/alerting/domain/alert.dart';
import '../features/alerting/domain/alert_repository.dart';
import '../features/alerting/domain/threshold.dart';
import '../features/alerting/infrastructure/cloud_alert_repository.dart';
import '../features/alerting/infrastructure/cloud_threshold_repository.dart';
import '../features/alerting/infrastructure/demo_alert_repository.dart';
import '../features/identity/domain/session.dart';
import '../features/identity/infrastructure/cloud_identity_repository.dart';
import '../features/insights/infrastructure/cloud_insights_repository.dart';
import '../features/monitoring/domain/discomfort_report.dart';
import '../features/monitoring/domain/monitoring_repository.dart';
import '../features/monitoring/domain/room.dart';
import '../features/monitoring/infrastructure/cloud_discomfort_repository.dart';
import '../features/monitoring/infrastructure/cloud_fleet_repository.dart';
import '../features/monitoring/infrastructure/cloud_monitoring_repository.dart';
import '../features/monitoring/infrastructure/demo_discomfort_repository.dart';
import '../features/monitoring/infrastructure/demo_monitoring_repository.dart';

class AppController extends ChangeNotifier {
  AppController({
    AlertRepository? alerts,
    DiscomfortRepository? discomfort,
    MonitoringRepository? monitoring,
    AppLanguage language = AppLanguage.english,
  }) : languageNotifier = ValueNotifier(language) {
    final client = CloudClient(onAccountDisabled: _onAccountDisabled);
    identity = CloudIdentityRepository(client);
    this.monitoring =
        monitoring ??
        (AppConfig.demoMode
            ? DemoMonitoringRepository()
            : CloudMonitoringRepository(client));
    thresholds = CloudThresholdRepository(client);
    insights = CloudInsightsRepository(client);
    fleet = CloudFleetRepository(client);
    this.alerts =
        alerts ??
        (AppConfig.demoMode
            ? DemoAlertRepository()
            : CloudAlertRepository(client));
    this.discomfort =
        discomfort ??
        (AppConfig.demoMode
            ? DemoDiscomfortRepository()
            : CloudDiscomfortRepository(client));
  }
  late final CloudIdentityRepository identity;
  late final MonitoringRepository monitoring;
  late final CloudThresholdRepository thresholds;
  late final CloudInsightsRepository insights;
  late final CloudFleetRepository fleet;
  late final AlertRepository alerts;
  late final DiscomfortRepository discomfort;

  Session? session;

  /// Aviso para la pantalla de acceso tras cerrar la sesion (cuenta desactivada).
  String? authNotice;

  void _onAccountDisabled() {
    if (session == null) return;
    authNotice = accountDisabledMessage;
    signOut();
  }

  List<Room> rooms = [];
  List<Site> sites = [];
  Site? selectedSite;
  bool loading = false;
  String? loadError;
  int tab = 0;

  /// Alertas en estado OPEN (solo administradores); null si no se pudo consultar.
  int? openAlerts;

  /// Reportes enviados por el miembro; null si no se pudo consultar.
  int? myReportCount;

  /// Coworking al que el miembro marcó su sala; se guarda en el dispositivo.
  String? myRoomId;
  bool membershipBusy = false;

  /// Coworkings con membresía en Cloud (la de la sala marcada); se usa para
  /// la lista de miembros del administrador y el buscador de coworkings.
  Set<String> joinedSites = {};

  /// Umbrales por tipo de sala (Cloud); los que definen el estado que
  /// coincide con el LED. Si no se pueden consultar, el dominio usa los de
  /// fábrica del dispositivo.
  Map<String, List<Threshold>> thresholdsByType = {};

  static const _myRoomKey = 'zenroom-my-room';
  final ValueNotifier<AppLanguage> languageNotifier;

  bool get signedIn => session != null && !session!.isExpired;
  bool get admin => session?.role == UserRole.admin;
  bool get platformAdmin => session?.platform == true;
  String get token => session?.token ?? '';
  List<Room> get visibleRooms {
    final site = selectedSite;
    if (site == null || !rooms.any((room) => room.siteId != null)) {
      return rooms;
    }
    return rooms.where((room) => room.siteId == site.id).toList();
  }

  Room? _roomOf(String? id) {
    for (final room in rooms) {
      if (room.id == id) return room;
    }
    return null;
  }

  /// Umbrales configurados de la sala; vacío si su tipo no se pudo consultar.
  List<Threshold> thresholdsOf(Room room) =>
      thresholdsByType[room.roomTypeId] ?? const [];

  /// Estado de la sala con sus umbrales: el mismo que muestra el LED.
  RoomStatus statusOf(Room room) =>
      roomStatus(room, thresholdsOf(room), DateTime.now());

  /// Motivo por el que la sala requiere atención, según sus umbrales.
  String? reasonOf(Room room) =>
      room.attentionReasonFor(thresholdsOf(room), DateTime.now());

  /// Banda ("En rango", "Cerca del límite", "Fuera de rango") de una métrica.
  RangeBand? bandOf(Room room, String metric) =>
      room.bandFor(metric, thresholdsOf(room));

  AppLanguage get language => languageNotifier.value;

  void setLanguage(AppLanguage value) {
    if (languageNotifier.value == value) return;
    languageNotifier.value = value;
    unawaited(saveLanguage(value));
    notifyListeners();
  }

  @override
  void dispose() {
    languageNotifier.dispose();
    super.dispose();
  }

  Future<void> signIn(
    String email,
    String password, {
    UserRole demoRole = UserRole.member,
  }) async {
    authNotice = null;
    if (AppConfig.demoMode) {
      session = Session(
        token: 'demo',
        email: email.isEmpty ? 'demo@sensework.test' : email,
        name: demoRole == UserRole.admin ? 'Sandra Admin' : 'Camila Rivas',
        role: demoRole,
        expiresAt: DateTime.now().add(const Duration(hours: 12)),
      );
    } else {
      session = await identity.signIn(email, password);
    }
    tab = 0;
    notifyListeners();
    await refresh();
  }

  Future<void> refresh() async {
    if (!signedIn) return;
    loading = true;
    loadError = null;
    notifyListeners();
    try {
      final loadedRooms = await monitoring.rooms(token);
      final loadedSites = await monitoring.sites(token);
      rooms = loadedRooms;
      sites = loadedSites;
      await _loadMyRoom();
      await _refreshCounters();
      await _refreshThresholds();
      if (sites.isEmpty) {
        selectedSite = null;
      } else {
        final selectedId = selectedSite?.id;
        // Sin una elección previa, el miembro empieza en el coworking de su
        // sala marcada; si no tiene, en uno al que se unió.
        final mySiteId = admin ? null : _roomOf(myRoomId)?.siteId;
        selectedSite = sites.firstWhere(
          (site) => site.id == selectedId,
          orElse: () {
            for (final site in sites) {
              if (site.id == mySiteId) return site;
            }
            for (final site in sites) {
              if (!admin && joinedSites.contains(site.id)) return site;
            }
            return sites.first;
          },
        );
      }
    } catch (error) {
      loadError = error.toString();
      if (error is CloudException && error.statusCode == 401) {
        if (error.code == accountDisabledCode) {
          authNotice = accountDisabledMessage;
        }
        signOut();
      }
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// Los contadores no bloquean la carga de salas si su endpoint falla.
  Future<void> _refreshCounters() async {
    if (admin) {
      try {
        openAlerts = (await alerts.alerts(
          token,
          status: AlertStatus.open,
        )).length;
      } catch (_) {
        openAlerts = null;
      }
    } else {
      try {
        myReportCount = (await discomfort.mine(token)).length;
      } catch (_) {
        myReportCount = null;
      }
      try {
        joinedSites = (await monitoring.joinedSites(token)).toSet();
      } catch (_) {
        // Sin la lista, el botón ofrece unirse.
      }
    }
  }

  /// Sala marcada por el miembro: una sola a la vez. Registra la membresía en
  /// Cloud para aparecer en la lista de miembros de ese coworking; al cambiar
  /// a un coworking distinto, sale del anterior.
  Future<void> setMyRoom(Room room) async {
    membershipBusy = true;
    notifyListeners();
    try {
      final previous = _roomOf(myRoomId);
      myRoomId = room.id;
      _saveMyRoom();
      final siteId = room.siteId;
      if (siteId != null && !joinedSites.contains(siteId)) {
        try {
          await monitoring.joinSite(token, siteId);
          joinedSites = {...joinedSites, siteId};
        } catch (_) {
          // Sin la membresía, la sala queda marcada en este dispositivo.
        }
      }
      final previousSiteId = previous?.siteId;
      if (previousSiteId != null &&
          previousSiteId != siteId &&
          joinedSites.contains(previousSiteId)) {
        try {
          await monitoring.leaveSite(token, previousSiteId);
          joinedSites = {...joinedSites}..remove(previousSiteId);
        } catch (_) {
          // Se reintenta la próxima vez que marque otra sala.
        }
      }
    } finally {
      membershipBusy = false;
      notifyListeners();
    }
  }

  /// Deja la sala marcada y su membresía en Cloud.
  Future<void> leaveMyRoom() async {
    membershipBusy = true;
    notifyListeners();
    try {
      final room = _roomOf(myRoomId);
      myRoomId = null;
      _saveMyRoom();
      final siteId = room?.siteId;
      if (siteId != null && joinedSites.contains(siteId)) {
        try {
          await monitoring.leaveSite(token, siteId);
          joinedSites = {...joinedSites}..remove(siteId);
        } catch (_) {
          // Se desincroniza solo hasta la próxima sesión.
        }
      }
    } finally {
      membershipBusy = false;
      notifyListeners();
    }
  }

  /// Umbrales por tipo de sala del coworking elegido; con Cloud caída, el
  /// dominio aplica los de fábrica del dispositivo.
  Future<void> _refreshThresholds() async {
    final site = selectedSite;
    if (site == null || AppConfig.demoMode) return;
    try {
      final types = await monitoring.roomTypes(token, site.id);
      final loaded = <String, List<Threshold>>{};
      for (final type in types) {
        try {
          loaded[type.id] = await thresholds.list(token, type.id);
        } catch (_) {
          loaded[type.id] = const [];
        }
      }
      thresholdsByType = loaded;
    } catch (_) {
      // Sin tipos no hay umbrales; roomStatus aplica los de fábrica.
    }
  }

  Future<void> _loadMyRoom() async {
    if (myRoomId != null) return;
    try {
      final preferences = await SharedPreferences.getInstance();
      myRoomId = preferences.getString(_myRoomKey);
    } catch (_) {
      // Sin almacenamiento, la sala marcada dura lo que dura la sesión.
    }
  }

  void _saveMyRoom() {
    unawaited(() async {
      try {
        final preferences = await SharedPreferences.getInstance();
        if (myRoomId == null) {
          await preferences.remove(_myRoomKey);
        } else {
          await preferences.setString(_myRoomKey, myRoomId!);
        }
      } catch (_) {
        // Sin almacenamiento no se persiste la elección.
      }
    }());
  }

  /// Crea una sala con el tipo interno del local, que define sus umbrales.
  Future<Room> createRoom({
    required String siteId,
    required String name,
    int? capacity,
  }) async {
    final type = await ensureDefaultRoomType(monitoring, token, siteId);
    final room = await monitoring.createRoom(
      token,
      siteId: siteId,
      name: name,
      roomTypeId: type.id,
      capacity: capacity,
    );
    await refresh();
    return room;
  }

  Future<void> updateRoomCapacity(String roomId, int capacity) async {
    final updated = await monitoring.updateRoomCapacity(
      token,
      roomId,
      capacity,
    );
    rooms = [
      for (final room in rooms)
        if (room.id == roomId)
          Room(
            id: updated.id,
            code: updated.code,
            name: updated.name,
            floor: updated.floor,
            siteId: updated.siteId,
            capacity: updated.capacity,
            classified: updated.classified,
            roomTypeId: updated.roomTypeId ?? room.roomTypeId,
            latest: updated.latest ?? room.latest,
          )
        else
          room,
    ];
    notifyListeners();
  }

  Future<void> deleteRoom(String roomId) async {
    await monitoring.deleteRoom(token, roomId);
    rooms = rooms.where((room) => room.id != roomId).toList();
    notifyListeners();
    await refresh();
  }

  Future<void> updateDisplayName(String name) async {
    final current = session;
    if (current == null) return;
    final saved = AppConfig.demoMode
        ? name
        : await identity.updateDisplayName(token, name);
    session = current.withName(saved);
    notifyListeners();
  }

  Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    if (AppConfig.demoMode) return;
    await identity.changePassword(token, currentPassword, newPassword);
  }

  Future<void> refreshAlertCount() async {
    await _refreshCounters();
    notifyListeners();
  }

  Future<Alert> acknowledgeAlert(String id, String correctiveAction) async {
    final alert = await alerts.acknowledge(token, id, correctiveAction);
    await refreshAlertCount();
    return alert;
  }

  Future<DiscomfortReport> fileReport({
    required String roomId,
    required DiscomfortCategory category,
    String? comment,
  }) async {
    final report = await discomfort.file(
      token,
      roomId: roomId,
      category: category,
      comment: comment,
    );
    myReportCount = (myReportCount ?? 0) + 1;
    notifyListeners();
    return report;
  }

  void selectSite(Site site) {
    selectedSite = site;
    notifyListeners();
  }

  void selectTab(int index) {
    tab = index;
    notifyListeners();
  }

  void signOut() {
    session = null;
    rooms = [];
    sites = [];
    selectedSite = null;
    openAlerts = null;
    myReportCount = null;
    joinedSites = {};
    tab = 0;
    notifyListeners();
  }
}
