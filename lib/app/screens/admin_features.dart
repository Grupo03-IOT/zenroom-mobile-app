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

class _SitesRoomsContentState extends State<SitesRoomsContent> {
  bool busy = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final rooms = c.visibleRooms;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const LText(
          'Register your sites and rooms',
          style: TextStyle(color: ZenColors.muted),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ...c.sites.map(
                (site) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: LText(site.name),
                    selected: c.selectedSite?.id == site.id,
                    onSelected: (_) => setState(() => c.selectSite(site)),
                    selectedColor: ZenColors.paleBlue,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => _addSite(context),
              icon: const Icon(Icons.add, size: 16),
              label: const LText('Add site'),
            ),
            ElevatedButton.icon(
              key: const ValueKey('add-room'),
              onPressed: c.sites.isEmpty || busy
                  ? null
                  : () => _addRoom(context),
              icon: const Icon(Icons.add, size: 16),
              label: const LText('Add room'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (rooms.isEmpty)
          const ZenCard(
            child: LText(
              'This site has no rooms yet.',
              style: TextStyle(color: ZenColors.muted),
            ),
          ),
        ...rooms.map(
          (room) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ZenCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LText(
                    room.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  _pair('Code', room.code),
                  _pair('Floor', room.floor.isEmpty ? '—' : room.floor),
                  _pair('People when occupied', '${room.capacity ?? 1}'),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      key: ValueKey('edit-room-${room.id}'),
                      onPressed: busy ? null : () => _editRoom(context, room),
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: const LText('Edit room'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _addSite(BuildContext context) async {
    final code = TextEditingController(),
        name = TextEditingController(),
        address = TextEditingController();
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const LText('Add site'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: code,
              decoration: InputDecoration(labelText: tr(context, 'Code')),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: name,
              decoration: InputDecoration(labelText: tr(context, 'Name')),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: address,
              decoration: InputDecoration(labelText: tr(context, 'Address')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const LText('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const LText('Save'),
          ),
        ],
      ),
    );
    if (save != true || code.text.trim().isEmpty || name.text.trim().isEmpty) {
      return;
    }
    try {
      await widget.controller.monitoring.createSite(widget.controller.token, {
        'code': code.text.trim(),
        'name': name.text.trim(),
        'address': address.text.trim(),
        'timezone': 'America/Lima',
      });
      await widget.controller.refresh();
      if (context.mounted) showNotice(context, 'Site created.');
    } catch (error) {
      if (context.mounted) showNotice(context, error.toString());
    }
  }

  Future<void> _addRoom(BuildContext context) async {
    final c = widget.controller;
    var siteId = c.selectedSite?.id ?? c.sites.first.id;
    final name = TextEditingController(), people = TextEditingController();
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: const LText('Add room'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String>(
                initialValue: siteId,
                decoration: InputDecoration(labelText: tr(context, 'Site')),
                items: c.sites
                    .map(
                      (site) => DropdownMenuItem(
                        value: site.id,
                        child: LText(site.name),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setDialog(() => siteId = value ?? siteId),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('new-room-name'),
                controller: name,
                maxLength: 120,
                decoration: InputDecoration(
                  labelText: tr(context, 'Room name'),
                ),
              ),
              TextField(
                controller: people,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: tr(context, 'People when occupied (1-500)'),
                ),
              ),
              const SizedBox(height: 6),
              const LText(
                'Leave empty to use 1 person.',
                style: TextStyle(color: ZenColors.muted, fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const LText('Cancel'),
            ),
            TextButton(
              key: const ValueKey('save-new-room'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const LText('Add room'),
            ),
          ],
        ),
      ),
    );
    if (save != true || !context.mounted) return;
    final capacity = parseCapacity(people.text);
    if (name.text.trim().isEmpty) {
      showNotice(context, 'Enter the room name.');
      return;
    }
    if (capacity == null) {
      showNotice(context, 'Enter a whole number between 1 and 500.');
      return;
    }
    await _run(() async {
      try {
        final room = await c.createRoom(
          siteId: siteId,
          name: name.text.trim(),
          capacity: capacity,
        );
        final site = c.sites.where((item) => item.id == room.siteId);
        if (site.isNotEmpty) c.selectSite(site.first);
        if (context.mounted) showNotice(context, 'Room created.');
      } on CloudException catch (error) {
        if (context.mounted) {
          showNotice(
            context,
            error.code == 'MONITORING_ROOM_NAME_DUPLICATED'
                ? 'A room with this name already exists in this site.'
                : error.message,
          );
        }
      } catch (error) {
        if (context.mounted) showNotice(context, error.toString());
      }
    });
  }

  Future<void> _editRoom(BuildContext context, Room room) async {
    final people = TextEditingController(text: '${room.capacity ?? 1}');
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const LText('Edit room'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LText(room.name, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('room-capacity'),
              controller: people,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: tr(context, 'People when occupied (1-500)'),
              ),
            ),
            const SizedBox(height: 6),
            const LText(
              'Leave empty to use 1 person.',
              style: TextStyle(color: ZenColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 14),
            TextButton.icon(
              key: const ValueKey('delete-room'),
              style: TextButton.styleFrom(foregroundColor: ZenColors.red),
              onPressed: () => Navigator.pop(dialogContext, 'delete'),
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const LText('Delete room'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const LText('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'save'),
            child: const LText('Save'),
          ),
        ],
      ),
    );
    if (!context.mounted) return;
    if (action == 'delete') return _confirmDelete(context, room);
    if (action != 'save') return;
    final capacity = parseCapacity(people.text);
    if (capacity == null) {
      showNotice(context, 'Enter a whole number between 1 and 500.');
      return;
    }
    await _run(() async {
      try {
        await widget.controller.updateRoomCapacity(room.id, capacity);
        if (context.mounted) showNotice(context, 'People saved.');
      } catch (error) {
        if (context.mounted) showNotice(context, error.toString());
      }
    });
  }

  Future<void> _confirmDelete(BuildContext context, Room room) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${tr(context, 'Delete room')} ${room.name}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const LText(
              'The room disappears from the site together with its devices. Its history of readings, alerts and reports is kept, and you can register the devices again in another room with the same code.',
              style: TextStyle(color: ZenColors.muted),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: ZenColors.paleAmber,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const LText(
                'If a device keeps sending data with this room code, the room will be created again automatically.',
                style: TextStyle(color: ZenColors.amber, fontSize: 12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const LText('Cancel'),
          ),
          TextButton(
            key: const ValueKey('confirm-delete-room'),
            style: TextButton.styleFrom(foregroundColor: ZenColors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const LText('Delete room'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await _run(() async {
      try {
        await widget.controller.deleteRoom(room.id);
        if (context.mounted) {
          showNotice(context, '${room.name}: ${tr(context, 'room deleted.')}');
        }
      } catch (_) {
        if (context.mounted) showNotice(context, 'Could not delete the room');
      }
    });
  }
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
                  _ => 'Discomfort (PPD)',
                }),
                _pair('Unit', entry.key == 'ppd' ? '%' : 'dB(A)'),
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
          'Edge devices download new values so alerts continue working without internet.',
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
          child: _liveCredentials(widget.controller),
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
