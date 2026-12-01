import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/config/app_config.dart';
import '../../core/network/cloud_client.dart';
import '../../core/l10n/zenroom_i18n.dart';
import '../../core/theme/zenroom_theme.dart';
import '../../features/alerting/domain/threshold.dart' as alerting;
import '../../features/monitoring/domain/discomfort_report.dart';
import '../../features/monitoring/domain/monitoring_repository.dart';
import '../../features/monitoring/domain/room.dart';
import '../app_controller.dart';
import '../widgets/zen_form_sheet.dart';
import '../widgets/zen_widgets.dart';
import 'home_shell.dart';

class AdminFeatureScreen extends StatelessWidget {
  const AdminFeatureScreen({
    super.key,
    required this.controller,
    required this.title,
  });
  final AppController controller;
  final String title;
  @override
  Widget build(BuildContext context) {
    final content = switch (title) {
      'Sites & rooms' => SitesRoomsContent(controller: controller),
      'Thresholds' => ThresholdsContent(controller: controller),
      'Edge credentials' => CredentialsContent(controller: controller),
      'Insights' => InsightsContent(controller: controller),
      'Reports' => ReportsContent(controller: controller),
      'Devices' => DevicesContent(controller: controller),
      'Diagnostics' => DiagnosticsContent(controller: controller),
      'Members' => MembersContent(controller: controller),
      _ => const SizedBox.shrink(),
    };
    return Scaffold(
      bottomNavigationBar: ZenBottomNav(controller: controller),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: ListView(
              children: [
                ScreenHeader(title: title, back: () => Navigator.pop(context)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: content,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SitesRoomsContent extends StatefulWidget {
  const SitesRoomsContent({super.key, required this.controller});
  final AppController controller;
  @override
  State<SitesRoomsContent> createState() => _SitesRoomsContentState();
}

/// Personas cuando la sala está ocupada: vacío equivale a 1; fuera de 1-500 es inválido.
int? parseCapacity(String text) {
  final value = text.trim();
  if (value.isEmpty) return 1;
  final number = int.tryParse(value);
  if (number == null || number < 1 || number > 500) return null;
  return number;
}

/// Código de local a partir del nombre: minúsculas, números y guiones.
String siteCodeFrom(String name) {
  const accents = {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
    'ñ': 'n',
  };
  final plain = name.toLowerCase().split('').map((c) => accents[c] ?? c).join();
  return plain
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
}

class _SitesRoomsContentState extends State<SitesRoomsContent> {
  /// Se reconstruye con el controlador: al crear un local o una sala la lista
  /// se actualiza sin volver a abrir la pantalla.
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) => _content(context),
  );

  Widget _content(BuildContext context) {
    final c = widget.controller;
    final site = c.selectedSite;
    final rooms = c.visibleRooms;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const LText(
          'Register your sites and rooms',
          style: TextStyle(color: ZenColors.muted),
        ),
        const SizedBox(height: 16),
        if (c.sites.isEmpty)
          _EmptyState(
            icon: 'site',
            title: 'You have no sites yet',
            message: 'Create your first site to register its rooms.',
            actionLabel: 'Add site',
            onAction: () => _addSite(context),
          )
        else ...[
          const FormLabel('Sites'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ...c.sites.map(
                (item) => ChoiceChip(
                  avatar: ZenIcon(
                    'site',
                    size: 16,
                    color: item.id == site?.id
                        ? ZenColors.blue
                        : ZenColors.muted,
                  ),
                  showCheckmark: false,
                  label: LText(item.name),
                  selected: item.id == site?.id,
                  onSelected: (_) => c.selectSite(item),
                  selectedColor: ZenColors.paleBlue,
                  backgroundColor: Colors.white,
                  side: BorderSide(
                    color: item.id == site?.id
                        ? ZenColors.blue
                        : ZenColors.border,
                  ),
                  shape: const StadiumBorder(),
                  labelStyle: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: ZenColors.navy,
                  ),
                ),
              ),
              ActionChip(
                key: const ValueKey('add-site'),
                avatar: const Icon(Icons.add, size: 18, color: ZenColors.blue),
                label: const LText('Add site'),
                onPressed: () => _addSite(context),
                backgroundColor: Colors.white,
                side: const BorderSide(color: ZenColors.border),
                shape: const StadiumBorder(),
                labelStyle: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: ZenColors.blue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${tr(context, 'Rooms')} · ${site?.name ?? ''}',
                  style: Theme.of(context).textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${rooms.length}',
                style: const TextStyle(
                  color: ZenColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (rooms.isEmpty)
            _EmptyState(
              icon: 'rooms',
              title: 'This site has no rooms yet.',
              message:
                  'Add a room or connect a device: rooms that a device reports for the first time are created automatically.',
              actionLabel: 'Add room',
              onAction: () => _addRoom(context),
            )
          else ...[
            ...rooms.map(
              (room) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _RoomTile(
                  room: room,
                  onTap: () => _editRoom(context, room),
                ),
              ),
            ),
            const SizedBox(height: 4),
            ElevatedButton.icon(
              key: const ValueKey('add-room'),
              onPressed: () => _addRoom(context),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
              ),
              icon: const Icon(Icons.add, size: 19),
              label: const LText('Add room'),
            ),
          ],
        ],
      ],
    );
  }

  Future<void> _addSite(BuildContext context) async {
    final created = await showZenFormSheet<Site>(
      context: context,
      builder: (_) => _SiteFormSheet(controller: widget.controller),
    );
    if (created != null && context.mounted) {
      showNotice(context, 'Site created.');
    }
  }

  Future<void> _addRoom(BuildContext context) async {
    if (widget.controller.sites.isEmpty) return;
    final created = await showZenFormSheet<Room>(
      context: context,
      builder: (_) => _RoomFormSheet(controller: widget.controller),
    );
    if (created != null && context.mounted) {
      showNotice(context, 'Room created.');
    }
  }

  Future<void> _editRoom(BuildContext context, Room room) async {
    final result = await showZenFormSheet<String>(
      context: context,
      builder: (_) => _RoomFormSheet(controller: widget.controller, room: room),
    );
    if (!context.mounted) return;
    if (result == 'saved') showNotice(context, 'People saved.');
    if (result == 'delete') await _confirmDelete(context, room);
  }

  Future<void> _confirmDelete(BuildContext context, Room room) async {
    final confirmed = await showZenConfirm(
      context,
      title: ZenroomI18n.languageOf(context) == AppLanguage.spanish
          ? '¿Eliminar ${room.name}?'
          : 'Delete ${room.name}?',
      message:
          'The room disappears from the site together with its devices. Its history of readings, alerts and reports is kept, and you can register the devices again in another room with the same code.',
      note:
          'If a device keeps sending data with this room code, the room will be created again automatically.',
      confirmLabel: 'Delete room',
    );
    if (!confirmed || !context.mounted) return;
    try {
      await widget.controller.deleteRoom(room.id);
      if (context.mounted) {
        showNotice(context, '${room.name}: ${tr(context, 'room deleted.')}');
      }
    } catch (_) {
      if (context.mounted) showNotice(context, 'Could not delete the room');
    }
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });
  final String icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => ZenCard(
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
    child: Column(
      children: [
        ZenIconBadge(icon: icon, size: 56),
        const SizedBox(height: 12),
        LText(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        LText(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: ZenColors.muted, height: 1.35),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          key: ValueKey('empty-$actionLabel'),
          onPressed: onAction,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size.fromHeight(44),
          ),
          icon: const Icon(Icons.add, size: 19),
          label: LText(actionLabel),
        ),
      ],
    ),
  );
}

