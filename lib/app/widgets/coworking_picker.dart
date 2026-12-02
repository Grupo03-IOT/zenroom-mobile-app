import 'package:flutter/material.dart';
import '../../core/l10n/zenroom_i18n.dart';
import '../../core/theme/zenroom_theme.dart';
import '../../features/monitoring/domain/room.dart';
import '../app_controller.dart';
import 'zen_form_sheet.dart';
import 'zen_widgets.dart';

/// Abre el buscador de coworkings y selecciona el elegido.
Future<void> showCoworkingPicker(
  BuildContext context,
  AppController controller,
) async {
  final site = await showModalBottomSheet<Site>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => CoworkingPickerSheet(controller: controller),
  );
  if (site != null) controller.selectSite(site);
}

/// Coincide si cada palabra buscada aparece en el nombre, la dirección o el
/// código, sin distinguir mayúsculas ni tildes.
bool siteMatches(Site site, String query) {
  String plain(String value) => value
      .toLowerCase()
      .replaceAll(RegExp('[áà]'), 'a')
      .replaceAll(RegExp('[éè]'), 'e')
      .replaceAll(RegExp('[íì]'), 'i')
      .replaceAll(RegExp('[óò]'), 'o')
      .replaceAll(RegExp('[úùü]'), 'u')
      .replaceAll('ñ', 'n');
  final haystack = plain('${site.name} ${site.address} ${site.code}');
  return plain(query)
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .every(haystack.contains);
}

class CoworkingPickerSheet extends StatefulWidget {
  const CoworkingPickerSheet({super.key, required this.controller});
  final AppController controller;
  @override
  State<CoworkingPickerSheet> createState() => _CoworkingPickerSheetState();
}

class _CoworkingPickerSheetState extends State<CoworkingPickerSheet> {
  final search = TextEditingController();
  String query = '';

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final member = !c.admin;
    final sites = [...c.sites.where((site) => siteMatches(site, query))]
      ..sort(
        (a, b) => a.displayName.toLowerCase().compareTo(
          b.displayName.toLowerCase(),
        ),
      );
    final joined = member
        ? sites.where((site) => c.joinedSites.contains(site.id)).toList()
        : <Site>[];
    final others = sites.where((site) => !joined.contains(site)).toList();
    final roomsBySite = <String, int>{};
    for (final room in c.rooms) {
      if (room.siteId != null) {
        roomsBySite[room.siteId!] = (roomsBySite[room.siteId!] ?? 0) + 1;
      }
    }
    Widget tile(Site site) => _SiteTile(
      site: site,
      rooms: roomsBySite[site.id] ?? 0,
      selected: c.selectedSite?.id == site.id,
      joined: member && c.joinedSites.contains(site.id),
      onTap: () => Navigator.pop(context, site),
    );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 12, 0),
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ZenColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const ZenIconBadge(icon: 'site'),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LText(
                            member ? 'Choose a coworking' : 'Choose a site',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            '${c.sites.length} ${tr(context, member ? 'coworkings' : 'sites')}',
                            style: const TextStyle(
                              color: ZenColors.muted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: tr(context, 'Close'),
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: ZenColors.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TextField(
                    key: const ValueKey('coworking-search'),
                    controller: search,
                    textInputAction: TextInputAction.search,
                    onChanged: (value) => setState(() => query = value),
                    decoration: InputDecoration(
                      hintText: tr(context, 'Search by name or address'),
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: tr(context, 'Clear search'),
                              onPressed: () => setState(() {
                                search.clear();
                                query = '';
                              }),
                              icon: const Icon(Icons.close, size: 18),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                if (sites.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.search_off,
                          size: 36,
                          color: ZenColors.muted,
                        ),
                        const SizedBox(height: 8),
                        LText(
                          member
                              ? 'No coworking matches your search.'
                              : 'No site matches your search.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: ZenColors.muted),
                        ),
                      ],
                    ),
                  ),
                if (joined.isNotEmpty) ...[
                  const _SectionLabel('Your coworkings'),
                  ...joined.map(tile),
                  const SizedBox(height: 10),
                ],
                if (others.isNotEmpty) ...[
                  if (member) const _SectionLabel('All coworkings'),
                  ...others.map(tile),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 8),
    child: LText(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: ZenColors.muted,
        letterSpacing: 0.3,
      ),
    ),
  );
}

class _SiteTile extends StatelessWidget {
  const _SiteTile({
    required this.site,
    required this.rooms,
    required this.selected,
    required this.joined,
    required this.onTap,
  });
  final Site site;
  final int rooms;
  final bool selected;
  final bool joined;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: selected ? ZenColors.paleBlue : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: selected ? ZenColors.blue : ZenColors.border),
      ),
      child: InkWell(
        key: ValueKey('coworking-${site.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Row(
            children: [
              ZenIconBadge(
                icon: joined ? Icons.star_rounded : 'site',
                size: 40,
                color: selected || joined ? ZenColors.blue : ZenColors.muted,
                background: selected ? Colors.white : ZenColors.background,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      // Un coworking sin nombre se muestra por su código.
                      site.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: ZenColors.navy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (site.address.trim().isNotEmpty) site.address.trim(),
                        rooms == 1
                            ? tr(context, '1 room')
                            : '$rooms ${tr(context, 'rooms')}',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: ZenColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                const Icon(Icons.check_circle, color: ZenColors.blue)
              else
                const Icon(Icons.chevron_right, color: ZenColors.muted),
            ],
          ),
        ),
      ),
    ),
  );
}
