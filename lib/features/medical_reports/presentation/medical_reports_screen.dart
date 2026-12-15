import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/healthcare/data/healthcare_repository.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';
import 'package:dementia_care/shared/widgets/smriti_network_image.dart';
import 'package:dementia_care/shared/widgets/text_controllers_scope.dart';

/// A file chosen for upload.
class PickedReportFile {
  const PickedReportFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  String get extension => name.contains('.') ? name.split('.').last.toLowerCase() : '';
  bool get isPdf => extension == 'pdf';
  String get contentType => switch (extension) {
        'pdf' => 'application/pdf',
        'png' => 'image/png',
        _ => 'image/jpeg',
      };
}

typedef ReportFilePicker = Future<PickedReportFile?> Function();

Future<PickedReportFile?> _pickWithFilePicker() async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
  );
  if (file == null) return null;
  return PickedReportFile(name: file.name, bytes: await file.readAsBytes());
}

/// A patient's medical reports, newest first and grouped by month.
///
/// Healthcare professionals and linked caregivers can upload and view.
/// Deleting is limited to healthcare professionals and the caregiver who
/// uploaded the report (mirrors firestore.rules).
class MedicalReportsScreen extends StatefulWidget {
  const MedicalReportsScreen({super.key, required this.patientId, this.pickFile, this.openUrl});

  final String patientId;

  /// Overrides for tests.
  final ReportFilePicker? pickFile;
  final Future<bool> Function(Uri uri)? openUrl;

  @override
  State<MedicalReportsScreen> createState() => _MedicalReportsScreenState();
}

class _MedicalReportsScreenState extends State<MedicalReportsScreen> {
  bool _uploading = false;

  bool _canDelete(MedicalReport r) {
    final session = context.read<SessionController>();
    return session.activeRole == UserRole.healthcare || r.uploadedByUid == session.currentUser?.uid;
  }