class _RoomTile extends StatelessWidget {
  const _RoomTile({required this.room, required this.onTap});
  final Room room;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final people = room.capacity ?? 1;
    return ZenCard(
      key: ValueKey('room-tile-${room.id}'),
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
      child: Row(
        children: [
          const ZenIconBadge(icon: 'rooms', size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LText(
                  room.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: ZenColors.background,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        room.code,
                        style: const TextStyle(
                          fontSize: 11,
                          color: ZenColors.muted,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const ZenIcon(
                          'presence',
                          size: 14,
                          color: ZenColors.muted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          people == 1
                              ? tr(context, '1 person')
                              : '$people ${tr(context, 'people')}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: ZenColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            key: ValueKey('edit-room-${room.id}'),
            tooltip: tr(context, 'Edit room'),
            onPressed: onTap,
            icon: const Icon(Icons.edit_outlined, color: ZenColors.blue),
          ),
        ],
      ),
    );
  }
}

/// Añadir sede: el código se propone a partir del nombre mientras no se edite.
class _SiteFormSheet extends StatefulWidget {
  const _SiteFormSheet({required this.controller});
  final AppController controller;
  @override
  State<_SiteFormSheet> createState() => _SiteFormSheetState();
}

class _SiteFormSheetState extends State<_SiteFormSheet> {
  final name = TextEditingController(),
      code = TextEditingController(),
      address = TextEditingController();
  bool codeEdited = false, tried = false, busy = false;
  String? serverError;

  @override
  void dispose() {
    for (final field in [name, code, address]) {
      field.dispose();
    }
    super.dispose();
  }

  String? get nameError =>
      tried && name.text.trim().isEmpty ? 'Enter the site name.' : null;
  String? get codeError {
    if (!tried) return null;
    final value = code.text.trim();
    if (value.isEmpty) return 'Enter the site code.';
    if (!RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$').hasMatch(value)) {
      return 'Use lowercase letters, numbers and hyphens only.';
    }
    return null;
  }

  Future<void> _save() async {
    setState(() {
      tried = true;
      serverError = null;
    });
    if (nameError != null || codeError != null) return;
    setState(() => busy = true);
    final c = widget.controller;
    try {
      final created = await c.monitoring.createSite(c.token, {
        'code': code.text.trim(),
        'name': name.text.trim(),
        'address': address.text.trim(),
        'timezone': 'America/Lima',
      });
      await c.refresh();
      final site = c.sites.where((item) => item.id == created.id);
      if (site.isNotEmpty) c.selectSite(site.first);
      if (mounted) Navigator.pop(context, created);
    } on CloudException catch (error) {
      if (mounted) setState(() => serverError = error.message);
    } catch (error) {
      if (mounted) setState(() => serverError = error.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ZenFormSheet(
    icon: 'site',
    title: 'Add site',
    subtitle: 'A site is one of the locations of your coworking.',
    primaryLabel: 'Create site',
    primaryIcon: Icons.add_location_alt_outlined,
    busy: busy,
    onPrimary: _save,
    children: [
      ZenTextField(
        key: const ValueKey('site-name'),
        label: 'Site name',
        controller: name,
        hint: 'e.g. ZenRoom Miraflores',
        icon: Icons.storefront_outlined,
        maxLength: 120,
        autofocus: true,
        error: nameError,
        onChanged: (value) => setState(() {
          if (!codeEdited) code.text = siteCodeFrom(value);
        }),
      ),
      ZenTextField(
        key: const ValueKey('site-code'),
        label: 'Site code',
        controller: code,
        hint: 'e.g. zenroom-miraflores',
        icon: Icons.tag,
        maxLength: 64,
        error: codeError,
        helper:
            'The edge node uses this code to send the readings of this site.',
        onChanged: (_) => setState(() => codeEdited = true),
      ),
      ZenTextField(
        key: const ValueKey('site-address'),
        label: 'Address (optional)',
        controller: address,
        hint: 'e.g. Av. Larco 123, Miraflores',
        icon: Icons.place_outlined,
        maxLength: 200,
        textInputAction: TextInputAction.done,
      ),
      if (serverError != null) _FormError(serverError!),
    ],
  );
}

/// Añadir sala (sin [room]) o editar sus personas (con [room]).
class _RoomFormSheet extends StatefulWidget {
  const _RoomFormSheet({required this.controller, this.room});
  final AppController controller;
  final Room? room;
  @override
  State<_RoomFormSheet> createState() => _RoomFormSheetState();
}

class _RoomFormSheetState extends State<_RoomFormSheet> {
  final name = TextEditingController();
  late int people = widget.room?.capacity ?? 1;
  late String siteId =
      widget.room?.siteId ??
      widget.controller.selectedSite?.id ??
      widget.controller.sites.first.id;
  bool tried = false, busy = false;
  String? serverError;

  bool get editing => widget.room != null;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      tried = true;
      serverError = null;
    });
    if (!editing && name.text.trim().isEmpty) return;
    setState(() => busy = true);
    final c = widget.controller;
    try {
      if (editing) {
        await c.updateRoomCapacity(widget.room!.id, people);
        if (mounted) Navigator.pop(context, 'saved');
      } else {
        final room = await c.createRoom(
          siteId: siteId,
          name: name.text.trim(),
          capacity: people,
        );
        final site = c.sites.where((item) => item.id == room.siteId);
        if (site.isNotEmpty) c.selectSite(site.first);
        if (mounted) Navigator.pop(context, room);
      }
    } on CloudException catch (error) {
      if (mounted) {
        setState(
          () => serverError = error.code == 'MONITORING_ROOM_NAME_DUPLICATED'
              ? 'A room with this name already exists in this site.'
              : error.message,
        );
      }
    } catch (error) {
      if (mounted) setState(() => serverError = error.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final room = widget.room;
    return ZenFormSheet(
      icon: 'rooms',
      title: editing ? room!.name : 'Add room',
      subtitle: editing
          ? '${tr(context, 'Code')}: ${room!.code}'
          : 'Rooms get the comfort thresholds of their site.',
      primaryLabel: editing ? 'Save changes' : 'Create room',
      primaryIcon: editing ? Icons.check : Icons.add,
      busy: busy,
      onPrimary: _save,
      footer: editing
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Divider(height: 24),
                OutlinedButton.icon(
                  key: const ValueKey('delete-room'),
                  onPressed: busy
                      ? null
                      : () => Navigator.pop(context, 'delete'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ZenColors.red,
                    side: const BorderSide(
                      color: ZenColors.paleRed,
                      width: 1.5,
                    ),
                    minimumSize: const Size.fromHeight(46),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.delete_outline, size: 19),
                  label: const LText('Delete room'),
                ),
              ],
            )
          : null,
      children: [
        if (!editing) ...[
          const FormLabel('Site'),
          DropdownButtonFormField<String>(
            key: const ValueKey('room-site'),
            initialValue: siteId,
            isExpanded: true,
            borderRadius: BorderRadius.circular(12),
            dropdownColor: Colors.white,
            decoration: const InputDecoration(
              prefixIcon: Icon(
                Icons.place_outlined,
                size: 20,
                color: ZenColors.muted,
              ),
            ),
            items: c.sites
                .map(
                  (site) => DropdownMenuItem(
                    value: site.id,
                    child: LText(site.name, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: busy
                ? null
                : (value) => setState(() => siteId = value ?? siteId),
          ),
          const SizedBox(height: 16),
          ZenTextField(
            key: const ValueKey('new-room-name'),
            label: 'Room name',
            controller: name,
            hint: 'e.g. Focus room 2',
            icon: Icons.meeting_room_outlined,
            maxLength: 120,
            autofocus: true,
            textInputAction: TextInputAction.done,
            error: tried && name.text.trim().isEmpty
                ? 'Enter the room name.'
                : null,
            onChanged: (_) => setState(() {}),
          ),
        ],
        PeopleStepper(
          value: people,
          onChanged: (value) => setState(() => people = value),
        ),
        if (serverError != null) ...[
          const SizedBox(height: 12),
          _FormError(serverError!),
        ],
      ],
    );
  }
}

class _FormError extends StatelessWidget {
  const _FormError(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: ZenColors.paleRed,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.error_outline, size: 18, color: ZenColors.red),
        const SizedBox(width: 8),
        Expanded(
          child: LText(
            message,
            style: const TextStyle(color: ZenColors.red, fontSize: 13),
          ),
        ),
      ],
    ),
  );
}

class ThresholdsContent extends StatefulWidget {
  const ThresholdsContent({super.key, required this.controller});
  final AppController controller;
  @override
  State<ThresholdsContent> createState() => _ThresholdsContentState();
}

/// Umbrales del local: sin pestañas por tipo. Todas las salas usan el tipo
/// interno del local, que se crea si aún no existe.
class _ThresholdsContentState extends State<ThresholdsContent> {
  late Future<RoomType?> type;
  @override
  void initState() {
    super.initState();
    final site = widget.controller.selectedSite;
    type = site == null
        ? Future.value(null)
        : ensureDefaultRoomType(
            widget.controller.monitoring,
            widget.controller.token,
            site.id,
          );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const LText(
        'An alert opens when a value stays above its level for the sustained time.',
        style: TextStyle(color: ZenColors.muted),
      ),
      const SizedBox(height: 14),
      FutureBuilder<RoomType?>(
        future: type,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ZenCard(child: LText(snapshot.error.toString()));
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.data == null) {
            return const ZenCard(
              child: LText('Create a site before saving thresholds.'),
            );
          }
          return ThresholdEditor(
            controller: widget.controller,
            type: snapshot.data!,
          );
        },
      ),
    ],
  );
}

