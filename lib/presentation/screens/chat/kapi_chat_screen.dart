import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/asset_paths.dart';
import '../../../core/services/sound_haptic_service.dart';
import '../../../core/theme/capymeal_tokens.dart';
import '../../../data/models/models.dart';
import '../../../data/seed/master_seed_data.dart';
import '../../../data/services/capymeal_ai_service.dart';
import '../../state/capymeal_session_controller.dart';
import '../../state/daily_tracker_controller.dart';
import '../../widgets/clay_components.dart';

/// Screen `08_Kapi_Chat` — Contextual Nutrition Chatbot ("Koki Kapi") with
/// inline 1-tap log actions and `sfx_chat_reply.mp3` strictly on AI replies.
class KapiChatScreen extends StatefulWidget {
  final CapyMealSessionController sessionController;
  final DailyTrackerController trackerController;
  final CapyMealAiService aiService;
  final SoundHapticService? soundService;

  const KapiChatScreen({
    super.key,
    required this.sessionController,
    required this.trackerController,
    required this.aiService,
    this.soundService,
  });

  @override
  State<KapiChatScreen> createState() => _KapiChatScreenState();
}

class _KapiChatScreenState extends State<KapiChatScreen> {
  static const _uuid = Uuid();

  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  late String _sessionId;
  final List<ChatMessage> _messages = [];
  final Set<String> _loggedMessageIds = {};
  bool _isTyping = false;

  SoundHapticService get _sfx =>
      widget.soundService ?? SoundHapticService.instance;

