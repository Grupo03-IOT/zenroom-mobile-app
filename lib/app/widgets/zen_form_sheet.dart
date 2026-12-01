import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/l10n/zenroom_i18n.dart';
import '../../core/theme/zenroom_theme.dart';
import 'zen_widgets.dart';

/// Formulario en una hoja inferior con el estilo de la app: encabezado con
/// ícono, campos con su etiqueta arriba y los botones al final, siempre
/// visibles sobre el teclado.
Future<T?> showZenFormSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: builder,
);

class ZenFormSheet extends StatelessWidget {
  const ZenFormSheet({
    super.key,
    required this.icon,
    required this.title,
    required this.children,
    required this.primaryLabel,
    required this.onPrimary,
    this.subtitle,
    this.primaryIcon = Icons.check,
    this.busy = false,
    this.footer,
  });

  /// Ícono de [ZenIcon] o de Material.
  final Object icon;
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final String primaryLabel;
  final IconData primaryIcon;
  final VoidCallback? onPrimary;
  final bool busy;

  /// Contenido extra bajo los botones (por ejemplo, la zona de eliminar).
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: ZenColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ZenIconBadge(icon: icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LText(title, style: Theme.of(context).textTheme.titleLarge),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      LText(
                        subtitle!,
                        style: const TextStyle(
                          color: ZenColors.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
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
          const SizedBox(height: 20),
          ...children,
          const SizedBox(height: 22),
          ElevatedButton.icon(
            key: const ValueKey('sheet-primary'),
            onPressed: busy ? null : onPrimary,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Icon(primaryIcon, size: 19),
            label: LText(busy ? 'Saving…' : primaryLabel),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            style: TextButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
              foregroundColor: ZenColors.muted,
            ),
            child: const LText('Cancel'),
          ),
          if (footer != null) ...[const SizedBox(height: 8), footer!],
        ],
      ),
    ),
  );
}

/// Ícono dentro de un círculo azul claro, como en el resto de la app.
class ZenIconBadge extends StatelessWidget {
  const ZenIconBadge({
    super.key,
    required this.icon,
    this.color = ZenColors.blue,
    this.background = ZenColors.paleBlue,
    this.size = 44,
  });
  final Object icon;
  final Color color;
  final Color background;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: background, shape: BoxShape.circle),
    alignment: Alignment.center,
    child: icon is IconData
        ? Icon(icon as IconData, color: color, size: size * 0.5)
        : ZenIcon(icon as String, color: color, size: size * 0.5),
  );
}

/// Campo con su etiqueta arriba, texto de ayuda y error debajo.
class ZenTextField extends StatelessWidget {
  const ZenTextField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.helper,
    this.error,
    this.icon,
    this.maxLength,
    this.autofocus = false,
    this.onChanged,
    this.textInputAction = TextInputAction.next,
    this.inputFormatters,
  });
  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? helper;
  final String? error;
  final IconData? icon;
  final int? maxLength;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final TextInputAction textInputAction;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FormLabel(label),
        TextField(
          controller: controller,
          autofocus: autofocus,
          maxLength: maxLength,
          onChanged: onChanged,
          textInputAction: textInputAction,
          inputFormatters: inputFormatters,
          decoration: InputDecoration(
            hintText: hint == null ? null : tr(context, hint!),
            prefixIcon: icon == null
                ? null
                : Icon(icon, size: 20, color: ZenColors.muted),
            counterText: '',
            errorText: error == null ? null : tr(context, error!),
          ),
        ),
        if (helper != null && error == null) ...[
          const SizedBox(height: 6),
          LText(
            helper!,
            style: const TextStyle(color: ZenColors.muted, fontSize: 12),
          ),
        ],
      ],
    ),
  );
}

/// Personas cuando la sala está ocupada, con botones − y + (1 a 500).
class PeopleStepper extends StatelessWidget {
  const PeopleStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 500,
  });
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const FormLabel('People when occupied'),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: ZenColors.border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            const SizedBox(width: 8),
            const ZenIcon('presence', size: 20, color: ZenColors.muted),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                value == 1
                    ? tr(context, '1 person')
                    : '$value ${tr(context, 'people')}',
                key: const ValueKey('people-value'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: ZenColors.navy,
                ),
              ),
            ),
            _StepButton(
              key: const ValueKey('people-minus'),
              icon: Icons.remove,
              tooltip: tr(context, 'Fewer people'),
              onPressed: value > min ? () => onChanged(value - 1) : null,
            ),
            const SizedBox(width: 8),
            _StepButton(
              key: const ValueKey('people-plus'),
              icon: Icons.add,
              tooltip: tr(context, 'More people'),
              onPressed: value < max ? () => onChanged(value + 1) : null,
            ),
          ],
        ),
      ),
      const SizedBox(height: 6),
      const LText(
        'Used to show how many people are in the room when it is occupied.',
        style: TextStyle(color: ZenColors.muted, fontSize: 12),
      ),
    ],
  );
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: tooltip,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      backgroundColor: ZenColors.paleBlue,
      foregroundColor: ZenColors.blue,
      disabledBackgroundColor: ZenColors.background,
      minimumSize: const Size(42, 42),
    ),
    icon: Icon(icon, size: 20),
  );
}

/// Confirmación con ícono, mensaje y, opcionalmente, una nota destacada.
Future<bool> showZenConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String? note,
  IconData icon = Icons.delete_outline,
  bool danger = true,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: ZenIconBadge(
                icon: icon,
                color: danger ? ZenColors.red : ZenColors.blue,
                background: danger ? ZenColors.paleRed : ZenColors.paleBlue,
                size: 56,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(dialogContext).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            LText(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: ZenColors.muted, height: 1.4),
            ),
            if (note != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ZenColors.paleAmber,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 18,
                      color: ZenColors.amber,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: LText(
                        note,
                        style: const TextStyle(
                          color: ZenColors.amber,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            ElevatedButton(
              key: const ValueKey('confirm-action'),
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                backgroundColor: danger ? ZenColors.red : ZenColors.blue,
              ),
              child: LText(confirmLabel),
            ),
            const SizedBox(height: 6),
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.pop(dialogContext, false),
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                foregroundColor: ZenColors.muted,
              ),
              child: const LText('Cancel'),
            ),
          ],
        ),
      ),
    ),
  );
  return confirmed == true;
}