class ThresholdEditor extends StatefulWidget {
  const ThresholdEditor({
    super.key,
    required this.controller,
    required this.type,
  });
  final AppController controller;
  final RoomType type;
  @override
  State<ThresholdEditor> createState() => _ThresholdEditorState();
}

class _ThresholdEditorState extends State<ThresholdEditor> {
  final rows = <String, List<TextEditingController>>{};
  bool busy = false;
  @override
  void initState() {
    super.initState();
    final defaults = {
      'laeq': [50, 60, 5],
      'l10': [55, 65, 5],
      'ppd': [10, 20, 10],
      // Temperatura y humedad tambien llegan al dispositivo: su semaforo y su
      // buzzer usan la advertencia (amarillo) y el critico (rojo).
      'temp_c': [26, 28, 5],
      'rh_pct': [60, 70, 10],
    };
    for (final entry in defaults.entries) {
      rows[entry.key] = entry.value
          .map((v) => TextEditingController(text: '$v'))
          .toList();
    }
    if (!AppConfig.demoMode) _load();
  }

  Future<void> _load() async {
    try {
      final values = await widget.controller.thresholds.list(
        widget.controller.token,
        widget.type.id,
      );
      for (final item in values) {
        final cells = rows[item.metric];
        if (cells == null) continue;
        cells[0].text = '${item.warnValue}';
        cells[1].text = '${item.criticalValue}';
        cells[2].text = '${item.sustainedMinutes}';
      }
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) showNotice(context, error.toString());
    }
  }

  @override
  void dispose() {
    for (final cells in rows.values) {
      for (final cell in cells) {
        cell.dispose();
      }
    }
    super.dispose();
  }

  Future<void> _save() async {
    final values = <alerting.Threshold>[];
    for (final entry in rows.entries) {
      final warn = double.tryParse(entry.value[0].text);
      final critical = double.tryParse(entry.value[1].text);
      final duration = int.tryParse(entry.value[2].text);
      if (warn == null ||
          critical == null ||
          duration == null ||
          warn >= critical ||
          duration <= 0) {
        showNotice(
          context,
          'Warning must be below critical and duration must be positive.',
        );
        return;
      }
      values.add(
        alerting.Threshold(
          metric: entry.key,
          warnValue: warn,
          criticalValue: critical,
          sustainedMinutes: duration,
        ),
      );
    }
    setState(() => busy = true);
    try {
      if (!AppConfig.demoMode) {
        for (final value in values) {
          await widget.controller.thresholds.save(
            widget.controller.token,
            widget.type.id,
            value,
          );
        }
      }
      if (mounted)
        showNotice(
          context,
          AppConfig.demoMode
              ? 'Demo thresholds updated for this screen.'
              : 'Thresholds saved.',
        );
    } catch (error) {
      if (mounted) showNotice(context, error.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ...rows.entries.map(
        (entry) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ZenCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ZenSectionTitle(switch (entry.key) {
                  'laeq' => 'Noise (LAeq)',
                  'l10' => 'Peaks (L10)',
                  'temp_c' => 'Temperature',
                  'rh_pct' => 'Humidity',
                  _ => 'Discomfort (PPD)',
                }),
                _pair('Unit', switch (entry.key) {
                  'laeq' || 'l10' => 'dB(A)',
                  'temp_c' => '°C',
                  _ => '%',
                }),
                _number('Warning', entry.value[0]),
                _number('Critical', entry.value[1]),
                _number('Sustained (min)', entry.value[2]),
              ],
            ),
          ),
        ),
      ),
      ElevatedButton(
        onPressed: busy ? null : _save,
        child: LText(busy ? 'Saving…' : 'Save thresholds'),
      ),
      const SizedBox(height: 14),
      const ZenCard(
        child: LText(
          'Edge devices download new values so alerts continue working without internet. Temperature, humidity and noise also set the traffic light and the buzzer of the device in each room.',
          style: TextStyle(color: ZenColors.muted),
        ),
      ),
    ],
  );
  Widget _number(String label, TextEditingController controller) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        Expanded(
          child: LText(
            label,
            style: const TextStyle(fontSize: 12, color: ZenColors.muted),
          ),
        ),
        SizedBox(
          width: 70,
          child: TextField(
            controller: controller,
            textAlign: TextAlign.right,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(isDense: true),
          ),
        ),
      ],
    ),
  );
}

