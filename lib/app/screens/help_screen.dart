import 'package:flutter/material.dart';
import '../../core/theme/zenroom_theme.dart';
import '../app_controller.dart';
import '../widgets/zen_widgets.dart';
import 'home_shell.dart';

typedef Faq = ({String question, String answer});

/// Preguntas comunes a todas las cuentas.
const _common = <Faq>[
  (
    question: 'What does the color of each room mean?',
    answer:
        'The color compares the latest reading with the comfort thresholds of the site. Green (optimal): every value is below its warning level. Yellow (moderate): a value reached its warning level or the room has an open warning alert. Red (not recommended): a value reached its critical level or the room has an open critical alert. Grey (no data): the room has not reported in the last five minutes.',
  ),
  (
    question: 'How often is the data updated?',
    answer:
        'Each device measures every few seconds and the cloud keeps one record per minute. The app updates the list of rooms every 10 seconds, and a room detail shows a live sample every 5 seconds.',
  ),
  (
    question: 'How is occupancy calculated?',
    answer:
        'The device detects presence with a motion sensor and a distance sensor. A room counts as occupied when presence was detected during most of the minute; the number of people shown is the capacity configured for that room.',
  ),
  (
    question: 'Can I change the language?',
    answer:
        'Yes. Choose the language in Profile (or in More if you are an administrator). Your choice is kept on this device.',
  ),
];

const _admin = <Faq>[
  (
    question: 'How do I add a room?',
    answer:
        'Go to More → Sites & rooms, press "Add room", choose the site and write its name. You can also set how many people use it when it is occupied. Rooms that a device reports for the first time are added automatically.',
  ),
  (
    question: 'When does an alert open and close?',
    answer:
        'An alert opens when a value stays above its threshold for the sustained minutes set in Thresholds. It closes automatically when the room returns to normal. You can acknowledge it and record the corrective action from Alerts.',
  ),
  (
    question: 'How do I change the comfort thresholds?',
    answer:
        'Open More → Thresholds, edit the warning and critical values and press "Save thresholds". The local edge node downloads the new values, so alerts keep working even without internet.',
  ),
  (
    question: 'A device appears as offline. What should I check?',
    answer:
        'Check that the device is powered and connected, and that the local edge node is running. In More → Diagnostics you can see the last connection of each edge node and how many minutes are pending upload.',
  ),
  (
    question: 'How do I connect a new edge node?',
    answer:
        'In More → Edge credentials, create a key for the node, choose its site and copy the key into its configuration. The key is shown only once.',
  ),
  (
    question: 'How do I give someone access?',
    answer:
        'Each person creates an account from the sign-up screen and presses "This is my room" in one of your rooms. You can see them in Members and deactivate or reactivate their accounts there.',
  ),
];

const _member = <Faq>[
  (
    question: 'How do I choose a room?',
    answer:
        'In Rooms, compare the noise, temperature and occupancy of each room and open it to see its recent trend. Rooms in green offer the best conditions right now.',
  ),
  (
    question: 'How do I report a problem in a room?',
    answer:
        'Use "Report discomfort", choose the room and describe what bothers you. The site team receives your report and can follow it up.',
  ),
  (
    question: 'How do I choose my room?',
    answer:
        'Open a room and press "This is my room". You can have one room at a time, and the administrators of its coworking will see you in their member list.',
  ),
];

/// Preguntas frecuentes según el rol de la cuenta.
List<Faq> faqsFor({required bool admin}) => [
  ..._common,
  ...(admin ? _admin : _member),
];

class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key, required this.controller});
  final AppController controller;
  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  final open = <int>{};

  @override
  Widget build(BuildContext context) {
    final items = faqsFor(admin: widget.controller.admin);
    return Scaffold(
      bottomNavigationBar: ZenBottomNav(controller: widget.controller),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                ScreenHeader(
                  title: 'Frequently asked questions',
                  back: () => Navigator.pop(context),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const LText(
                        'Frequently asked questions about SenseWork',
                        style: TextStyle(color: ZenColors.muted),
                      ),
                      const SizedBox(height: 14),
                      for (var index = 0; index < items.length; index++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _FaqTile(
                            key: ValueKey('faq-$index'),
                            faq: items[index],
                            open: open.contains(index),
                            onToggle: () => setState(
                              () => open.contains(index)
                                  ? open.remove(index)
                                  : open.add(index),
                            ),
                          ),
                        ),
                      const SizedBox(height: 6),
                      const LText(
                        'Did not find your answer? Contact the administrator of your coworking space.',
                        style: TextStyle(color: ZenColors.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Pregunta con flecha a la derecha; la respuesta anima su altura al abrir y
/// al cerrar (sin animación si el sistema pide reducir el movimiento) y,
/// cerrada, queda fuera del lector de pantalla.
class _FaqTile extends StatelessWidget {
  const _FaqTile({
    super.key,
    required this.faq,
    required this.open,
    required this.onToggle,
  });
  final Faq faq;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return ZenCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: LText(
                        faq.question,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: ZenColors.navy,
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: open ? 0.5 : 0,
                      duration: duration,
                      child: const Icon(
                        Icons.keyboard_arrow_down,
                        color: ZenColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: duration,
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: open
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: LText(
                      faq.answer,
                      style: const TextStyle(
                        color: ZenColors.muted,
                        height: 1.4,
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}
