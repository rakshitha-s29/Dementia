import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/services/patient_speech.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/repositories/patient_data_repository.dart';
import 'package:dementia_care/shared/widgets/patient_empty_state.dart';
import 'package:dementia_care/shared/widgets/smriti_network_image.dart';
import 'package:dementia_care/l10n/l10n.dart';

/// Caregiver-approved photo albums, stories, life events, and gentle prompts.
class MemoryLaneScreen extends StatefulWidget {
  const MemoryLaneScreen({super.key});

  @override
  State<MemoryLaneScreen> createState() => _MemoryLaneScreenState();
}

class _MemoryLaneScreenState extends State<MemoryLaneScreen> {
  String? _selectedAlbumId;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final repository = context.watch<PatientDataRepository?>();
    final patientId = session.activePatientId;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.memoryLaneTitle),
        actions: [
          IconButton(
            tooltip: context.l10n.readScreenAloud,
            icon: const Icon(Icons.volume_up_rounded, size: 28),
            onPressed: () => context.speakAloud(
              context.l10n.memoryLaneSpeech,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: (repository == null || patientId == null || patientId.isEmpty)
            ? PatientEmptyState(
                icon: Icons.photo_album_rounded,
                title: context.l10n.memoryNoAlbumsTitle,
                message: context.l10n.memoryNoAlbumsMessage,
              )
            : StreamBuilder<List<MemoryAlbum>>(
                stream: repository.watchApprovedAlbums(patientId),
                builder: (context, albumSnap) {
                  final albums = albumSnap.data ?? const [];
                  return StreamBuilder<List<MemoryItem>>(
                    stream: repository.watchApprovedMemories(patientId),
                    builder: (context, memorySnap) {
                      if (memorySnap.connectionState == ConnectionState.waiting && !memorySnap.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (memorySnap.hasError) {
                        return PatientEmptyState(
                          icon: Icons.cloud_off_rounded,
                          title: context.l10n.memoryLoadErrorTitle,
                          message: '${memorySnap.error}',
                        );
                      }

                      final allMemories = memorySnap.data ?? const [];
                      final filteredMemories = _selectedAlbumId == null
                          ? allMemories
                          : allMemories.where((m) => m.albumId == _selectedAlbumId).toList();

                      if (allMemories.isEmpty) {
                        return PatientEmptyState(
                          icon: Icons.photo_album_rounded,
                          title: context.l10n.memoryEmptyTitle,
                          message: context.l10n.memoryEmptyMessage,
                        );
                      }

                      return ListView(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        children: [
                          if (albums.isNotEmpty) ...[
                            SizedBox(
                              height: 56,
                              child: ListView(
                                scrollDirection: Axis.horizontal,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      right: AppSpacing.xs,
                                    ),
                                    child: ChoiceChip(
                                      label: Text(context.l10n.memoryAllAlbums),
                                      selected: _selectedAlbumId == null,
                                      onSelected: (_) {
                                        setState(() => _selectedAlbumId = null);
                                      },
                                    ),
                                  ),
                                  for (final album in albums)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        right: AppSpacing.xs,
                                      ),
                                      child: ChoiceChip(
                                        label: Text(album.title),
                                        selected: _selectedAlbumId == album.albumId,
                                        onSelected: (_) {
                                          setState(
                                            () => _selectedAlbumId = album.albumId,
                                          );
                                        },
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],
                          if (filteredMemories.isEmpty)
                            PatientEmptyState(
                              icon: Icons.photo_library_outlined,
                              title: context.l10n.memoryAlbumEmptyTitle,
                              message: context.l10n.memoryAlbumEmptyMessage,
                            )
                          else
                            for (var i = 0; i < filteredMemories.length; i++)
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.md,
                                ),
                                child: _MemoryCard(
                                  memory: filteredMemories[i],
                                  onSpeak: () => _speakMemory(filteredMemories[i]),
                                  onOpenDetail: () => _openMemoryStorySheet(
                                    context,
                                    filteredMemories,
                                    i,
                                  ),
                                ),
                              ),
                        ],
                      );
                    },
                  );
                },
              ),
      ),
    );
  }

  Future<void> _speakMemory(MemoryItem memory) async {
    final buffer = StringBuffer('${memory.title}. ');
    if (memory.personName != null && memory.personName!.isNotEmpty) {
      buffer.write(memory.relationship != null && memory.relationship!.isNotEmpty
          ? context.l10n.memoryYourRelation(memory.personName!, memory.relationship!)
          : memory.personName!);
      buffer.write('. ');
    }
    buffer.write('${memory.story}. ');
    if (memory.gentlePrompt != null && memory.gentlePrompt!.isNotEmpty) {
      buffer.write(memory.gentlePrompt);
    }
    if (!mounted) return;
    await context.speakAloud(buffer.toString());
  }

  void _openMemoryStorySheet(
    BuildContext context,
    List<MemoryItem> memories,
    int initialIndex,
  ) {
    var index = initialIndex;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final memory = memories[index];
            final textTheme = Theme.of(context).textTheme;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(memory.title, style: textTheme.headlineMedium),
                      ),
                      IconButton(
                        tooltip: context.l10n.close,
                        icon: const Icon(Icons.close_rounded, size: 30),
                        onPressed: () => Navigator.of(sheetContext).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SmritiImage(
                    imageUrl: memory.photoUrl,
                    height: 320,
                    fit: BoxFit.contain,
                    fallbackIcon: Icons.photo_album_rounded,
                    viewable: true,
                    viewerTitle: memory.title,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (memory.personName != null && memory.personName!.isNotEmpty) ...[
                    Text(
                      memory.relationship != null && memory.relationship!.isNotEmpty
                          ? '${memory.personName} • ${memory.relationship}'
                          : memory.personName!,
                      style: textTheme.titleLarge?.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  Text(memory.story, style: textTheme.bodyLarge),
                  if (memory.gentlePrompt != null && memory.gentlePrompt!.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.secondarySoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        memory.gentlePrompt!,
                        style: textTheme.titleMedium,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.volume_up_rounded),
                    label: Text(context.l10n.memoryListen),
                    onPressed: () => _speakMemory(memory),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.arrow_back_rounded),
                          label: Text(context.l10n.previous),
                          onPressed: index > 0 ? () => setSheetState(() => index--) : null,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.arrow_forward_rounded),
                          label: Text(context.l10n.next),
                          onPressed: index < memories.length - 1 ? () => setSheetState(() => index++) : null,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _MemoryCard extends StatelessWidget {
  const _MemoryCard({
    required this.memory,
    required this.onSpeak,
    required this.onOpenDetail,
  });

  final MemoryItem memory;
  final VoidCallback onSpeak;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: InkWell(
        onTap: onOpenDetail,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SmritiImage(
                imageUrl: memory.photoUrl,
                height: 210,
                fallbackIcon: Icons.photo_album_rounded,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(memory.title, style: textTheme.titleLarge),
              if (memory.personName != null && memory.personName!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  memory.relationship != null && memory.relationship!.isNotEmpty
                      ? '${memory.personName} (${memory.relationship})'
                      : memory.personName!,
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.primary,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              Text(memory.story, style: textTheme.bodyLarge),
              if ((memory.lifeEvent != null && memory.lifeEvent!.isNotEmpty) ||
                  (memory.placeName != null && memory.placeName!.isNotEmpty)) ...[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    if (memory.lifeEvent != null && memory.lifeEvent!.isNotEmpty)
                      Chip(
                        avatar: const Icon(Icons.celebration_rounded, size: 18),
                        label: Text(memory.lifeEvent!),
                        backgroundColor: AppColors.warmAmberSoft,
                      ),
                    if (memory.placeName != null && memory.placeName!.isNotEmpty)
                      Chip(
                        avatar: const Icon(Icons.place_rounded, size: 18),
                        label: Text(memory.placeName!),
                        backgroundColor: AppColors.primarySoft,
                      ),
                  ],
                ),
              ],
              if (memory.gentlePrompt != null && memory.gentlePrompt!.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.secondarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    context.l10n.memoryGentleThought(memory.gentlePrompt!),
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                icon: const Icon(Icons.volume_up_rounded),
                label: Text(context.l10n.memoryReadAloud),
                onPressed: onSpeak,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
