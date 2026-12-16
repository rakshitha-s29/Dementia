import 'package:audioplayers/audioplayers.dart';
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

/// Displays familiar family members & friends one person at a time with audio intros.
class MyPeopleScreen extends StatefulWidget {
  const MyPeopleScreen({super.key});

  @override
  State<MyPeopleScreen> createState() => _MyPeopleScreenState();
}

class _MyPeopleScreenState extends State<MyPeopleScreen> {
  final PageController _pageController = PageController();
  AudioPlayer? _audioPlayer;

  String _selectedCategory = 'All';
  int _currentIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    _audioPlayer?.dispose();
    super.dispose();
  }

  Future<void> _speakOrPlayIntro(FamiliarPerson person) async {
    final audioUrl = person.audioIntroUrl?.trim();
    if (audioUrl != null && audioUrl.isNotEmpty) {
      try {
        _audioPlayer ??= AudioPlayer();
        await _audioPlayer!.stop();
        if (audioUrl.startsWith('http://') || audioUrl.startsWith('https://')) {
          await _audioPlayer!.play(UrlSource(audioUrl));
        } else {
          await _audioPlayer!.play(DeviceFileSource(audioUrl));
        }
        return;
      } catch (error) {
        debugPrint('Audio intro fallback to TTS: $error');
      }
    }

    final notesText = person.notes != null && person.notes!.isNotEmpty ? ' ${person.notes}' : '';
    if (!mounted) return;
    await context.speakAloud(
      '${context.l10n.peopleThisIs(person.name, person.relationship)}$notesText',
    );
  }

  void _jumpToPage(int index) {
    if (!_pageController.hasClients) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final repository = context.watch<PatientDataRepository?>();
    final patientId = session.activePatientId;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.myPeopleTitle),
        actions: [
          IconButton(
            tooltip: context.l10n.peopleHowTo,
            icon: const Icon(Icons.volume_up_rounded, size: 28),
            onPressed: () => context.speakAloud(
              context.l10n.peopleSpeech,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: (repository == null || patientId == null || patientId.isEmpty)
            ? PatientEmptyState(
                icon: Icons.people_alt_rounded,
                title: context.l10n.peopleNoneAddedTitle,
                message: context.l10n.peopleNoneAddedMessage,
              )
            : StreamBuilder<List<FamiliarPerson>>(
                stream: repository.watchFamiliarPeople(patientId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return PatientEmptyState(
                      icon: Icons.cloud_off_rounded,
                      title: context.l10n.peopleLoadErrorTitle,
                      message: '${snapshot.error}',
                    );
                  }

                  final allPeople = snapshot.data ?? const [];
                  if (allPeople.isEmpty) {
                    return PatientEmptyState(
                      icon: Icons.people_alt_rounded,
                      title: context.l10n.peopleEmptyTitle,
                      message: context.l10n.peopleEmptyMessage,
                    );
                  }

                  final categories = <String>{
                    'All',
                    ...allPeople.map((p) => p.category.trim()).where((c) => c.isNotEmpty),
                  }.toList();

                  final people = _selectedCategory == 'All'
                      ? allPeople
                      : allPeople
                          .where(
                            (p) => p.category.toLowerCase() == _selectedCategory.toLowerCase(),
                          )
                          .toList();

                  final safeIndex = _currentIndex.clamp(
                    0,
                    people.isEmpty ? 0 : people.length - 1,
                  );

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (categories.length > 1)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.sm,
                            AppSpacing.md,
                            0,
                          ),
                          child: SizedBox(
                            height: 52,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                for (final category in categories)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      right: AppSpacing.xs,
                                    ),
                                    child: ChoiceChip(
                                      label: Text(_formatCategory(context, category)),
                                      selected: _selectedCategory == category,
                                      onSelected: (_) {
                                        setState(() {
                                          _selectedCategory = category;
                                          _currentIndex = 0;
                                        });
                                        _jumpToPage(0);
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      Expanded(
                        child: people.isEmpty
                            ? PatientEmptyState(
                                icon: Icons.people_outline_rounded,
                                title: context.l10n.peopleCategoryEmptyTitle,
                                message: context.l10n.peopleCategoryEmptyMessage,
                              )
                            : PageView.builder(
                                controller: _pageController,
                                itemCount: people.length,
                                onPageChanged: (index) {
                                  setState(() => _currentIndex = index);
                                },
                                itemBuilder: (context, index) {
                                  final person = people[index];
                                  return _PersonFocusCard(
                                    person: person,
                                    indexLabel: context.l10n.peopleIndex(index + 1, people.length),
                                    onTapPhoto: () => _speakOrPlayIntro(person),
                                  );
                                },
                              ),
                      ),
                      if (people.length > 1)
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  icon: const Icon(Icons.arrow_back_rounded),
                                  label: Text(context.l10n.previous),
                                  onPressed: safeIndex > 0 ? () => _jumpToPage(safeIndex - 1) : null,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: ElevatedButton.icon(
                                  icon: const Icon(Icons.arrow_forward_rounded),
                                  label: Text(context.l10n.peopleNextPerson),
                                  onPressed: safeIndex < people.length - 1 ? () => _jumpToPage(safeIndex + 1) : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
      ),
    );
  }

  String _formatCategory(BuildContext context, String category) =>
      category == 'All' ? context.l10n.categoryAll : categoryLabel(context.l10n, category);
}

class _PersonFocusCard extends StatelessWidget {
  const _PersonFocusCard({
    required this.person,
    required this.indexLabel,
    required this.onTapPhoto,
  });

  final FamiliarPerson person;
  final String indexLabel;
  final VoidCallback onTapPhoto;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Chip(
                    label: Text(indexLabel),
                    backgroundColor: AppColors.secondarySoft,
                  ),
                  Chip(
                    label: Text(categoryLabel(context.l10n, person.category)),
                    backgroundColor: AppColors.primarySoft,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Semantics(
                button: true,
                label: context.l10n.peopleTapPhotoHint(person.name, person.relationship),
                child: InkWell(
                  onTap: onTapPhoto,
                  borderRadius: BorderRadius.circular(18),
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      SmritiImage(
                        imageUrl: person.photoUrl,
                        height: 260,
                        borderRadius: 18,
                        fallbackIcon: Icons.person_rounded,
                      ),
                      Container(
                        margin: const EdgeInsets.all(AppSpacing.sm),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.volume_up_rounded,
                              color: AppColors.onPrimary,
                              size: 20,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              context.l10n.peopleTapToHear,
                              style: const TextStyle(
                                color: AppColors.onPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                person.name,
                style: textTheme.headlineMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                person.relationship,
                style: textTheme.titleLarge?.copyWith(color: AppColors.primary),
                textAlign: TextAlign.center,
              ),
              if (person.notes != null && person.notes!.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  person.notes!,
                  style: textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              ElevatedButton.icon(
                icon: const Icon(Icons.volume_up_rounded),
                label: Text(
                  person.audioIntroUrl != null && person.audioIntroUrl!.isNotEmpty
                      ? context.l10n.peoplePlayIntro
                      : context.l10n.peopleHearName,
                ),
                onPressed: onTapPhoto,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
