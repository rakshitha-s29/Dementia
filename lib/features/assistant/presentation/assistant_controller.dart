import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/core/services/tts_service.dart';
import 'package:dementia_care/features/assistant/data/assistant_chat_store.dart';
import 'package:dementia_care/features/assistant/data/assistant_service.dart';
import 'package:dementia_care/features/assistant/domain/assistant_models.dart';
import 'package:dementia_care/features/caregiver/data/caregiver_repository.dart';
import 'package:dementia_care/features/healthcare/data/healthcare_repository.dart';

enum ProposalState { pending, saving, done, dismissed, failed }

/// One bubble in the chat.
class ChatEntry {
  ChatEntry.user(this.text)
      : fromUser = true,
        isError = false,
        advice = null,
        proposals = const [],
        suggestions = const [];

  ChatEntry.assistant(this.text, {this.proposals = const [], this.advice, this.suggestions = const []})
      : fromUser = false,
        isError = false;

  ChatEntry.error(this.text)
      : fromUser = false,
        isError = true,
        advice = null,
        proposals = const [],
        suggestions = const [];

  final bool fromUser;
  final bool isError;
  final String text;
  final AssistantAdvice? advice;
  final List<ProposalCard> proposals;

  /// Tap-to-send next messages (shown under the latest reply only).
  final List<String> suggestions;

  Map<String, dynamic> toMap() => {
        'role': fromUser ? 'user' : (isError ? 'error' : 'assistant'),
        'text': text,
        if (advice != null) 'advice': advice!.toMap(),
        if (proposals.isNotEmpty) 'proposals': [for (final p in proposals) p.toMap()],
        if (suggestions.isNotEmpty) 'suggestions': suggestions,
      };

  static ChatEntry fromMap(Map<String, dynamic> m) {
    final text = m['text'] as String? ?? '';
    return switch (m['role']) {
      'user' => ChatEntry.user(text),
      'error' => ChatEntry.error(text),
      _ => ChatEntry.assistant(
          text,
          advice: m['advice'] is Map ? AssistantAdvice.fromMap(Map<String, dynamic>.from(m['advice'] as Map)) : null,
          proposals: [
            for (final p in (m['proposals'] as List?) ?? const [])
              if (p is Map) ProposalCard.fromMap(Map<String, dynamic>.from(p)),
          ],
          suggestions: [for (final s in (m['suggestions'] as List?) ?? const []) s.toString()],
        ),
    };
  }
}

/// A suggestion on screen, with its own state and editable time / days.
class ProposalCard {
  ProposalCard(this.proposal);

  AssistantProposal proposal;
  ProposalState state = ProposalState.pending;
  String? result;

  Map<String, dynamic> toMap() => {
        'proposal': proposal.toMap(),
        // A save cut off by leaving the app is shown as not saved.
        'state': (state == ProposalState.saving ? ProposalState.pending : state).name,
        if (result != null) 'result': result,
      };

  factory ProposalCard.fromMap(Map<String, dynamic> m) {
    final card = ProposalCard(
      AssistantProposal.fromMap(Map<String, dynamic>.from((m['proposal'] as Map?) ?? const {})),
    );
    card.state = ProposalState.values.where((s) => s.name == m['state']).firstOrNull ?? ProposalState.pending;
    card.result = m['result'] as String?;
    return card;
  }
}

/// The caregiver's conversation with the assistant about one patient.
class AssistantController extends ChangeNotifier {
  AssistantController({
    required this.patientId,
    required this.patientName,
    required this.caregiverUid,
    required AssistantService service,
    required CaregiverRepository? caregiverRepository,
    required HealthcareRepository? healthcareRepository,
    TtsService? tts,
    SpeechInput? speech,
    AssistantChatStore? store,
    DateTime Function()? clock,
  })  : _service = service,
        _store = store,
        _caregivers = caregiverRepository,
        _healthcare = healthcareRepository,
        _tts = tts,
        _speech = speech,
        _clock = clock ?? DateTime.now;

  final String patientId;
  final String patientName;
  final String caregiverUid;
  final AssistantService _service;
  final CaregiverRepository? _caregivers;
  final HealthcareRepository? _healthcare;
  final TtsService? _tts;
  final SpeechInput? _speech;
  final DateTime Function() _clock;
  final AssistantChatStore? _store;