  Future<void> _upload(HealthcareRepository repo) async {
    final messenger = ScaffoldMessenger.of(context);
    PickedReportFile? file;
    try {
      file = await (widget.pickFile ?? _pickWithFilePicker)();
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('Could not open files: $error')));
      return;
    }
    if (file == null || !mounted) return;
    if (file.bytes.length > maxReportBytes) {
      messenger.showSnackBar(const SnackBar(content: Text('That file is larger than 25 MB.')));
      return;
    }

    final picked = file;
    final details = await showDialog<(String, DateTime, String?)>(
      context: context,
      builder: (_) => _ReportDetailsDialog(fileName: picked.name),
    );
    if (details == null || !mounted) return;
    final (title, date, notes) = details;

    setState(() => _uploading = true);
    try {
      await repo.uploadReport(
        patientId: widget.patientId,
        uploadedByUid: context.read<SessionController>().currentUser?.uid ?? '',
        title: title,
        reportDate: date,
        bytes: picked.bytes,
        fileName: picked.name,
        fileType: picked.isPdf ? 'pdf' : 'image',
        contentType: picked.contentType,
        notes: notes,
      );
      messenger.showSnackBar(const SnackBar(content: Text('Report uploaded.')));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('Upload failed: $error')));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _open(MedicalReport r) async {
    if (r.fileType == 'image') {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(r.title),
                trailing: IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
              ),
              InteractiveViewer(child: SmritiImage(imageUrl: r.fileUrl, height: 480, fit: BoxFit.contain)),
            ],
          ),
        ),
      );
      return;
    }
    final uri = Uri.parse(r.fileUrl);
    final opened = await (widget.openUrl ?? (u) => launchUrl(u, mode: LaunchMode.externalApplication))(uri);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open the PDF.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<HealthcareRepository?>();
    final uid = context.watch<SessionController>().currentUser?.uid;
    if (repo == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Medical Reports')),
        body: const Padding(padding: EdgeInsets.all(AppSpacing.md), child: OfflineSetupNotice()),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Medical Reports')),
      floatingActionButton: FloatingActionButton.extended(
        icon: _uploading
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.upload_file_rounded),
        label: Text(_uploading ? 'Uploading…' : 'Upload Report'),
        onPressed: _uploading ? null : () => _upload(repo),
      ),
      body: KeyedStreamBuilder<List<MedicalReport>>(
        streamKey: widget.patientId,
        create: () => repo.watchReports(widget.patientId),
        builder: (context, snap) {
          if (!snap.hasData) {
            return Center(
              child: snap.hasError ? Text('Could not load reports: ${snap.error}') : const CircularProgressIndicator(),
            );
          }
          final reports = snap.data!;
          if (reports.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: EmptyHint('No reports yet. Upload a PDF or a photo of a report.'),
            );
          }
          final children = <Widget>[];
          String? month;
          for (final r in reports) {
            final m = DateFormat('MMMM y').format(r.reportDate);
            if (m != month) {
              month = m;
              children.add(Padding(
                padding: const EdgeInsets.fromLTRB(0, AppSpacing.sm, 0, AppSpacing.xs),
                child: Text(m, style: Theme.of(context).textTheme.titleLarge),
              ));
            }
            children.add(Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: ListTile(
                leading: Icon(
                  r.fileType == 'pdf' ? Icons.picture_as_pdf_rounded : Icons.image_rounded,
                  color: r.fileType == 'pdf' ? AppColors.gentleCoral : AppColors.secondary,
                  size: 32,
                ),
                title: Text(r.title),
                subtitle: Text([
                  DateFormat('d MMM y').format(r.reportDate),
                  if (r.uploadedByUid == uid) 'uploaded by you',
                  if (r.notes?.isNotEmpty ?? false) r.notes!,
                ].join(' · ')),
                onTap: () => _open(r),
                trailing: _canDelete(r)
                    ? IconButton(
                        tooltip: 'Delete ${r.title}',
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () async {
                          if (await confirmDelete(context,
                                  title: 'Delete "${r.title}"?', message: 'The file will be removed for everyone.') &&
                              context.mounted) {
                            await runWrite(context, repo.deleteReport(r), success: 'Report deleted.');
                          }
                        },
                      )
                    : null,
              ),
            ));
          }
          return ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, 96), children: children);
        },
      ),
    );
  }
}

class _ReportDetailsDialog extends StatefulWidget {
  const _ReportDetailsDialog({required this.fileName});

  final String fileName;

  @override
  State<_ReportDetailsDialog> createState() => _ReportDetailsDialogState();
}

class _ReportDetailsDialogState extends State<_ReportDetailsDialog> {
  final _formKey = GlobalKey<FormState>();
  DateTime _date = DateTime.now();

  String get _defaultTitle {
    final dot = widget.fileName.lastIndexOf('.');
    return (dot > 0 ? widget.fileName.substring(0, dot) : widget.fileName).replaceAll(RegExp(r'[_-]+'), ' ');
  }

  @override
  Widget build(BuildContext context) {
    return TextControllersScope(
      initialValues: [_defaultTitle, ''],
      builder: (context, c) => AlertDialog(
        title: const Text('Report Details'),
        content: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.fileName, style: Theme.of(context).textTheme.bodySmall),
              TextFormField(
                  controller: c[0], decoration: const InputDecoration(labelText: 'Title'), validator: requiredText),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_month_rounded),
                label: Text('Report date: ${DateFormat('d MMM y').format(_date)}'),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(1990),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) setState(() => _date = picked);
                },
              ),
              TextFormField(controller: c[1], decoration: const InputDecoration(labelText: 'Notes (optional)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (_formKey.currentState!.validate()) {
                Navigator.of(context).pop((c[0].text.trim(), _date, trimmedOrNull(c[1].text)));
              }
            },
            child: const Text('Upload'),
          ),
        ],
      ),
    );
  }
}
