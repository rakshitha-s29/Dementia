import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/l10n/l10n.dart';

/// App-bar button that flips between the light and dark themes.
class DarkModeButton extends StatelessWidget {
  const DarkModeButton({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final dark = session.darkMode;
    return IconButton(
      tooltip: dark ? 'Turn off dark mode' : 'Turn on dark mode',
      icon: Icon(dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
      onPressed: session.toggleDarkMode,
    );
  }
}

/// Settings row for dark mode.
class DarkModeSwitch extends StatelessWidget {
  const DarkModeSwitch({super.key, this.titleStyle});

  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    return SwitchListTile(
      secondary: const Icon(Icons.dark_mode_rounded, size: 30),
      title: Text(context.l10n.darkMode, style: titleStyle),
      subtitle: Text(context.l10n.darkModeHint),
      value: session.darkMode,
      onChanged: (_) => session.toggleDarkMode(),
    );
  }
}