  /// The saved chat being shown; null until the first message.
  String? chatId;
  DateTime? _createdAt;
  String _title = '';

  final List<ChatEntry> entries = [];
  final List<ChatTurn> _history = [];

  /// What happened in the app since the last message (e.g. "Saved 7
  /// reminders"), told to the model with the next message.
  final List<String> _appNotes = [];

  bool thinking = false;
  bool listening = false;

  /// The chat screen is open; replies are read aloud only then.
  bool visible = false;
  bool speakReplies = true;

  /// Words heard so far while listening.
  String heard = '';
  String languageCode = 'en';

  bool get canListen => _speech != null;
  bool get canSave => _store != null;

  /// Opens the most recent chat, if there is one (when the screen first opens).
  Future<void> resumeLatest() async {
    final store = _store;
    if (store == null || entries.isNotEmpty || thinking) return;
    try {
      final chats = await store.watchChats(caregiverUid: caregiverUid, patientId: patientId).first;
      if (chats.isNotEmpty && entries.isEmpty && !thinking) await open(chats.first.chatId);
    } catch (e) {
      debugPrint('Could not load previous chats: $e');
    }
  }

  /// Shows a saved chat and lets the conversation continue from it.
  Future<void> open(String id) async {
    final store = _store;
    if (store == null || thinking) return;
    final chat = await store.load(id);
    if (chat == null) return;
    await _tts?.stop();
    chatId = chat.chatId;
    _createdAt = chat.createdAt;
    _title = chat.title;
    entries
      ..clear()
      ..addAll(chat.messages.map(ChatEntry.fromMap));
    _history
      ..clear()
      ..addAll([
        for (final e in entries)
          if (!e.isError) e.fromUser ? ChatTurn.user(e.text) : ChatTurn.model(e.text),
      ]);
    _appNotes.clear();
    notifyListeners();
  }

  /// Starts an empty chat (the old one stays saved).
  void newChat() {
    if (thinking) return;
    _tts?.stop();
    chatId = null;
    _createdAt = null;
    _title = '';
    entries.clear();
    _history.clear();
    _appNotes.clear();
    notifyListeners();
  }

  Future<void> deleteChat(String id) async {
    await _store?.delete(id);
    if (id == chatId) newChat();
  }

  Future<void> _persist() async {
    final store = _store;
    if (store == null || entries.isEmpty) return;
    final now = _clock();
    chatId ??= store.newId();
    _createdAt ??= now;
    if (_title.isEmpty) {
      final first = entries.firstWhere((e) => e.fromUser, orElse: () => entries.first).text;
      _title = first.length > 60 ? '${first.substring(0, 57)}…' : first;
    }
    try {
      await store.save(SavedChat(
        chatId: chatId!,
        patientId: patientId,
        caregiverUid: caregiverUid,
        title: _title,
        createdAt: _createdAt!,
        updatedAt: now,
        // Keep the newest 100 bubbles.
        messages: [for (final e in entries.skip(entries.length > 100 ? entries.length - 100 : 0)) e.toMap()],
      ));
    } catch (e) {
      debugPrint('Could not save the chat: $e');
    }
  }

  Future<void> send(String text) async {
    final message = text.trim();
    if (message.isEmpty || thinking) return;
    await _tts?.stop();
    entries.add(ChatEntry.user(message));
    final withNotes = _appNotes.isEmpty ? message : '[In the app: ${_appNotes.join(' ')}]\n$message';
    _appNotes.clear();
    _history.add(ChatTurn.user(withNotes));
    thinking = true;
    notifyListeners();
    try {
      final reply = await _service.ask(patientId: patientId, history: List.of(_history));
      _history.add(ChatTurn.model(reply.text));
      entries.add(ChatEntry.assistant(
        reply.text,
        proposals: [for (final p in reply.proposals) ProposalCard(p)],
        advice: reply.advice,
        suggestions: reply.suggestions,
      ));
      if (speakReplies && visible) _speak(reply.text);
    } on AssistantFailure catch (e) {
      _history.removeLast();
      entries.add(ChatEntry.error(e.message));
    } catch (e) {
      _history.removeLast();
      entries.add(ChatEntry.error('Something went wrong: $e'));
    } finally {
      thinking = false;
      notifyListeners();
      await _persist();
    }
  }

