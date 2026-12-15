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

    final notesText =
        person.notes != null && person.notes!.isNotEmpty ? ' ${person.notes}' : '';
    if (!mounted) return;
    await context.speakAloud(
      'This is ${person.name}, your ${person.relationship}.$notesText',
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
        title: const Text('My People'),
        actions: [
          IconButton(
            tooltip: 'How to use My People',
            icon: const Icon(Icons.volume_up_rounded, size: 28),
            onPressed: () => context.speakAloud(
              'My People. Tap any photograph to hear their name and how you know them.',
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: (repository == null || patientId == null || patientId.isEmpty)
            ? const PatientEmptyState(
                icon: Icons.people_alt_rounded,
                title: 'No Familiar People Added Yet',
                message:
                    'Your caregiver can add family members and friends with photos and voice introductions.',
              )
            : StreamBuilder<List<FamiliarPerson>>(
                stream: repository.watchFamiliarPeople(patientId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return PatientEmptyState(
                      icon: Icons.cloud_off_rounded,
                      title: 'Could Not Load My People',
                      message: '${snapshot.error}',
                    );
                  }

                  final allPeople = snapshot.data ?? const [];
                  if (allPeople.isEmpty) {
                    return const PatientEmptyState(
                      icon: Icons.people_alt_rounded,
                      title: 'No Familiar People Yet',
                      message:
                          'Ask your caregiver to add photos of your family and friends.',
                    );
                  }

                  final categories = <String>{
                    'All',
                    ...allPeople
                        .map((p) => p.category.trim())
                        .where((c) => c.isNotEmpty),
                  }.toList();

                  final people = _selectedCategory == 'All'
                      ? allPeople
                      : allPeople
                          .where(
                            (p) =>
                                p.category.toLowerCase() ==
                                _selectedCategory.toLowerCase(),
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
                                      label: Text(_formatCategory(category)),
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
                            ? const PatientEmptyState(
                                icon: Icons.people_outline_rounded,
                                title: 'No One in This Category',
                                message: 'Tap All to see everyone.',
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
                                    indexLabel:
                                        'Person ${index + 1} of ${people.length}',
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
                                  label: const Text('Previous'),
                                  onPressed: safeIndex > 0
                                      ? () => _jumpToPage(safeIndex - 1)
                                      : null,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: ElevatedButton.icon(
                                  icon: const Icon(Icons.arrow_forward_rounded),
                                  label: const Text('Next Person'),
                                  onPressed: safeIndex < people.length - 1
                                      ? () => _jumpToPage(safeIndex + 1)
                                      : null,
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

  String _formatCategory(String category) {
    if (category.isEmpty) return 'Other';
    return category[0].toUpperCase() + category.substring(1);
  }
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
                    label: Text(person.category.toUpperCase()),
                    backgroundColor: AppColors.primarySoft,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Semantics(
                button: true,
                label:
                    'Tap photo to hear ${person.name}, your ${person.relationship}',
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
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.volume_up_rounded,
                              color: AppColors.onPrimary,
                              size: 20,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Tap to Hear',
                              style: TextStyle(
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
                  person.audioIntroUrl != null &&
                          person.audioIntroUrl!.isNotEmpty
                      ? 'Play Voice Introduction'
                      : 'Hear Name & Relationship',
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
