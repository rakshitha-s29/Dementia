import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/core/services/offline_write.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';

/// StreamBuilder that only resubscribes when [streamKey] changes, so parent
/// rebuilds (tab switches, setState) don't restart Firestore listeners.
class KeyedStreamBuilder<T> extends StatefulWidget {
  const KeyedStreamBuilder({
    super.key,
    required this.streamKey,
    required this.create,
    required this.builder,
  });

  final Object? streamKey;
  final Stream<T> Function() create;
  final AsyncWidgetBuilder<T> builder;

  @override
  State<KeyedStreamBuilder<T>> createState() => _KeyedStreamBuilderState<T>();
}

class _KeyedStreamBuilderState<T> extends State<KeyedStreamBuilder<T>> {
  late Stream<T> _stream = widget.create();

  @override
  void didUpdateWidget(KeyedStreamBuilder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.streamKey != widget.streamKey) _stream = widget.create();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<T>(stream: _stream, builder: widget.builder);
}

/// Runs a Firestore write, reporting success (or "will sync") and errors.
Future<bool> runWrite(
  BuildContext context,
  Future<void> write, {
  String success = 'Saved.',
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final confirmed = await confirmOrQueue(write);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(confirmed ? success : '$success It will sync when you are back online.'),
      ));
    return true;
  } catch (error) {
    debugPrint("Write failed: $error");
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Could not save: $error')));
    return false;
  }
}

Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Delete',
  String cancelLabel = 'Cancel',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(cancelLabel)),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.gentleCoral),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result == true;
}

/// Titled card used for each section of the caregiver hub.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, required this.child, this.icon, this.trailing});

  final String title;
  final IconData? icon;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, color: AppColors.secondary),
                  const SizedBox(width: AppSpacing.xs),
                ],
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            child,
          ],
        ),
      ),
    );
  }
}

/// Shown where live data needs Firebase but it is not configured.
class OfflineSetupNotice extends StatelessWidget {
  const OfflineSetupNotice({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.warmAmberSoft,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Text(
          message ?? 'Live patient data appears here once Firebase is configured for this app.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ),
    );
  }
}

/// Muted one-line message for an empty list inside a section.
class EmptyHint extends StatelessWidget {
  const EmptyHint(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary)),
      );
}

String? requiredText(String? value) => value == null || value.trim().isEmpty ? 'Required' : null;

String? trimmedOrNull(String text) {
  final t = text.trim();
  return t.isEmpty ? null : t;
}
