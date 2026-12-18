import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/services/tts_service.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/assistant/data/assistant_chat_store.dart';
import 'package:dementia_care/features/assistant/data/assistant_service.dart';
import 'package:dementia_care/features/assistant/domain/assistant_models.dart';
import 'package:dementia_care/features/assistant/presentation/assistant_controller.dart';
import 'package:dementia_care/features/caregiver/data/caregiver_repository.dart';
import 'package:dementia_care/features/healthcare/data/healthcare_repository.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Opens the assistant for [patient].
Future<void> openAssistant(BuildContext context, PatientProfile patient) => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => AssistantScreen(patient: patient)),
    );

/// Floating "Ask Smriti" button for the caregiver dashboard.
class AskSmritiButton extends StatelessWidget {
  const AskSmritiButton({super.key, required this.patient});

  final PatientProfile patient;

  @override
  Widget build(BuildContext context) => FloatingActionButton.extended(
        heroTag: 'ask_smriti',
        tooltip: 'Ask Smriti, your care assistant',
        icon: const Icon(Icons.auto_awesome_rounded),
        label: const Text('Ask Smriti'),
        onPressed: () => openAssistant(context, patient),
      );
}

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key, required this.patient, this.clock});

  final PatientProfile patient;
  final DateTime Function()? clock;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  late final AssistantController _chat;

  /// True when this screen made its own chat (no app-wide keeper, e.g. tests).
  late final bool _ownsChat;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    final session = context.read<SessionController>();
    final uid = session.currentUser?.uid ?? '';
    AssistantController create() => AssistantController(
          patientId: widget.patient.patientId,
          patientName: widget.patient.preferredName,
          caregiverUid: uid,
          service: context.read<AssistantService?>() ?? FirebaseAssistantService(),
          caregiverRepository: context.read<CaregiverRepository?>(),
          healthcareRepository: context.read<HealthcareRepository?>(),
          tts: context.read<TtsService?>(),
          speech: context.read<SpeechInput?>() ?? DeviceSpeechInput(),
          store: context.read<AssistantChatStore?>(),
          clock: widget.clock,
        )..speakReplies = session.ttsEnabled;
    final sessions = context.read<AssistantSessions?>();
    _ownsChat = sessions == null;
    final fresh = sessions == null || !sessions.has(uid, widget.patient.patientId);
    _chat = sessions?.obtain(uid, widget.patient.patientId, create) ?? create();
    _chat
      ..languageCode = session.languageCode
      ..visible = true
      ..addListener(_toBottom);
    // First visit this run: pick up the last saved conversation.
    if (fresh) _chat.resumeLatest();
    _toBottom();
  }

  @override
  void dispose() {
    _chat.removeListener(_toBottom);
    _chat.visible = false;
    if (_ownsChat) {
      _chat.dispose();
    } else {
      // Keep the conversation (and any reply on its way); just go quiet.
      _chat.stopSpeaking();
      if (_chat.listening) _chat.toggleListening();
    }
    _input.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _send([String? text]) {
    final t = text ?? _input.text;
    if (t.trim().isEmpty) return;
    _input.clear();
    _chat.send(t);
  }

  Future<void> _mic() async {
    final ok = await _chat.toggleListening();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('The microphone isn\'t available. Allow microphone access, or type your question.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.patient.preferredName;
    return ListenableBuilder(
      listenable: _chat,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: Row(
            children: [
              const _SmritiAvatar(size: 36),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Smriti'),
                    Text('Care assistant · about $name', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            if (_chat.canSave)
              IconButton(
                tooltip: 'New chat',
                icon: const Icon(Icons.add_comment_rounded),
                onPressed: _chat.thinking || _chat.entries.isEmpty ? null : _chat.newChat,
              ),
            if (_chat.canSave)
              Builder(
                builder: (context) => IconButton(
                  tooltip: 'Previous chats',
                  icon: const Icon(Icons.history_rounded),
                  onPressed: () => Scaffold.of(context).openEndDrawer(),
                ),
              ),
            IconButton(
              tooltip: _chat.speakReplies ? 'Stop reading replies aloud' : 'Read replies aloud',
              icon: Icon(_chat.speakReplies ? Icons.volume_up_rounded : Icons.volume_off_rounded),
              onPressed: _chat.toggleSpeakReplies,
            ),
          ],
        ),
        endDrawer: _chat.canSave
            ? _ChatHistoryDrawer(
                chat: _chat,
                store: context.read<AssistantChatStore?>()!,
                patientName: name,
              )
            : null,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: _chat.entries.isEmpty
                        ? _Welcome(name: name, onPick: _send)
                        : ListView.builder(
                            controller: _scroll,
                            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 0),
                            itemCount: _chat.entries.length + (_chat.thinking ? 1 : 0),
                            itemBuilder: (context, i) => i == _chat.entries.length
                                ? const _Thinking()
                                : _EntryView(
                                    entry: _chat.entries[i],
                                    chat: _chat,
                                    // Suggestions only under the newest reply, once it's settled.
                                    onSuggestion: i == _chat.entries.length - 1 && !_chat.thinking ? _send : null,
                                  ),
                          ),
                  ),
                ),
              ),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: _Composer(
                    controller: _input,
                    focus: _focus,
                    chat: _chat,
                    onSend: _send,
                    onMic: _mic,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmritiAvatar extends StatelessWidget {
  const _SmritiAvatar({this.size = 30});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
        child: Icon(Icons.auto_awesome_rounded, size: size * 0.55, color: AppColors.primary),
      );
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.name, required this.onPick});

  final String name;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final ideas = [
      'Remind $name to drink water at 4 PM every day',
      'How did $name sleep this week?',
      '$name gets restless in the evenings. Any tips?',
      'Add a 20-minute walk at 7 AM daily',
      'Book a check-up with the doctor next week',
    ];
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        const Center(child: _SmritiAvatar(size: 64)),
        const SizedBox(height: AppSpacing.md),
        Text('Hi! I\'m Smriti.', textAlign: TextAlign.center, style: textTheme.headlineMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Ask me anything about caring for $name, or tell me what to set up. '
          'Tap the mic to talk.',
          textAlign: TextAlign.center,
          style: textTheme.bodyLarge,
        ),
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final idea in ideas)
              ActionChip(
                avatar: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                label: Text(idea),
                onPressed: () => onPick(idea),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Smriti gives general care tips, not medical advice. For anything worrying, ask the doctor.',
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _EntryView extends StatelessWidget {
  const _EntryView({required this.entry, required this.chat, this.onSuggestion});

  final ChatEntry entry;
  final AssistantController chat;
  final ValueChanged<String>? onSuggestion;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (entry.fromUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 560),
          margin: const EdgeInsets.only(bottom: AppSpacing.sm, left: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(4),
            ),
          ),
          child: Text(entry.text, style: textTheme.bodyLarge?.copyWith(color: AppColors.onPrimary)),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm, right: 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SmritiAvatar(),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  constraints: const BoxConstraints(maxWidth: 600),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: entry.isError ? AppColors.gentleCoralSoft : AppColors.surface,
                    border: Border.all(color: AppColors.border),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(4),
                      topRight: Radius.circular(18),
                      bottomLeft: Radius.circular(18),
                      bottomRight: Radius.circular(18),
                    ),
                  ),
                  child: SelectableText(
                    entry.text,
                    style: textTheme.bodyLarge?.copyWith(color: entry.isError ? AppColors.gentleCoral : null),
                  ),
                ),
                if (!entry.isError)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: AppColors.textSecondary,
                    ),
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('Copy'),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: entry.text));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Copied. Paste it into a message or note.')),
                      );
                    },
                  ),
                if (entry.advice != null) _AdviceBanner(advice: entry.advice!),
                for (final card in entry.proposals)
                  if (card.state != ProposalState.dismissed) _ProposalView(card: card, chat: chat),
                if (onSuggestion != null && entry.suggestions.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final s in entry.suggestions)
                          ActionChip(
                            avatar: const Icon(Icons.subdirectory_arrow_right_rounded, size: 18),
                            label: Text(s),
                            onPressed: () => onSuggestion!(s),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdviceBanner extends StatelessWidget {
  const _AdviceBanner({required this.advice});

  final AssistantAdvice advice;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final serious = advice.urgency == 'emergency' || advice.urgency == 'urgent';
    final color = serious ? AppColors.gentleCoral : AppColors.warmAmber;
    final soft = serious ? AppColors.gentleCoralSoft : AppColors.warmAmberSoft;
    final phone = advice.isEmergency ? '112' : advice.doctorPhone;
    return Container(
      constraints: const BoxConstraints(maxWidth: 600),
      margin: const EdgeInsets.only(top: AppSpacing.xs),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: soft,
        border: Border.all(color: color, width: 1.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(advice.isEmergency ? Icons.emergency_rounded : Icons.medical_services_rounded, color: color),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(advice.heading, style: textTheme.titleMedium?.copyWith(color: color)),
              ),
            ],
          ),
          if (advice.reason.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(advice.reason, style: textTheme.bodyLarge),
          ],
          if (phone.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: AppColors.onPrimary),
              icon: const Icon(Icons.call_rounded),
              label: Text(advice.isEmergency
                  ? 'Call 112'
                  : 'Call ${advice.doctorName.isEmpty ? 'the doctor' : advice.doctorName}'),
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProposalView extends StatelessWidget {
  const _ProposalView({required this.card, required this.chat});

  final ProposalCard card;
  final AssistantController chat;

  IconData get _icon => switch (card.proposal.type) {
        'reminders' => Icons.alarm_rounded,
        'schedule' => Icons.event_note_rounded,
        'appointment' => Icons.medical_services_rounded,
        _ => Icons.alarm_off_rounded,
      };

  Future<void> _change(BuildContext context) async {
    final p = card.proposal;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final first = p.firstAt ?? now;
    String two(int n) => n.toString().padLeft(2, '0');

    // 1. The date (or start date for repeats).
    final day = await showDatePicker(
      context: context,
      helpText: p.type == 'appointment' ? 'Appointment date' : 'Start date',
      initialDate: first.isBefore(today) ? today : DateTime(first.year, first.month, first.day),
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (day == null || !context.mounted) return;
    final dateText = '${day.year}-${two(day.month)}-${two(day.day)}';

    // 2. The time.
    final picked = await showTimePicker(
      context: context,
      helpText: 'Time',
      initialTime: TimeOfDay.fromDateTime(first),
    );
    if (picked == null || !context.mounted) return;
    final timeText = '${two(picked.hour)}:${two(picked.minute)}';
    var next = p.type == 'appointment'
        ? p.copyWith(date: dateText, time: timeText)
        : p.copyWith(startDate: dateText, time: timeText);

    // 3. How many days, for repeating reminders and activities.
    if ((p.type == 'reminders' || p.type == 'schedule') && context.mounted) {
      final days = await showDialog<int>(
        context: context,
        builder: (dialogContext) => SimpleDialog(
          title: const Text('For how many days?'),
          children: [
            for (final d in const [1, 3, 7, 14, 30])
              SimpleDialogOption(
                onPressed: () => Navigator.of(dialogContext).pop(d),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(d == 1 ? 'Just once' : '$d days', style: const TextStyle(fontSize: 18)),
                ),
              ),
          ],
        ),
      );
      if (days != null) next = next.copyWith(days: days);
    }
    chat.updateProposal(card, next);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final p = card.proposal;
    final lines = p.describe().split('\n');
    final done = card.state == ProposalState.done;
    return Container(
      constraints: const BoxConstraints(maxWidth: 600),
      margin: const EdgeInsets.only(top: AppSpacing.xs),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: done ? AppColors.calmSuccessSoft : AppColors.secondarySoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(done ? Icons.check_circle_rounded : _icon,
                  color: done ? AppColors.calmSuccess : AppColors.secondary),
              const SizedBox(width: AppSpacing.xs),
              Text(p.kindLabel, style: textTheme.labelLarge?.copyWith(color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 4),
          Text(lines.first, style: textTheme.titleMedium),
          for (final l in lines.skip(1)) Text(l, style: textTheme.bodyLarge),
          const SizedBox(height: AppSpacing.xs),
          switch (card.state) {
            ProposalState.done =>
              Text(card.result ?? 'Saved.', style: textTheme.bodyLarge?.copyWith(color: AppColors.calmSuccess)),
            ProposalState.saving => const Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
              ),
            _ => Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.icon(
                    icon: const Icon(Icons.check_rounded),
                    label: Text(card.state == ProposalState.failed ? 'Try Again' : 'Confirm'),
                    onPressed: () => chat.confirm(card),
                  ),
                  if (p.type != 'cancelReminders')
                    OutlinedButton.icon(
                      icon: const Icon(Icons.schedule_rounded),
                      label: const Text('Change Date & Time'),
                      onPressed: () => _change(context),
                    ),
                  TextButton(onPressed: () => chat.dismiss(card), child: const Text('Not Now')),
                  if (card.state == ProposalState.failed && card.result != null)
                    Text(card.result!, style: textTheme.bodyMedium?.copyWith(color: AppColors.gentleCoral)),
                ],
              ),
          },
        ],
      ),
    );
  }
}