  @override
  void initState() {
    super.initState();
    _startFreshSession(silent: true);
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _startFreshSession({bool silent = false}) {
    if (!silent) _sfx.playClick();
    final summary = widget.trackerController.summary;
    final profile = widget.sessionController.profile;
    final remKcal = summary?.remainingCalories ?? profile?.targetCalories ?? 1800;
    final remProtein = ((summary?.targetProteinG ?? profile?.targetProteinG ?? 75) -
            (summary?.consumedProteinG ?? 0))
        .round()
        .clamp(0, 200);

    setState(() {
      _sessionId = 'chat_${_uuid.v4().substring(0, 8)}';
      _loggedMessageIds.clear();
      _messages
        ..clear()
        ..add(
          ChatMessage(
            id: 'welcome_0',
            sessionId: _sessionId,
            sender: ChatSender.assistant,
            content:
                'Halo! Sisa kuotamu hari ini $remKcal kkal dan sekitar ${remProtein}g protein. Mau cari lauk hemat atau tanya menu?',
            createdAt: DateTime.now().toUtc(),
          ),
        );
    });
  }

  Future<void> _sendMessage(String text, {bool playClickSound = false}) async {
    final clean = text.trim();
    final profile = widget.sessionController.profile;
    final summary = widget.trackerController.summary;
    if (clean.isEmpty || profile == null || summary == null || _isTyping) {
      return;
    }

    if (playClickSound) _sfx.playClick();
    _inputCtrl.clear();

    // Snapshot conversation history BEFORE appending userMsg to avoid sending duplicates.
    final historyBeforeSend = List<ChatMessage>.of(_messages);
    final userMsg = ChatMessage(
      id: 'msg_${_uuid.v4().substring(0, 8)}',
      sessionId: _sessionId,
      sender: ChatSender.user,
      content: clean,
      createdAt: DateTime.now().toUtc(),
    );

    setState(() {
      _messages.add(userMsg);
      _isTyping = true;
    });
    _scrollToBottom();

    final pattern = CapyMealSessionController.patternById(
      profile.activePatternId ?? 'ekonomis_seimbang',
    );
    final reply = await widget.aiService.chatWithKokiKapi(
      profile: profile,
      summary: summary,
      activePatternName: pattern.shortName,
      history: historyBeforeSend,
      userMessage: clean,
    );

    if (!mounted) return;
    final assistantMsg = ChatMessage(
      id: 'msg_${_uuid.v4().substring(0, 8)}',
      sessionId: _sessionId,
      sender: ChatSender.assistant,
      content: reply.text,
      contextSnapshot: reply.contextSnapshot,
      inlineAction: reply.inlineAction,
      createdAt: DateTime.now().toUtc(),
    );

    setState(() {
      _isTyping = false;
      _messages.add(assistantMsg);
    });
    _scrollToBottom();

    // Dedicated chat reply SFX triggered strictly upon completed Koki Kapi response.
    await _sfx.playChatReply();
  }

  Future<void> _logInlineAction(ChatMessage message) async {
    final action = message.inlineAction;
    final profile = widget.sessionController.profile;
    if (action == null || profile == null) return;
    if (_loggedMessageIds.contains(message.id)) return;

    FoodItem? catalogFood;
    if (action.foodItemId != null) {
      for (final f in MasterSeedData.foodItems) {
        if (f.id == action.foodItemId) {
          catalogFood = f;
          break;
        }
      }
    }

    final food = catalogFood ??
        FoodItem(
          id: 'kapi_${message.id}',
          name: action.title,
          category: FoodCategory.protein,
          urtLabel: '1 porsi',
          urtWeightG: 150,
          caloriesKcal: action.caloriesKcal.toDouble(),
          proteinG: action.proteinG.toDouble(),
          carbsG: action.carbsG.toDouble(),
          fatG: action.fatG.toDouble(),
          estimatedPriceIdr: 12000,
        );

    final hitGoal = await widget.trackerController.logFoodItem(
      profile: profile,
      food: food,
      urtQuantity: 1.0,
      mealSlot: _slotForNow(),
    );
    if (hitGoal) await _sfx.playSuccess();
    if (!mounted) return;
    setState(() => _loggedMessageIds.add(message.id));
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 220),
          curve: CapyMotion.enter,
        );
      }
    });
  }

  MealSlot _slotForNow() {
    final h = DateTime.now().hour;
    if (h < 11) return MealSlot.breakfast;
    if (h < 16) return MealSlot.lunch;
    if (h < 21) return MealSlot.dinner;
    return MealSlot.snack;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        widget.sessionController,
        widget.trackerController,
      ]),
      builder: (context, _) {
        final profile = widget.sessionController.profile;
        final summary = widget.trackerController.summary;
        final pattern = CapyMealSessionController.patternById(
          profile?.activePatternId ?? 'ekonomis_seimbang',
        );
        final remKcal =
            summary?.remainingCalories ?? profile?.targetCalories ?? 0;

        return SafeArea(
          bottom: false,
          child: Column(
            children: [
              // Koki Kapi Contextual Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        AssetPaths.logo,
                        width: 40,
                        height: 40,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Koki Kapi',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: CapyColors.primaryForest,
                            ),
                          ),
                          Text(
                            'Sisa $remKcal kkal • ${pattern.shortName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CapyMealTheme.tabular(
                              const TextStyle(
                                fontSize: 11,
                                color: CapyColors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ClayChip(
                      label: '+ Baru',
                      selected: false,
                      soundService: _sfx,
                      onTap: _startFreshSession,
                    ),
                  ],
                ),
              ),

              // Message Stream
              Expanded(
                child: ListView.separated(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                  itemCount: _messages.length + (_isTyping ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    if (_isTyping && index == _messages.length) {
                      return const Align(
                        alignment: Alignment.centerLeft,
                        child: ClayCard(
                          padding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          borderRadius: CapyRadii.tile,
                          child: Text(
                            'Koki Kapi sedang mengetik...',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: CapyColors.textMuted,
                            ),
                          ),
                        ),
                      );
                    }

                    final msg = _messages[index];
                    final isUser = msg.sender == ChatSender.user;
                    final alreadyLogged = _loggedMessageIds.contains(msg.id);

                    return Align(
                      alignment:
                          isUser ? Alignment.centerRight : Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 310),
                        child: ClayCard(
                          variant: isUser
                              ? ClaySurfaceVariant.dark
                              : ClaySurfaceVariant.light,
                          padding: const EdgeInsets.all(14),
                          borderRadius: CapyRadii.tile,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                msg.content,
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.4,
                                  color: isUser
                                      ? CapyColors.bgCanvas
                                      : CapyColors.primaryForest,
                                ),
                              ),
                              if (!isUser && msg.inlineAction != null) ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: CapyColors.surfaceSageTint,
                                    borderRadius:
                                        BorderRadius.circular(CapyRadii.input),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              msg.inlineAction!.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: CapyColors.primaryForest,
                                              ),
                                            ),
                                            Text(
                                              '${msg.inlineAction!.caloriesKcal} kkal • ${msg.inlineAction!.proteinG}g protein',
                                              style: CapyMealTheme.tabular(
                                                const TextStyle(
                                                  fontSize: 10,
                                                  color: CapyColors.textMuted,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      ClayChip(
                                        label: alreadyLogged ? 'Tercatat' : 'Catat',
                                        selected: !alreadyLogged,
                                        soundService: _sfx,
                                        onTap: () => _logInlineAction(msg),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Quick Prompt Chips + Input Bar (spaced above floating bottom nav)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 98),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final prompt in const [
                            'Menu ≤ Rp15rb',
                            'Tukar lauk malam',
                            'Tahu goreng boleh?',
                          ]) ...[
                            ClayChip(
                              label: prompt,
                              selected: false,
                              soundService: _sfx,
                              onTap: () => _sendMessage(prompt),
                            ),
                            const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 48),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: CapyColors.surfaceRaised,
                              borderRadius:
                                  BorderRadius.circular(CapyRadii.button),
                              border:
                                  Border.all(color: CapyColors.borderHairline),
                            ),
                            child: TextField(
                              controller: _inputCtrl,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (v) =>
                                  _sendMessage(v, playClickSound: true),
                              style: const TextStyle(
                                fontSize: 14,
                                color: CapyColors.primaryForest,
                              ),
                              decoration: const InputDecoration(
                                hintText: 'Tanya Koki Kapi...',
                                hintStyle: TextStyle(
                                  fontSize: 14,
                                  color: CapyColors.softSage,
                                ),
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Semantics(
                          button: true,
                          label: 'Kirim pesan',
                          child: ClayPressable(
                            soundService: _sfx,
                            pressedScale: 0.9,
                            pressedTranslateY: 2.0,
                            onTap: () => _sendMessage(_inputCtrl.text),
                            builder: (_, pressed) => Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: CapyColors.primaryForest,
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0x33314C3B),
                                    offset: Offset(0, pressed ? 1 : 6),
                                    blurRadius: pressed ? 4 : 12,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.arrow_forward_rounded,
                                color: CapyColors.bgCanvas,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
