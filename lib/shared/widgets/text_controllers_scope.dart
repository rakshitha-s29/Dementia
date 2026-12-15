import 'package:material_ui/material_ui.dart';

/// Owns [TextEditingController]s for the lifetime of a dialog.
///
/// Disposing controllers right after `await showDialog(...)` returns crashes,
/// because the dialog's closing animation still builds its text fields. Build
/// the dialog inside this scope and `pop` the values you need instead.
class TextControllersScope extends StatefulWidget {
  const TextControllersScope({super.key, required this.initialValues, required this.builder});

  final List<String> initialValues;
  final Widget Function(BuildContext context, List<TextEditingController> controllers) builder;

  @override
  State<TextControllersScope> createState() => _TextControllersScopeState();
}

class _TextControllersScopeState extends State<TextControllersScope> {
  late final List<TextEditingController> _controllers = [
    for (final value in widget.initialValues) TextEditingController(text: value),
  ];

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controllers);
}