Widget _pair(String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      LText(
        label,
        style: const TextStyle(fontSize: 12, color: ZenColors.muted),
      ),
      Flexible(
        child: LText(
          value,
          textAlign: TextAlign.right,
          style: const TextStyle(
            fontSize: 12,
            color: ZenColors.navy,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  ),
);

class CredentialsContent extends StatefulWidget {
  const CredentialsContent({super.key, required this.controller});
  final AppController controller;
  @override
  State<CredentialsContent> createState() => _CredentialsContentState();
}

class _CredentialsContentState extends State<CredentialsContent> {
  final code = TextEditingController();
  bool busy = false;

  /// Local al que queda atada la nueva credencial.
  String? siteId;

  /// Cambia al crear una clave para que la lista se vuelva a cargar.
  int created = 0;
  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (code.text.trim().isEmpty) {
      showNotice(context, 'Enter a node name.');
      return;
    }
    final sites = widget.controller.sites;
    if (sites.isEmpty) {
      showNotice(context, 'Create a site first');
      return;
    }
    final site = sites.firstWhere(
      (item) => item.id == (siteId ?? widget.controller.selectedSite?.id),
      orElse: () => sites.first,
    );
    setState(() => busy = true);
    try {
      final key = AppConfig.demoMode
          ? 'demo-edge-key-${DateTime.now().millisecondsSinceEpoch}'
          : await widget.controller.identity.createEdgeCredential(
              widget.controller.token,
              code.text.trim(),
              site.code,
            );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const LText('Credential created'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const LText('Copy this key now. It is shown only once.'),
              const SizedBox(height: 12),
              SelectableText(key),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: key));
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              child: const LText('Copy key'),
            ),
          ],
        ),
      );
      code.clear();
      if (mounted) setState(() => created++);
    } catch (error) {
      if (mounted) showNotice(context, error.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const LText(
        'Keys that let the local edge node send room readings to the cloud.',
        style: TextStyle(color: ZenColors.muted),
      ),
      const SizedBox(height: 14),
      if (!AppConfig.demoMode)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: KeyedSubtree(
            key: ValueKey('credentials-$created'),
            child: _liveCredentials(widget.controller),
          ),
        ),
      if (AppConfig.demoMode) ...[
        ZenCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ZenSectionTitle('edge-miraflores-01'),
              _pair(
                'Site',
                widget.controller.selectedSite?.name ?? 'Miraflores Hub',
              ),
              _pair('Status', 'Active'),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () =>
                      showUnavailable(context, 'Revoke credential'),
                  child: const LText('Revoke'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
      ],
      ZenCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ZenSectionTitle('New credential'),
            const LText(
              'Create one key per edge node. It sends readings and alerts.',
              style: TextStyle(color: ZenColors.muted),
            ),
            const SizedBox(height: 14),
            const FormLabel('Node name'),
            TextField(
              controller: code,
              decoration: const InputDecoration(
                hintText: 'e.g. edge-miraflores-02',
              ),
            ),
            const SizedBox(height: 12),
            if (widget.controller.sites.isEmpty)
              const LText(
                'Create a site first',
                style: TextStyle(color: ZenColors.muted),
              )
            else ...[
              DropdownButtonFormField<String>(
                key: const ValueKey('credential-site'),
                initialValue:
                    siteId ??
                    widget.controller.selectedSite?.id ??
                    widget.controller.sites.first.id,
                decoration: InputDecoration(labelText: tr(context, 'Site')),
                items: widget.controller.sites
                    .map(
                      (site) => DropdownMenuItem(
                        value: site.id,
                        child: LText(site.name),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => siteId = value),
              ),
              const SizedBox(height: 6),
              const LText(
                'The Edge must use this site code',
                style: TextStyle(color: ZenColors.muted, fontSize: 12),
              ),
            ],
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: busy ? null : _create,
              icon: const Icon(Icons.shield_outlined, size: 18),
              label: LText(busy ? 'Generating…' : 'Generate key'),
            ),
          ],
        ),
      ),
    ],
  );
}