  void _speak(String text) {
    // Kannada script → Kannada voice, whatever the app language.
    final kannada = RegExp(r'[ಀ-೿]').hasMatch(text);
    final plain = text.replaceAll(RegExp(r'[*_#`]'), '');
    _tts?.speak(plain, languageCode: kannada ? 'kn' : languageCode);
  }

  void toggleSpeakReplies() {
    speakReplies = !speakReplies;
    if (!speakReplies) _tts?.stop();
    notifyListeners();
  }

  Future<void> stopSpeaking() async => _tts?.stop();

  /// Mic button: listen, then send what was heard.
  Future<bool> toggleListening() async {
    final speech = _speech;
    if (speech == null) return false;
    if (listening) {
      await speech.stop();
      return true;
    }
    await _tts?.stop();
    heard = '';
    final ok = await speech.start(
      languageCode: languageCode,
      onText: (text, isFinal) {
        heard = text;
        if (isFinal) {
          listening = false;
          notifyListeners();
          if (text.trim().isNotEmpty) send(text);
          heard = '';
        } else {
          notifyListeners();
        }
      },
    );
    listening = ok;
    notifyListeners();
    return ok;
  }

  void updateProposal(ProposalCard card, AssistantProposal next) {
    card.proposal = next;
    notifyListeners();
    _persist();
  }

  void dismiss(ProposalCard card) {
    card.state = ProposalState.dismissed;
    _appNotes.add('The caregiver dismissed the suggestion "${card.proposal.kindLabel}: ${card.proposal.title}".');
    notifyListeners();
    _persist();
  }

  /// Saves a confirmed suggestion with the normal repositories (and rules).
  Future<void> confirm(ProposalCard card) async {
    if (card.state != ProposalState.pending && card.state != ProposalState.failed) return;
    final caregivers = _caregivers;
    final p = card.proposal;
    card.state = ProposalState.saving;
    notifyListeners();
    try {
      if (caregivers == null) throw StateError('Not connected to Firebase.');
      final writes = buildWrites(
        p,
        patientId: patientId,
        uid: caregiverUid,
        now: _clock(),
        newId: (collection) => p.type == 'appointment' && collection == 'appointments'
            ? (_healthcare?.newId(FirestoreCollections.appointments) ?? caregivers.newId(collection))
            : caregivers.newId(collection),
      );
      final nothing = writes.schedules.isEmpty &&
          writes.reminders.isEmpty &&
          writes.appointment == null &&
          writes.deleteReminderIds.isEmpty;
      if (nothing) throw StateError('That time has already passed. Change the time and try again.');
      if (writes.schedules.isNotEmpty) await caregivers.saveSchedules(writes.schedules);
      if (writes.reminders.isNotEmpty) await caregivers.saveReminders(writes.reminders);
      for (final id in writes.deleteReminderIds) {
        await caregivers.deleteReminder(id);
      }
      if (writes.appointment != null) {
        final healthcare = _healthcare;
        if (healthcare == null) throw StateError('Appointments are not available.');
        await healthcare.saveAppointment(writes.appointment!, reminder: writes.appointmentReminder);
      }
      card.state = ProposalState.done;
      card.result = writes.summary(p);
      _appNotes.add('${card.result}');
    } catch (e) {
      card.state = ProposalState.failed;
      card.result = e is StateError ? e.message : 'Could not save: $e';
    }
    notifyListeners();
    await _persist();
  }

  @override
  void dispose() {
    _tts?.stop();
    _speech?.stop();
    super.dispose();
  }
}

/// Keeps each caregiver's chat about each patient alive while the app runs,
/// so leaving the chat screen doesn't end the conversation (a reply that's on
/// its way still arrives).
class AssistantSessions {
  final _chats = <String, AssistantController>{};

  bool has(String caregiverUid, String patientId) => _chats.containsKey('$caregiverUid|$patientId');

  AssistantController obtain(String caregiverUid, String patientId, AssistantController Function() create) =>
      _chats.putIfAbsent('$caregiverUid|$patientId', create);

  void dispose() {
    for (final c in _chats.values) {
      c.dispose();
    }
    _chats.clear();
  }
}