class _Thinking extends StatelessWidget {
  const _Thinking();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Row(
          children: [
            const _SmritiAvatar(),
            const SizedBox(width: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const _Dots(),
            ),
          ],
        ),
      );
}

/// Three gently pulsing dots.
class _Dots extends StatefulWidget {
  const _Dots();

  @override
  State<_Dots> createState() => _DotsState();
}

class _DotsState extends State<_Dots> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Smriti is thinking',
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: AppColors.textSecondary.withValues(
                      alpha: 0.3 + 0.7 * (1 - ((_c.value * 3 - i) % 3 - 0.5).abs().clamp(0, 1)),
                    ),
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      );
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focus,
    required this.chat,
    required this.onSend,
    required this.onMic,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final AssistantController chat;
  final void Function([String?]) onSend;
  final VoidCallback onMic;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.xs, AppSpacing.sm, AppSpacing.sm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (chat.listening)
            Padding(
              padding: const EdgeInsets.only(bottom: 6, left: 8),
              child: Text(
                chat.heard.isEmpty ? 'Listening… speak now' : chat.heard,
                style: textTheme.bodyLarge?.copyWith(color: AppColors.primary, fontStyle: FontStyle.italic),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focus,
                  minLines: 1,
                  maxLines: 5,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => onSend(),
                  decoration: InputDecoration(
                    hintText: 'Ask or tell Smriti…',
                    filled: true,
                    fillColor: AppColors.surface,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(28)),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              if (chat.canListen)
                IconButton.filledTonal(
                  iconSize: 28,
                  tooltip: chat.listening ? 'Stop listening' : 'Speak',
                  style: chat.listening
                      ? IconButton.styleFrom(
                          backgroundColor: AppColors.gentleCoral, foregroundColor: AppColors.onPrimary)
                      : null,
                  icon: Icon(chat.listening ? Icons.stop_rounded : Icons.mic_rounded),
                  onPressed: onMic,
                ),
              const SizedBox(width: 4),
              IconButton.filled(
                iconSize: 26,
                tooltip: 'Send',
                icon: const Icon(Icons.send_rounded),
                onPressed: chat.thinking ? null : () => onSend(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Previous chats": this caregiver's saved conversations about the patient.
class _ChatHistoryDrawer extends StatelessWidget {
  const _ChatHistoryDrawer({required this.chat, required this.store, required this.patientName});

  final AssistantController chat;
  final AssistantChatStore store;
  final String patientName;

  static String _when(DateTime t) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(t.year, t.month, t.day);
    if (day == today) return 'Today, ${DateFormat.jm().format(t)}';
    if (day == today.subtract(const Duration(days: 1))) return 'Yesterday, ${DateFormat.jm().format(t)}';
    return DateFormat('EEE d MMM, h:mm a').format(t);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Drawer(
      width: 340,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.xs),
              child: Text('Previous chats', style: textTheme.titleLarge),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Text('About $patientName', style: textTheme.bodyMedium),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: FilledButton.icon(
                icon: const Icon(Icons.add_comment_rounded),
                label: const Text('New Chat'),
                onPressed: chat.thinking
                    ? null
                    : () {
                        chat.newChat();
                        Navigator.of(context).pop();
                      },
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: StreamBuilder<List<SavedChat>>(
                stream: store.watchChats(caregiverUid: chat.caregiverUid, patientId: chat.patientId),
                builder: (context, snap) {
                  final chats = snap.data ?? const <SavedChat>[];
                  if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (chats.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Text('Your conversations will appear here.', style: textTheme.bodyLarge),
                    );
                  }
                  return ListView.builder(
                    itemCount: chats.length,
                    itemBuilder: (context, i) {
                      final c = chats[i];
                      final current = c.chatId == chat.chatId;
                      return ListTile(
                        selected: current,
                        leading: Icon(current ? Icons.chat_rounded : Icons.chat_bubble_outline_rounded),
                        title: Text(c.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text(_when(c.updatedAt)),
                        trailing: IconButton(
                          tooltip: 'Delete this chat',
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (d) => AlertDialog(
                                title: const Text('Delete this chat?'),
                                content: const Text(
                                  'The conversation is removed. Reminders or appointments you confirmed stay.',
                                ),
                                actions: [
                                  TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Cancel')),
                                  FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Delete')),
                                ],
                              ),
                            );
                            if (ok == true) await chat.deleteChat(c.chatId);
                          },
                        ),
                        onTap: chat.thinking
                            ? null
                            : () async {
                                Navigator.of(context).pop();
                                await chat.open(c.chatId);
                              },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