class InsightsContent extends StatefulWidget {
  const InsightsContent({super.key, required this.controller});
  final AppController controller;
  @override
  State<InsightsContent> createState() => _InsightsContentState();
}

class _InsightsContentState extends State<InsightsContent> {
  String? roomId;
  int days = 30;
  Future<Map<String, dynamic>>? future;
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final rooms = widget.controller.rooms;
    final id = roomId ?? (rooms.isEmpty ? null : rooms.first.id);
    if (id == null) return;
    if (AppConfig.demoMode) {
      future = Future.value({
        'sampleSize': 1240,
        'noiseVsOccupancy': {'coefficient': .71, 'reliable': true},
        'indoorVsOutdoor': {'coefficient': .62, 'reliable': true},
        'thermalDrift': {'slopePerHour': .42, 'reliable': true},
        'noiseAnomalies': ['2026-09-12T10:00:00Z'],
      });
    } else {
      future = widget.controller.insights.roomInsights(
        widget.controller.token,
        id,
        DateTime.now(),
        days,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final rooms = widget.controller.rooms;
    final selected = rooms.any((room) => room.id == roomId)
        ? roomId
        : rooms.isEmpty
        ? null
        : rooms.first.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const LText(
          'Trends by room and their relation with the weather outside.',
          style: TextStyle(color: ZenColors.muted),
        ),
        const SizedBox(height: 16),
        const FormLabel('Room'),
        DropdownButtonFormField<String>(
          initialValue: selected,
          items: rooms
              .map(
                (room) =>
                    DropdownMenuItem(value: room.id, child: LText(room.name)),
              )
              .toList(),
          onChanged: (value) => setState(() {
            roomId = value;
            _load();
          }),
        ),
        const SizedBox(height: 12),
        const FormLabel('Period'),
        DropdownButtonFormField<int>(
          initialValue: days,
          items: const [
            DropdownMenuItem(value: 7, child: LText('Last 7 days')),
            DropdownMenuItem(value: 30, child: LText('Last 30 days')),
          ],
          onChanged: (value) => setState(() {
            days = value ?? 30;
            _load();
          }),
        ),
        const SizedBox(height: 14),
        FutureBuilder<Map<String, dynamic>>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.hasError)
              return ZenCard(
                child: LText(
                  snapshot.error.toString(),
                  style: const TextStyle(color: ZenColors.muted),
                ),
              );
            if (!snapshot.hasData)
              return const Center(child: CircularProgressIndicator());
            final data = snapshot.data!;
            final noise = data['noiseVsOccupancy'] as Map?;
            final outdoor = data['indoorVsOutdoor'] as Map?;
            final drift = data['thermalDrift'] as Map?;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ZenCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const ZenSectionTitle('Correlation'),
                      _pair(
                        'Indoor vs outdoor (r)',
                        _format(outdoor?['coefficient']),
                      ),
                      _pair(
                        'Noise vs occupied time (r)',
                        _format(noise?['coefficient']),
                      ),
                      _pair('Samples', '${data['sampleSize'] ?? 0} min'),
                      const SizedBox(height: 7),
                      LText(
                        noise?['reliable'] == true
                            ? '● Enough data to be reliable'
                            : '○ Insufficient data',
                        style: const TextStyle(
                          fontSize: 11,
                          color: ZenColors.green,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ZenCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const ZenSectionTitle('Thermal drift'),
                      _pair(
                        'Change per hour',
                        '${_format(drift?['slopePerHour'])} °C',
                      ),
                      _pair(
                        'Reliable',
                        drift?['reliable'] == true ? 'Yes' : 'No',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ZenCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const ZenSectionTitle('Noise anomalies'),
                      LText(
                        '${(data['noiseAnomalies'] as List?)?.length ?? 0} minutes detected',
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  String _format(dynamic value) =>
      value is num ? value.toStringAsFixed(2) : '—';
}

class ReportsContent extends StatefulWidget {
  const ReportsContent({super.key, required this.controller});
  final AppController controller;
  @override
  State<ReportsContent> createState() => _ReportsContentState();
}

class _ReportsContentState extends State<ReportsContent> {
  String tab = 'Discomfort reports';
  String? roomId;
  bool onlyDiscrepancies = false;
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final rooms = widget.controller.rooms;
    final selected = rooms.any((room) => room.id == roomId)
        ? roomId
        : rooms.isEmpty
        ? null
        : rooms.first.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const LText(
          'Historical reports by room and discomfort reports sent by members.',
          style: TextStyle(color: ZenColors.muted),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final item in ['Discomfort reports', 'Historical reports'])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: LText(item),
                    selected: tab == item,
                    onSelected: (_) => setState(() => tab = item),
                    selectedColor: ZenColors.paleBlue,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (tab == 'Discomfort reports') ...[
          const ZenSectionTitle('Reports by room'),
          LiveList<DiscomfortSummary>(
            key: const ValueKey('discomfort-summary'),
            empty: 'No discomfort reports yet.',
            load: () =>
                widget.controller.discomfort.summary(widget.controller.token),
            itemBuilder: (context, item, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LText(
                  _reportRoomName(
                    widget.controller,
                    item.roomId,
                    item.roomCode,
                  ),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                _pair('Too noisy', '${item.noise}'),
                _pair('Too warm', '${item.warm}'),
                _pair('Too cold', '${item.cold}'),
                _pair('Total', '${item.total}'),
                _pair('Discrepancies', '${item.discrepancies}'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const ZenSectionTitle('Latest reports'),
          Align(
            alignment: Alignment.centerLeft,
            child: FilterChip(
              key: const ValueKey('discrepancy-filter'),
              label: const LText('Only discrepancies'),
              selected: onlyDiscrepancies,
              selectedColor: ZenColors.paleBlue,
              onSelected: (value) => setState(() => onlyDiscrepancies = value),
            ),
          ),
          LiveList<DiscomfortReport>(
            key: ValueKey('discomfort-reports-$onlyDiscrepancies'),
            empty: onlyDiscrepancies
                ? 'No reports with discrepancies.'
                : 'No discomfort reports yet.',
            load: () => widget.controller.discomfort.reports(
              widget.controller.token,
              discrepancyOnly: onlyDiscrepancies,
            ),
            itemBuilder: (context, report, _) => DiscomfortReportDetails(
              controller: widget.controller,
              report: report,
              showDiscrepancy: true,
            ),
          ),
        ] else
          ZenCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ZenSectionTitle('Generate historical report'),
                const LText(
                  'Reading history can be copied as CSV. PDF export is not available.',
                  style: TextStyle(color: ZenColors.muted),
                ),
                const SizedBox(height: 12),
                const FormLabel('Room'),
                DropdownButtonFormField<String>(
                  initialValue: selected,
                  items: rooms
                      .map(
                        (room) => DropdownMenuItem(
                          value: room.id,
                          child: LText(room.name),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => roomId = value),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: busy || selected == null
                      ? null
                      : () async {
                          setState(() => busy = true);
                          try {
                            final now = DateTime.now();
                            final readings = await widget.controller.monitoring
                                .readings(
                                  widget.controller.token,
                                  selected,
                                  now.subtract(const Duration(days: 30)),
                                  now,
                                );
                            final csv = StringBuffer(
                              'timestamp,noise_dba,temperature_c,humidity_pct,occupied_pct\n',
                            );
                            for (final item in readings) {
                              csv.writeln(
                                '${item.timestamp.toUtc().toIso8601String()},'
                                '${item.noise ?? ''},${item.temperature ?? ''},'
                                '${item.humidity ?? ''},${item.occupancy ?? ''}',
                              );
                            }
                            await Clipboard.setData(
                              ClipboardData(text: csv.toString()),
                            );
                            if (context.mounted)
                              showNotice(context, 'CSV copied to clipboard.');
                          } catch (error) {
                            if (context.mounted)
                              showNotice(context, error.toString());
                          } finally {
                            if (mounted) setState(() => busy = false);
                          }
                        },
                  icon: const Icon(Icons.copy, size: 17),
                  label: LText(busy ? 'Preparing…' : 'Copy CSV'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Lista cargada desde Cloud: carga, error y vacio resueltos en un solo sitio.
class LiveList<T> extends StatefulWidget {
  const LiveList({
    super.key,
    required this.load,
    required this.itemBuilder,
    this.empty = 'Nothing to show yet.',
  });
  final Future<List<T>> Function() load;
  final Widget Function(BuildContext context, T item, VoidCallback reload)
  itemBuilder;
  final String empty;
  @override
  State<LiveList<T>> createState() => _LiveListState<T>();
}

class _LiveListState<T> extends State<LiveList<T>> {
  late Future<List<T>> future = widget.load();
  void reload() => setState(() => future = widget.load());

  @override
  Widget build(BuildContext context) => FutureBuilder<List<T>>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return ZenCard(
          key: const ValueKey('live-list-error'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LText(
                snapshot.error.toString(),
                style: const TextStyle(color: ZenColors.muted),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: const ValueKey('live-list-retry'),
                  onPressed: reload,
                  child: const LText('Retry'),
                ),
              ),
            ],
          ),
        );
      }
      if (!snapshot.hasData) {
        return const Center(
          key: ValueKey('live-list-loading'),
          child: CircularProgressIndicator(),
        );
      }
      final items = snapshot.data!;
      if (items.isEmpty) {
        return ZenCard(
          key: const ValueKey('live-list-empty'),
          child: LText(
            widget.empty,
            style: const TextStyle(color: ZenColors.muted),
          ),
        );
      }
      return Column(
        key: const ValueKey('live-list-items'),
        children: [
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ZenCard(child: widget.itemBuilder(context, item, reload)),
            ),
        ],
      );
    },
  );
}

String _reportRoomName(AppController controller, String roomId, String code) {
  final match = controller.rooms.where((room) => room.id == roomId);
  if (match.isNotEmpty) return match.first.name;
  return code.isEmpty ? '—' : code;
}

String _readingText(BuildContext context, ReportReading? reading) {
  if (reading == null) return tr(context, 'No recent reading');
  final spanish = ZenroomI18n.languageOf(context) == AppLanguage.spanish;
  final occupied = (reading.occupancy ?? 0) >= 50;
  final parts = [
    if (reading.noise != null) '${reading.noise!.toStringAsFixed(1)} dB(A)',
    if (reading.temperature != null)
      '${reading.temperature!.toStringAsFixed(1)} °C',
    if (reading.humidity != null)
      '${reading.humidity!.toStringAsFixed(0)} % ${spanish ? 'HR' : 'RH'}',
    if (reading.occupancy != null)
      '${tr(context, occupied ? 'Occupied' : 'Occupancy')} '
          '${reading.occupancy!.toStringAsFixed(0)} %',
  ];
  return parts.isEmpty ? tr(context, 'No recent reading') : parts.join(' · ');
}

/// Tarjeta de un reporte: sala, motivo, comentario, hora y lectura del momento.
/// El administrador no ve quien lo envio (PLAN-02 §7, privacidad).
class DiscomfortReportDetails extends StatelessWidget {
  const DiscomfortReportDetails({
    super.key,
    required this.controller,
    required this.report,
    this.showDiscrepancy = false,
  });
  final AppController controller;
  final DiscomfortReport report;

  /// La marca de discrepancia solo se muestra al administrador.
  final bool showDiscrepancy;
  @override
  Widget build(BuildContext context) => Column(
    key: ValueKey('discomfort-report-${report.id}'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      LText(
        _reportRoomName(controller, report.roomId, report.roomCode),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      _pair('Reason', report.category.label),
      _pair('Sent', formatLocalDateTime(report.createdAt)),
      _pair('Reading at that moment', _readingText(context, report.reading)),
      if (showDiscrepancy && report.discrepancy) ...[
        const SizedBox(height: 6),
        Container(
          key: ValueKey('discrepancy-badge-${report.id}'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: ZenColors.paleAmber,
            borderRadius: BorderRadius.circular(8),
          ),
          child: LText(
            report.discrepancyReason == 'TEMPERATURE_WITHIN_RANGE'
                ? 'Discrepancy: the temperature was within the comfort range'
                : report.discrepancyReason == 'NOISE_WITHIN_RANGE'
                ? 'Discrepancy: the noise was within the threshold'
                : 'Discrepancy: the reading was within the threshold',
            style: const TextStyle(
              fontSize: 12,
              color: ZenColors.amber,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
      if (report.comment != null) ...[
        const SizedBox(height: 6),
        LText(report.comment!, style: const TextStyle(fontSize: 13)),
      ],
    ],
  );
}

String _when(dynamic value) => value == null
    ? 'Never reported'
    : value.toString().replaceFirst('T', ' ').split('.').first;

Widget _liveDevices(AppController controller) => LiveList(
  empty:
      'No device has reported yet. Devices appear when their first reading arrives.',
  load: () => controller.fleet.devices(controller.token),
  itemBuilder: (context, device, _) {
    final room = controller.rooms.where((r) => r.id == device['roomId']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LText(
          '${device['code']}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        _pair('Room', room.isEmpty ? '—' : room.first.name),
        _pair('Status', device['silent'] == true ? 'Offline' : 'Online'),
        _pair('Last seen', _when(device['lastSeen'])),
        _pair('Lost batches', '${device['lostBatches'] ?? 0}'),
      ],
    );
  },
);

Widget _liveEdges(AppController controller) => LiveList(
  empty: 'No Edge node has sent a heartbeat yet.',
  load: () => controller.fleet.edges(controller.token),
  itemBuilder: (context, edge, _) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      LText('${edge['code']}', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      _pair('Status', edge['status'] == 'online' ? 'Online' : 'Offline'),
      _pair('Version', '${edge['version'] ?? '—'}'),
      _pair('Last seen', _when(edge['lastSeen'])),
      _pair('Pending upload', '${edge['pendingUpload'] ?? 0}'),
      _pair('Rooms reported', '${edge['roomsReported'] ?? 0}'),
    ],
  ),
);

Widget _liveMembers(AppController controller) => LiveList(
  empty: 'No members yet.',
  load: () => controller.fleet.users(controller.token),
  itemBuilder: (context, user, reload) {
    final roles = (user['roles'] as List? ?? const [])
        .map((e) => '$e')
        .toList();
    final platform = roles.contains('PLATFORM_ADMIN');
    final admin = platform || roles.contains('ADMIN');
    final active = user['active'] == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LText(
          '${user['displayName']}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        _pair('Email', '${user['email']}'),
        _pair(
          'Role',
          platform
              ? 'Platform administrator'
              : admin
              ? 'Coworking administrator'
              : 'Member',
        ),
        _pair('Status', active ? 'Account active' : 'Account deactivated'),
        if (!admin)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () async {
                try {
                  await controller.fleet.setUserActive(
                    controller.token,
                    '${user['id']}',
                    !active,
                  );
                  reload();
                } catch (error) {
                  if (context.mounted) showNotice(context, error.toString());
                }
              },
              child: LText(active ? 'Deactivate' : 'Reactivate'),
            ),
          ),
      ],
    );
  },
);

Widget _liveCredentials(AppController controller) => LiveList(
  empty: 'No credentials yet.',
  load: () => controller.fleet.credentials(controller.token),
  itemBuilder: (context, item, reload) {
    final active = item['active'] == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LText(
          '${item['code']}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        _pair(
          'Site',
          item['siteCode'] == null
              ? 'Any site (previous key)'
              : '${item['siteCode']}',
        ),
        _pair('Permissions', (item['scopes'] as List? ?? const []).join(', ')),
        _pair('Status', active ? 'Credential active' : 'Credential revoked'),
        if (active)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () async {
                try {
                  await controller.fleet.revokeCredential(
                    controller.token,
                    '${item['id']}',
                  );
                  reload();
                } catch (error) {
                  if (context.mounted) showNotice(context, error.toString());
                }
              },
              child: const LText('Revoke'),
            ),
          ),
      ],
    );
  },
);

class DevicesContent extends StatelessWidget {
  const DevicesContent({super.key, required this.controller});
  final AppController controller;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const LText(
        'IoT devices of the site and their connection status.',
        style: TextStyle(color: ZenColors.muted),
      ),
      const SizedBox(height: 8),
      const LText(
        'Use the code the device reports (DEVICE_ID in the firmware or --device in the USB bridge). Its readings will go to the room you choose.',
        style: TextStyle(color: ZenColors.muted, fontSize: 12),
      ),
      const SizedBox(height: 14),
      if (!AppConfig.demoMode)
        _liveDevices(controller)
      else ...[
        Row(
          children: [
            Expanded(
              child: MetricTile(
                icon: 'devices',
                label: 'Registered',
                value: '${controller.rooms.length}',
                unit: 'devices',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: MetricTile(
                icon: 'overview',
                label: 'Online',
                value: '${controller.rooms.length}',
                unit: 'devices',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ...controller.rooms
            .take(3)
            .map(
              (room) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ZenCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LText(
                        'esp32-${room.code}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      _pair('Room', room.name),
                      _pair('Status', 'Online · demo'),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () =>
                              showUnavailable(context, 'Identify device'),
                          child: const LText('Identify'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
      if (AppConfig.demoMode) ...[
        const SizedBox(height: 14),
        ZenCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ZenSectionTitle('Register device'),
              const LText(
                'The firmware code must match the code configured in the device.',
                style: TextStyle(color: ZenColors.muted),
              ),
              const SizedBox(height: 12),
              const TextField(
                decoration: InputDecoration(hintText: 'e.g. esp32-sala-09'),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => showUnavailable(context, 'Register device'),
                child: const LText('Register device'),
              ),
            ],
          ),
        ),
      ],
    ],
  );
}

class DiagnosticsContent extends StatelessWidget {
  const DiagnosticsContent({super.key, required this.controller});
  final AppController controller;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const LText(
        'Connection and data quality of the local edge node.',
        style: TextStyle(color: ZenColors.muted),
      ),
      const SizedBox(height: 14),
      if (!AppConfig.demoMode)
        _liveEdges(controller)
      else
        ZenCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ZenSectionTitle('Edge status · demo'),
              _pair('Connection', 'Online'),
              _pair('Last upload', '1 min ago'),
              _pair('Pending readings', '0'),
              _pair('Lost batches', '0'),
            ],
          ),
        ),
    ],
  );
}

class MembersContent extends StatelessWidget {
  const MembersContent({super.key, required this.controller});
  final AppController controller;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const LText(
        'People of your coworking who can check rooms from the web or the mobile app.',
        style: TextStyle(color: ZenColors.muted),
      ),
      const SizedBox(height: 10),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: ZenColors.paleBlue,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const LText(
          'Members appear here when they press "Join this coworking" in one of your rooms.',
          style: TextStyle(fontSize: 12, color: ZenColors.navy),
        ),
      ),
      const SizedBox(height: 14),
      if (!AppConfig.demoMode)
        _liveMembers(controller)
      else
        ZenCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ZenSectionTitle('Camila Rivas'),
              _pair('Email', 'camila.rivas@mail.com'),
              _pair('Role', 'Member'),
              _pair('Status', 'Active'),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () =>
                      showUnavailable(context, 'Deactivate member'),
                  child: const LText('Deactivate'),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}
