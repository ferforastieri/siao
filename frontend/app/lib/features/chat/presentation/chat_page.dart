import 'package:family_ui/family_ui.dart';
import '../../../core/widgets/app_brand.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/authenticated_media.dart';
import '../../../core/chat/chat_controller.dart';
import '../../../core/config/app_config.dart';
import '../../../core/music/music_playback_controller.dart';
import '../../../core/music/music_room.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../core/widgets/app_page_header.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/love_background.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/models.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.chat,
    required this.auth,
    required this.toast,
    this.initialConversationId,
  });

  final ChatController chat;
  final AuthController auth;
  final ToastController toast;
  final String? initialConversationId;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final text = TextEditingController();
  final name = TextEditingController();
  final messagesScroll = ScrollController();
  bool sending = false;
  bool showMobileConversationList = true;
  String? _lastScrollSignature;
  String? _lastScrolledConversationId;

  @override
  void initState() {
    super.initState();
    text.addListener(_handleTypingChanged);
    Future.microtask(() async {
      try {
        widget.chat.clearActiveConversation();
        await widget.chat.bootstrap();
        await widget.chat.refreshConversations();
        final conversationId = widget.initialConversationId;
        if (conversationId != null) {
          await widget.chat.openConversation(conversationId);
          if (mounted) setState(() => showMobileConversationList = false);
        }
      } catch (error) {
        widget.toast.error(error.toString());
      }
    });
  }

  @override
  void dispose() {
    widget.chat.updateTyping('', senderName: _senderName);
    text.removeListener(_handleTypingChanged);
    text.dispose();
    name.dispose();
    messagesScroll.dispose();
    super.dispose();
  }

  void _handleTypingChanged() {
    widget.chat.updateTyping(text.text, senderName: _senderName);
  }

  void _scheduleScrollToBottom() {
    final chat = widget.chat;
    final conversationId = chat.active?.id;
    if (conversationId == null || chat.loading) return;
    final lastMessageId =
        chat.messages.isEmpty ? 'empty' : chat.messages.last.id;
    final signature = '$conversationId:${chat.messages.length}:$lastMessageId';
    if (_lastScrollSignature == signature) return;

    final animate = _lastScrolledConversationId == conversationId;
    _lastScrollSignature = signature;
    _lastScrolledConversationId = conversationId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !messagesScroll.hasClients) return;
      final end = messagesScroll.position.minScrollExtent;
      if (animate) {
        messagesScroll.animateTo(
          end,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      } else {
        messagesScroll.jumpTo(end);
      }
    });
  }

  Future<void> _sendText() async {
    setState(() => sending = true);
    try {
      await widget.chat.sendText(text.text, senderName: _senderName);
      text.clear();
    } catch (error) {
      widget.toast.error(error.toString());
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> _sendImage() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file == null) return;
    setState(() => sending = true);
    try {
      await widget.chat.sendMedia(text.text, file, senderName: _senderName);
      text.clear();
      widget.toast.backendSuccess(widget.chat.repository.takeMessage());
    } catch (error) {
      widget.toast.error(error.toString());
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> _sendSticker(String sticker) async {
    setState(() => sending = true);
    try {
      await widget.chat.sendSticker(sticker, senderName: _senderName);
    } catch (error) {
      widget.toast.error(error.toString());
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  void _insertEmoji(String emoji) {
    final selection = text.selection;
    final start = selection.isValid ? selection.start : text.text.length;
    final end = selection.isValid ? selection.end : text.text.length;
    final value = text.text.replaceRange(start, end, emoji);
    text.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
  }

  void _openEmojiPanel() {
    showAppSheet<void>(
      context: context,
      builder: (sheetContext) => _EmojiStickerSheet(
        onEmoji: (emoji) {
          _insertEmoji(emoji);
          Navigator.of(sheetContext).pop();
        },
        onSticker: (sticker) {
          Navigator.of(sheetContext).pop();
          _sendSticker(sticker);
        },
      ),
    );
  }

  String get _senderName {
    final user = widget.auth.user;
    if (user != null) {
      final displayName = user.name?.trim();
      return displayName?.isNotEmpty == true ? displayName! : user.email;
    }
    return name.text.trim();
  }

  Future<void> _editMessage(ChatMessage message) async {
    final value = await showAppSheet<String>(
      context: context,
      builder: (_) => _EditMessageSheet(initialText: message.text ?? ''),
    );
    if (value == null || !mounted) return;
    try {
      await widget.chat.editMessage(message, value);
      widget.toast.backendSuccess(widget.chat.repository.takeMessage());
    } catch (error) {
      widget.toast.error(error.toString());
    }
  }

  Future<void> _deleteMessage(ChatMessage message) async {
    final confirmed = await showAppSheet<bool>(
      context: context,
      builder: (sheetContext) => SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppSheetHeader(
              title: 'Apagar mensagem?',
              subtitle: 'Ela continuará aparecendo como mensagem apagada.',
              icon: FamilyIcons.deleteOutline,
            ),
            const SizedBox(height: 20),
            AppSheetActions(
              onCancel: () => Navigator.pop(sheetContext, false),
              onSave: () => Navigator.pop(sheetContext, true),
              saveLabel: 'Apagar',
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.chat.deleteMessage(message);
      widget.toast.backendSuccess(widget.chat.repository.takeMessage());
    } catch (error) {
      widget.toast.error(error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return ListenableBuilder(
      listenable: widget.chat,
      builder: (context, _) {
        _scheduleScrollToBottom();
        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 820;
            final sidebar = _ConversationList(
              chat: widget.chat,
              auth: widget.auth,
              showHeader: false,
            );
            final messages = _MessagePane(
              chat: widget.chat,
              auth: widget.auth,
              name: name,
              text: text,
              messagesScroll: messagesScroll,
              sending: sending,
              onSendText: _sendText,
              onSendImage: _sendImage,
              onOpenEmojiPanel: _openEmojiPanel,
              onEditMessage: _editMessage,
              onDeleteMessage: _deleteMessage,
              onReplyMessage: widget.chat.setReply,
              compact: !wide,
              showHeader: wide,
            );

            if (!wide) {
              final mobileContent = showMobileConversationList
                  ? LoveBackground(
                      child: _ConversationList(
                        chat: widget.chat,
                        auth: widget.auth,
                        onConversationSelected: _openMobileConversation,
                      ),
                    )
                  : LoveBackground(
                      child: Column(
                        children: [
                          AppPageHeader(
                            title: widget.chat.active?.type == 'global'
                                ? 'Chat'
                                : widget.chat.active?.title ?? 'Chat',
                            subtitle: null,
                            icon: FamilyIcons.chatBubbleOutline,
                          ),
                          Expanded(child: messages),
                        ],
                      ),
                    );
              return PopScope(
                canPop: showMobileConversationList,
                onPopInvokedWithResult: (didPop, _) {
                  if (!didPop && !showMobileConversationList) {
                    _showMobileConversationList();
                  }
                },
                child: mobileContent,
              );
            }

            return Container(
              color: palette.bgStart,
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 112),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AppPageHeader(
                        title: 'Conversas',
                        subtitle: 'Conversas da família.',
                        icon: FamilyIcons.chatBubbleOutline,
                        showBackButton: false,
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: palette.card,
                            border: Border.all(color: palette.border),
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: [
                              BoxShadow(
                                color: palette.primary.withValues(alpha: .08),
                                blurRadius: 18,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Row(
                              children: [
                                SizedBox(width: 330, child: sidebar),
                                VerticalDivider(
                                  width: 1,
                                  color: palette.border,
                                ),
                                Expanded(child: messages),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openMobileConversation(ChatConversation conversation) {
    setState(() => showMobileConversationList = false);
    widget.chat
        .loadMessages(conversation)
        .catchError((error) => widget.toast.error(error.toString()));
  }

  void _showMobileConversationList() {
    widget.chat.updateTyping('', senderName: _senderName);
    setState(() => showMobileConversationList = true);
  }
}

class _EditMessageSheet extends StatefulWidget {
  const _EditMessageSheet({required this.initialText});

  final String initialText;

  @override
  State<_EditMessageSheet> createState() => _EditMessageSheetState();
}

class _EditMessageSheetState extends State<_EditMessageSheet> {
  late final TextEditingController controller =
      TextEditingController(text: widget.initialText);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _save() {
    final value = controller.text.trim();
    if (value.isNotEmpty) Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 520,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppSheetHeader(
            title: 'Editar mensagem',
            icon: FamilyIcons.editOutlined,
          ),
          const SizedBox(height: 18),
          FamilyTextField(
            controller: controller,
            autofocus: true,
            minLines: 2,
            maxLines: 6,
            decoration: const InputDecoration(labelText: 'Mensagem'),
            textInputAction: TextInputAction.newline,
          ),
          const SizedBox(height: 18),
          AppSheetActions(
            onCancel: () => Navigator.pop(context),
            onSave: _save,
          ),
        ],
      ),
    );
  }
}

enum _ConversationFilter { all, unread, favorites }

class _ConversationList extends StatefulWidget {
  const _ConversationList({
    required this.chat,
    required this.auth,
    this.onConversationSelected,
    this.showHeader = true,
  });

  final ChatController chat;
  final AuthController auth;
  final ValueChanged<ChatConversation>? onConversationSelected;
  final bool showHeader;

  @override
  State<_ConversationList> createState() => _ConversationListState();
}

class _ConversationListState extends State<_ConversationList> {
  static const _favoritesPrefix = 'chat.favorite-conversations.';

  _ConversationFilter filter = _ConversationFilter.all;
  Set<String> favorites = const {};
  late final TextEditingController searchController;
  String searchQuery = '';

  String get _favoritesKey =>
      '$_favoritesPrefix${widget.auth.user?.id ?? 'anonymous'}';

  @override
  void initState() {
    super.initState();
    searchController = TextEditingController();
    searchController.addListener(() {
      setState(() => searchQuery = searchController.text.trim().toLowerCase());
    });
    _loadFavorites();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFavorites() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      favorites = preferences.getStringList(_favoritesKey)?.toSet() ?? {};
    });
  }

  Future<void> _toggleFavorite(String conversationId) async {
    final updated = {...favorites};
    if (!updated.add(conversationId)) updated.remove(conversationId);
    setState(() => favorites = updated);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_favoritesKey, updated.toList());
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final conversations = widget.chat.conversations.where((conversation) {
      final matchesFilter = switch (filter) {
        _ConversationFilter.all => true,
        _ConversationFilter.unread => conversation.unreadCount > 0,
        _ConversationFilter.favorites => favorites.contains(conversation.id),
      };
      final title = conversation.type == 'global' ? 'Chat' : conversation.title;
      return matchesFilter &&
          (searchQuery.isEmpty || title.toLowerCase().contains(searchQuery));
    }).toList()
      ..sort((a, b) {
        final aFavorite = favorites.contains(a.id);
        final bFavorite = favorites.contains(b.id);
        if (aFavorite != bFavorite) return aFavorite ? -1 : 1;
        return 0;
      });
    return Column(
      children: [
        if (widget.showHeader)
          const AppPageHeader(
            title: 'Conversas',
            icon: FamilyIcons.chatBubbleOutline,
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(14, widget.showHeader ? 12 : 14, 14, 10),
          child: FamilyTextField(
            controller: searchController,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Pesquisar conversas',
              prefixIcon: const Icon(FamilyIcons.searchRounded),
              suffixIcon: searchQuery.isEmpty
                  ? null
                  : IconButton(
                      onPressed: searchController.clear,
                      icon: const Icon(FamilyIcons.closeRounded),
                      tooltip: 'Limpar pesquisa',
                    ),
              isDense: true,
              filled: true,
              fillColor: palette.primary.withValues(alpha: .07),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          child: Row(
            children: [
              _ConversationFilterChip(
                label: 'Todas',
                selected: filter == _ConversationFilter.all,
                onSelected: () =>
                    setState(() => filter = _ConversationFilter.all),
              ),
              const SizedBox(width: 8),
              _ConversationFilterChip(
                label: 'Não lidas',
                selected: filter == _ConversationFilter.unread,
                onSelected: () =>
                    setState(() => filter = _ConversationFilter.unread),
              ),
              const SizedBox(width: 8),
              _ConversationFilterChip(
                label: 'Favoritos',
                selected: filter == _ConversationFilter.favorites,
                onSelected: () =>
                    setState(() => filter = _ConversationFilter.favorites),
              ),
            ],
          ),
        ),
        if (widget.chat.errorMessage != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(widget.chat.errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        Expanded(
          child: widget.chat.loading && widget.chat.conversations.isEmpty
              ? const _ConversationSkeleton()
              : conversations.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Text(
                          searchQuery.isNotEmpty
                              ? 'Nenhuma conversa encontrada.'
                              : filter == _ConversationFilter.unread
                                  ? 'Nenhuma conversa não lida.'
                                  : 'Nenhuma conversa favorita.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: palette.muted),
                        ),
                      ),
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: conversations.length,
                      separatorBuilder: (_, __) =>
                          Divider(height: 1, color: palette.border),
                      itemBuilder: (context, index) {
                        final conversation = conversations[index];
                        final selected =
                            widget.chat.active?.id == conversation.id;
                        return _ConversationListItem(
                          conversation: conversation,
                          selected: selected,
                          favorite: favorites.contains(conversation.id),
                          onToggleFavorite: () =>
                              _toggleFavorite(conversation.id),
                          onTap: () {
                            final handler = widget.onConversationSelected;
                            if (handler != null) {
                              handler(conversation);
                              return;
                            }
                            widget.chat
                                .loadMessages(conversation)
                                .catchError((error) => null);
                          },
                        );
                      },
                    ),
        ),
      ],
    );
  }
}

class _ConversationFilterChip extends StatelessWidget {
  const _ConversationFilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Material(
      color:
          selected ? palette.primary : palette.primary.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onSelected,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? palette.onPrimary : palette.foreground,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}

class _ConversationListItem extends StatelessWidget {
  const _ConversationListItem({
    required this.conversation,
    required this.selected,
    required this.favorite,
    required this.onTap,
    required this.onToggleFavorite,
  });

  final ChatConversation conversation;
  final bool selected;
  final bool favorite;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final title = conversation.type == 'global' ? 'Chat' : conversation.title;
    final subtitle = conversation.type == 'global'
        ? 'Todos podem conversar'
        : 'Conversa privada';
    return Material(
      color: selected
          ? palette.primary.withValues(alpha: .08)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 84,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                _ConversationAvatar(conversation: conversation, size: 52),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.foreground,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    InkResponse(
                      onTap: onToggleFavorite,
                      radius: 18,
                      child: Icon(
                        favorite
                            ? FamilyIcons.starRounded
                            : FamilyIcons.starOutlineRounded,
                        color: favorite ? palette.primary : palette.muted,
                        size: 20,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (conversation.unreadCount > 0)
                      _UnreadBadge(count: conversation.unreadCount)
                    else
                      const SizedBox(height: 24),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MessagePane extends StatelessWidget {
  const _MessagePane({
    required this.chat,
    required this.auth,
    required this.name,
    required this.text,
    required this.messagesScroll,
    required this.sending,
    required this.onSendText,
    required this.onSendImage,
    required this.onOpenEmojiPanel,
    required this.onEditMessage,
    required this.onDeleteMessage,
    required this.onReplyMessage,
    required this.compact,
    this.showHeader = true,
  });

  final ChatController chat;
  final AuthController auth;
  final TextEditingController name;
  final TextEditingController text;
  final ScrollController messagesScroll;
  final bool sending;
  final VoidCallback onSendText;
  final VoidCallback onSendImage;
  final VoidCallback onOpenEmojiPanel;
  final ValueChanged<ChatMessage> onEditMessage;
  final ValueChanged<ChatMessage> onDeleteMessage;
  final ValueChanged<ChatMessage> onReplyMessage;
  final bool compact;
  final bool showHeader;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final active = chat.active;
    if (active == null) {
      return Center(
        child: Text(
          'Escolha uma conversa para começar.',
          style: TextStyle(color: palette.muted, fontWeight: FontWeight.w700),
        ),
      );
    }
    return Column(
      children: [
        if (showHeader) ...[
          Container(
            height: compact ? 64 : 72,
            padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 18),
            color:
                compact ? palette.primary.withValues(alpha: .08) : palette.card,
            child: Row(
              children: [
                _ConversationAvatar(
                  conversation: active,
                  size: 42,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(active.type == 'global' ? 'Chat' : active.title,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w900)),
                      if (!compact)
                        Text(
                          active.type == 'global'
                              ? 'Conversa aberta para todos'
                              : 'Conversa entre pessoas logadas',
                          style: TextStyle(color: palette.muted),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        Builder(
          builder: (context) {
            final music = MusicScope.maybeOf(context);
            final user = auth.user;
            final canAccessPlaylist =
                user != null && (user.isAdmin || user.canAccess('playlist'));
            if (music == null || !music.isPlaying || !canAccessPlaylist) {
              return const SizedBox.shrink();
            }
            return _ChatListeningBanner(
              music: music,
              isMe: music.room.updatedBy == user.id,
              onTap: () => context.push('/playlist'),
            );
          },
        ),
        if (chat.typingUsers.isNotEmpty)
          _TypingIndicator(names: chat.typingUsers.values.toList()),
        Expanded(
          child: chat.loading
              ? const _MessagesSkeleton()
              : ListView.builder(
                  controller: messagesScroll,
                  reverse: true,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    compact ? 4 : 8,
                    16,
                    compact ? 4 : 8,
                    16,
                  ),
                  itemCount: chat.messages.length,
                  itemBuilder: (context, index) {
                    final message =
                        chat.messages[chat.messages.length - 1 - index];
                    final previousIndex = chat.messages.length - 1 - index - 1;
                    final previous = previousIndex >= 0
                        ? chat.messages[previousIndex]
                        : null;
                    final showDay = previous == null ||
                        !_isSameDay(previous.at, message.at);
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (showDay) _DayDivider(date: message.at),
                        _MessageBubble(
                          message: message,
                          isMine: _isMine(message, auth.user),
                          currentUser: auth.user,
                          compact: compact,
                          onEdit: () => onEditMessage(message),
                          onDelete: () => onDeleteMessage(message),
                          onReply: () => onReplyMessage(message),
                        ),
                      ],
                    );
                  },
                ),
        ),
        if (auth.user == null)
          Padding(
            padding:
                EdgeInsets.fromLTRB(compact ? 10 : 14, 8, compact ? 10 : 14, 0),
            child: FamilyTextField(
              controller: name,
              decoration: const InputDecoration(
                labelText: 'Seu nome',
                prefixIcon: Icon(FamilyIcons.badgeOutlined),
              ),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => onSendText(),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? 8 : 14,
            8,
            compact ? 8 : 14,
            compact ? 10 : 14,
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: sending ? null : onOpenEmojiPanel,
                icon: const Icon(FamilyIcons.sentimentSatisfiedAltOutlined),
                tooltip: 'Emojis e figurinhas',
              ),
              IconButton(
                onPressed: sending ? null : onSendImage,
                icon: const Icon(FamilyIcons.imageOutlined),
                tooltip: 'Enviar imagem',
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (chat.replyingTo != null)
                      _ReplyComposerPreview(
                        message: chat.replyingTo!,
                        onCancel: chat.clearReply,
                      ),
                    Focus(
                      onKeyEvent: (_, event) {
                        if (event is! KeyDownEvent ||
                            event.logicalKey != LogicalKeyboardKey.enter) {
                          return KeyEventResult.ignored;
                        }
                        if (HardwareKeyboard.instance.isShiftPressed) {
                          return KeyEventResult.ignored;
                        }
                        if (!sending && text.text.trim().isNotEmpty) {
                          onSendText();
                        }
                        return KeyEventResult.handled;
                      },
                      child: FamilyTextField(
                        controller: text,
                        minLines: 1,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          hintText: 'Escreva uma mensagem...',
                          isDense: true,
                        ),
                        textInputAction: TextInputAction.newline,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: compact ? 6 : 8),
              FamilyFilledButton(
                style: compact
                    ? FilledButton.styleFrom(
                        shape: const CircleBorder(),
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(40, 40),
                        fixedSize: const Size(40, 40),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      )
                    : null,
                onPressed: sending ? null : onSendText,
                child: sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: SkeletonBox(height: 18, borderRadius: 9),
                      )
                    : const Icon(FamilyIcons.send),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = count > 99 ? '99+' : count.toString();
    return Container(
      constraints: const BoxConstraints(
        minWidth: 24,
        maxHeight: 24,
        minHeight: 24,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: palette.primary,
        borderRadius: BorderRadius.circular(999),
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        style: TextStyle(
          color: palette.onPrimary,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _TypingIndicator extends StatelessWidget {
  const _TypingIndicator({required this.names});

  final List<String> names;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final label = names.length == 1
        ? '${names.first} está digitando...'
        : '${names.length} pessoas estão digitando...';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      color: palette.primary.withValues(alpha: .06),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: palette.primary,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ReplyComposerPreview extends StatelessWidget {
  const _ReplyComposerPreview({
    required this.message,
    required this.onCancel,
  });

  final ChatMessage message;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
      decoration: BoxDecoration(
        color: palette.primary.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(8),
        border: Border(left: BorderSide(color: palette.primary, width: 3)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ReplyText(
              senderName: message.senderName,
              preview: _messagePreview(message),
            ),
          ),
          IconButton(
            onPressed: onCancel,
            icon: const Icon(FamilyIcons.close),
            tooltip: 'Cancelar resposta',
          ),
        ],
      ),
    );
  }
}

class _ReplyPreview extends StatelessWidget {
  const _ReplyPreview({required this.reply});

  final ChatMessageReply reply;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: palette.primary.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(8),
        border: Border(left: BorderSide(color: palette.primary, width: 3)),
      ),
      child: _ReplyText(senderName: reply.senderName, preview: reply.preview),
    );
  }
}

class _ReplyText extends StatelessWidget {
  const _ReplyText({
    required this.senderName,
    required this.preview,
  });

  final String senderName;
  final String preview;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          senderName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: palette.primary,
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          preview,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: palette.muted, fontSize: 12, height: 1.25),
        ),
      ],
    );
  }
}

String _messagePreview(ChatMessage message) {
  final text = message.text?.trim();
  if (text?.isNotEmpty == true) return text!;
  if (message.mediaType == 'sticker') return message.mediaUrl ?? 'Figurinha';
  if (message.mediaType == 'music') return 'Música compartilhada';
  if (message.mediaUrl?.isNotEmpty == true) return 'Mídia';
  return 'Mensagem';
}

class _MessageBubble extends StatefulWidget {
  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.currentUser,
    required this.compact,
    required this.onEdit,
    required this.onDelete,
    required this.onReply,
  });

  final ChatMessage message;
  final bool isMine;
  final AppUser? currentUser;
  final bool compact;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onReply;

  @override
  State<_MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends State<_MessageBubble> {
  static const double _replyDragTrigger = 56;
  static const double _replyDragLimit = 72;

  double _dragOffset = 0;

  void _handleDragUpdate(DragUpdateDetails details) {
    if (widget.message.deletedAt != null) return;
    final next = (_dragOffset + details.delta.dx)
        .clamp(-_replyDragLimit, _replyDragLimit)
        .toDouble();
    if (next == _dragOffset) return;
    setState(() => _dragOffset = next);
  }

  void _handleDragEnd() {
    final shouldReply = _dragOffset.abs() >= _replyDragTrigger;
    setState(() => _dragOffset = 0);
    if (shouldReply) {
      HapticFeedback.selectionClick();
      widget.onReply();
    }
  }

  void _handleDragCancel() {
    if (_dragOffset == 0) return;
    setState(() => _dragOffset = 0);
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final isSticker = widget.message.mediaType == 'sticker';
    final isMusic = widget.message.mediaType == 'music';
    final isDeleted = widget.message.deletedAt != null;
    final wasRead =
        widget.message.readBy.any((id) => id != widget.message.senderId);
    final wasDelivered =
        widget.message.deliveredBy.any((id) => id != widget.message.senderId);
    final hasText = widget.message.text?.isNotEmpty == true;
    final hasMedia = !isSticker && !isMusic && widget.message.mediaUrl != null;
    final textOnly = hasText &&
        !isDeleted &&
        !isSticker &&
        !isMusic &&
        widget.message.mediaUrl == null;
    final meta = _MessageMeta(
      edited: widget.message.editedAt != null,
      time: _timeLabel(widget.message.at),
      isMine: widget.isMine,
      wasRead: wasRead,
      wasDelivered: wasDelivered,
    );
    final canManage = widget.isMine && !isDeleted;
    final replyProgress =
        (_dragOffset.abs() / _replyDragTrigger).clamp(0.0, 1.0).toDouble();
    final replyAlignment =
        _dragOffset < 0 ? Alignment.centerRight : Alignment.centerLeft;
    final bubble = Flexible(
      fit: FlexFit.loose,
      child: Stack(
        alignment: replyAlignment,
        children: [
          if (!isDeleted)
            Positioned.fill(
              child: Opacity(
                opacity: replyProgress,
                child: Align(
                  alignment: replyAlignment,
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: palette.primary.withValues(alpha: .12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      FamilyIcons.reply,
                      size: 19,
                      color: palette.primary,
                    ),
                  ),
                ),
              ),
            ),
          AnimatedSlide(
            offset: Offset(_dragOffset / 260, 0),
            duration: _dragOffset == 0
                ? const Duration(milliseconds: 170)
                : Duration.zero,
            curve: Curves.easeOutCubic,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: _handleDragUpdate,
              onHorizontalDragEnd: (_) => _handleDragEnd(),
              onHorizontalDragCancel: _handleDragCancel,
              onTap: canManage && textOnly
                  ? () => _openMessageActions(context, canEdit: hasText)
                  : null,
              onDoubleTap: canManage
                  ? () => _openMessageActions(context, canEdit: hasText)
                  : null,
              onLongPress: () => _openMessageActions(context, canEdit: hasText),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: isSticker
                      ? Colors.transparent
                      : widget.isMine
                          ? palette.primary.withValues(alpha: .18)
                          : palette.card,
                  border: Border.all(
                    color: isSticker
                        ? Colors.transparent
                        : widget.isMine
                            ? palette.primary.withValues(alpha: .24)
                            : palette.border,
                  ),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(widget.isMine ? 16 : 5),
                    bottomRight: Radius.circular(widget.isMine ? 5 : 16),
                  ),
                  boxShadow: widget.compact && !isSticker
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: .04),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: _MessageBubbleContent(
                  message: widget.message,
                  isMine: widget.isMine,
                  compact: widget.compact,
                  isSticker: isSticker,
                  isMusic: isMusic,
                  isDeleted: isDeleted,
                  textOnly: textOnly,
                  hasText: hasText,
                  hasMedia: hasMedia,
                  meta: meta,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final avatar = _MessageAvatar(
      name: widget.isMine
          ? (widget.currentUser?.name?.trim().isNotEmpty == true
              ? widget.currentUser!.name!
              : widget.currentUser?.email ?? widget.message.senderName)
          : widget.message.senderName,
      avatarPath: widget.message.senderAvatarPath ??
          (widget.isMine ? widget.currentUser?.avatarPath : null),
      isMine: widget.isMine,
      compact: widget.compact,
    );

    return Padding(
      padding: EdgeInsets.only(
        left: widget.compact ? 4 : 8,
        right: widget.compact ? 4 : 8,
        bottom: widget.compact ? 10 : 12,
      ),
      child: Row(
        mainAxisAlignment:
            widget.isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: widget.isMine
            ? [
                bubble,
                const SizedBox(width: 7),
                avatar,
              ]
            : [
                avatar,
                const SizedBox(width: 7),
                bubble,
              ],
      ),
    );
  }

  Future<void> _openMessageActions(
    BuildContext context, {
    required bool canEdit,
  }) async {
    final action = await showAppSheet<_MessageAction>(
      context: context,
      builder: (sheetContext) => _MessageActionsSheet(
        canEdit: canEdit,
        isMine: widget.isMine,
      ),
    );
    if (action == _MessageAction.reply) {
      widget.onReply();
    } else if (action == _MessageAction.edit) {
      widget.onEdit();
    } else if (action == _MessageAction.delete) {
      widget.onDelete();
    } else if (action == _MessageAction.info && context.mounted) {
      showAppSheet<void>(
        context: context,
        builder: (_) => _MessageInfoSheet(
          message: widget.message,
          isMine: widget.isMine,
          wasRead:
              widget.message.readBy.any((id) => id != widget.message.senderId),
        ),
      );
    }
  }
}

class _MessageBubbleContent extends StatelessWidget {
  const _MessageBubbleContent({
    required this.message,
    required this.isMine,
    required this.compact,
    required this.isSticker,
    required this.isMusic,
    required this.isDeleted,
    required this.textOnly,
    required this.hasText,
    required this.hasMedia,
    required this.meta,
  });

  final ChatMessage message;
  final bool isMine;
  final bool compact;
  final bool isSticker;
  final bool isMusic;
  final bool isDeleted;
  final bool textOnly;
  final bool hasText;
  final bool hasMedia;
  final Widget meta;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final maxWidth = isDeleted
        ? (compact ? 210.0 : 250.0)
        : isMusic
            ? (compact ? 300.0 : 340.0)
            : hasMedia
                ? (compact ? 340.0 : 680.0)
                : (compact ? 330.0 : 620.0);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          compact ? 10 : 12,
          compact ? 8 : 12,
          compact ? 10 : 12,
          compact ? 7 : 12,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isMine && !isDeleted)
              Text(
                message.senderName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            if (!isDeleted && message.replyToMessage != null) ...[
              SizedBox(height: isMine ? 0 : 5),
              _ReplyPreview(reply: message.replyToMessage!),
              const SizedBox(height: 6),
            ],
            if (isDeleted)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    FamilyIcons.blockOutlined,
                    size: 15,
                    color: palette.muted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Mensagem apagada',
                    style: TextStyle(
                      color: palette.muted,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              )
            else if (isSticker && message.mediaUrl != null) ...[
              SizedBox(height: isMine ? 0 : 4),
              Text(
                message.mediaUrl!,
                style: TextStyle(fontSize: compact ? 72 : 92, height: 1),
              ),
            ] else if (isMusic) ...[
              SizedBox(height: isMine ? 0 : 6),
              _SharedMusicCard(
                payload: MusicSharePayload.tryDecode(message.mediaUrl),
                compact: compact,
              ),
            ] else if (message.mediaUrl != null) ...[
              SizedBox(height: isMine ? 0 : 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  onTap: () =>
                      _openImagePreview(context, _mediaUrl(message.mediaUrl!)),
                  child: Image.network(
                    _mediaUrl(message.mediaUrl!),
                    headers: authenticatedMediaHeaders(),
                    cacheWidth: 960,
                    height: compact ? 260 : 360,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return SkeletonBox(
                        height: compact ? 260 : 360,
                        borderRadius: 8,
                      );
                    },
                    errorBuilder: (_, __, ___) => SizedBox(
                      height: compact ? 180 : 240,
                      child: const Center(
                        child: Icon(FamilyIcons.brokenImageOutlined, size: 38),
                      ),
                    ),
                  ),
                ),
              ),
            ],
            if (textOnly) ...[
              _TextMessageLine(
                text: message.text!,
                compact: compact,
                meta: meta,
              ),
            ] else if (hasText) ...[
              SizedBox(height: message.mediaUrl == null ? 0 : 6),
              Text(
                message.text!,
                style: TextStyle(height: compact ? 1.28 : 1.35),
              ),
            ],
            if (!textOnly && !isSticker) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: meta,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChatListeningBanner extends StatelessWidget {
  const _ChatListeningBanner({
    required this.music,
    required this.isMe,
    required this.onTap,
  });

  final MusicPlaybackController music;
  final bool isMe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final room = music.room;
    final who = isMe
        ? 'Você'
        : (room.updatedByName?.trim().isNotEmpty == true
            ? room.updatedByName!.trim()
            : 'Alguém');
    final title = room.title ?? 'uma música';
    return Material(
      color: palette.primary.withValues(alpha: .08),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
          child: Row(
            children: [
              Icon(
                Icons.graphic_eq_rounded,
                color: palette.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$who está ouvindo $title com a família',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.primary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      'Toque para entrar na escuta',
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(FamilyIcons.chevronRight, color: palette.primary, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _SharedMusicCard extends StatelessWidget {
  const _SharedMusicCard({required this.payload, required this.compact});

  final MusicSharePayload? payload;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final data = payload;
    final music = MusicScope.maybeOf(context);
    final listening = data != null &&
        music != null &&
        music.isPlaying &&
        music.room.itemId == data.itemId;
    if (data == null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(FamilyIcons.musicNoteOutlined, color: palette.primary),
          const SizedBox(width: 8),
          const Text(
            'Música compartilhada',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ],
      );
    }
    final thumbnail = data.thumbnailUrl?.isNotEmpty == true
        ? data.thumbnailUrl!
        : (data.youtubeId.isNotEmpty
            ? youtubeThumbnailUrl(data.youtubeId)
            : '');
    return Material(
      color: palette.primary.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push(
          '/playlist?track=${Uri.encodeQueryComponent(data.itemId)}',
        ),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: palette.primary.withValues(alpha: .22),
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: compact ? 58 : 68,
                  height: compact ? 58 : 68,
                  child: thumbnail.isEmpty
                      ? ColoredBox(
                          color: palette.primary.withValues(alpha: .12),
                          child: Icon(
                            FamilyIcons.musicNoteOutlined,
                            color: palette.primary,
                          ),
                        )
                      : Image.network(
                          thumbnail,
                          cacheWidth: 160,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => ColoredBox(
                            color: palette.primary.withValues(alpha: .12),
                            child: Icon(
                              FamilyIcons.musicNoteOutlined,
                              color: palette.primary,
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MÚSICA DA PLAYLIST',
                      style: TextStyle(
                        color: palette.primary,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: .5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      data.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      data.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          listening
                              ? Icons.graphic_eq_rounded
                              : Icons.play_circle_fill_rounded,
                          size: 17,
                          color: palette.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          listening
                              ? 'Alguém ouvindo agora'
                              : 'Ouvir com a família',
                          style: TextStyle(
                            color: palette.primary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayDivider extends StatelessWidget {
  const _DayDivider({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 4),
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.card.withValues(alpha: .88),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: palette.border),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              _dayLabel(date),
              style: TextStyle(
                color: palette.muted,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TextMessageLine extends StatelessWidget {
  const _TextMessageLine({
    required this.text,
    required this.compact,
    required this.meta,
  });

  final String text;
  final bool compact;
  final Widget meta;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 8,
      runSpacing: 2,
      children: [
        Text(
          text,
          style: TextStyle(height: compact ? 1.28 : 1.35),
        ),
        meta,
      ],
    );
  }
}

class _MessageMeta extends StatelessWidget {
  const _MessageMeta({
    required this.edited,
    required this.time,
    required this.isMine,
    required this.wasRead,
    required this.wasDelivered,
  });

  final bool edited;
  final String time;
  final bool isMine;
  final bool wasRead;
  final bool wasDelivered;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (edited) ...[
          Text('editada', style: TextStyle(fontSize: 11, color: palette.muted)),
          const SizedBox(width: 4),
        ],
        Text(time, style: TextStyle(fontSize: 11, color: palette.muted)),
        if (isMine) ...[
          const SizedBox(width: 3),
          Icon(
            wasRead || wasDelivered ? FamilyIcons.doneAll : FamilyIcons.done,
            size: 16,
            color: wasRead || wasDelivered ? palette.primary : palette.muted,
          ),
        ],
      ],
    );
  }
}

class _EmojiStickerSheet extends StatelessWidget {
  const _EmojiStickerSheet({
    required this.onEmoji,
    required this.onSticker,
  });

  final ValueChanged<String> onEmoji;
  final ValueChanged<String> onSticker;

  static const emojis = [
    '😀',
    '😂',
    '🥰',
    '😍',
    '😊',
    '😉',
    '🥹',
    '😘',
    '😋',
    '😎',
    '🤩',
    '🥳',
    '😭',
    '😡',
    '🤔',
    '🫶',
    '👍',
    '👏',
    '🙏',
    '💪',
    '❤️',
    '💕',
    '💖',
    '💘',
    '🌸',
    '🌹',
    '✨',
    '🎉',
    '🔥',
    '⭐',
    '☀️',
    '🌙',
  ];

  static const stickers = [
    '🥰',
    '😂',
    '😭',
    '😡',
    '🥳',
    '🤩',
    '🫶',
    '❤️',
    '💐',
    '🌹',
    '🎉',
    '🔥',
  ];

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return SizedBox(
      width: 520,
      child: DefaultTabController(
        length: 2,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppSheetHeader(
              title: 'Emojis e figurinhas',
              subtitle: 'Escolha um emoji ou envie uma figurinha.',
              icon: FamilyIcons.sentimentSatisfiedAltOutlined,
            ),
            const SizedBox(height: 12),
            TabBar(
              tabs: const [
                Tab(
                    icon: Icon(FamilyIcons.emojiEmotionsOutlined),
                    text: 'Emojis'),
                Tab(
                    icon: Icon(FamilyIcons.stickyNote2Outlined),
                    text: 'Figurinhas'),
              ],
              labelColor: palette.primary,
              indicatorColor: palette.primary,
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 280,
              child: TabBarView(
                children: [
                  GridView.builder(
                    padding: const EdgeInsets.all(4),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 8,
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                    ),
                    itemCount: emojis.length,
                    itemBuilder: (_, index) => _EmojiButton(
                      emoji: emojis[index],
                      onTap: () => onEmoji(emojis[index]),
                    ),
                  ),
                  GridView.builder(
                    padding: const EdgeInsets.all(6),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                    ),
                    itemCount: stickers.length,
                    itemBuilder: (_, index) => _StickerButton(
                      sticker: stickers[index],
                      onTap: () => onSticker(stickers[index]),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmojiButton extends StatelessWidget {
  const _EmojiButton({required this.emoji, required this.onTap});

  final String emoji;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Center(
        child: Text(emoji, style: const TextStyle(fontSize: 27)),
      ),
    );
  }
}

class _StickerButton extends StatelessWidget {
  const _StickerButton({required this.sticker, required this.onTap});

  final String sticker;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.primary.withValues(alpha: .07),
          border: Border.all(color: palette.border),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Text(sticker, style: const TextStyle(fontSize: 52)),
        ),
      ),
    );
  }
}

class _MessageAvatar extends StatelessWidget {
  const _MessageAvatar({
    required this.name,
    required this.avatarPath,
    required this.isMine,
    required this.compact,
  });

  final String name;
  final String? avatarPath;
  final bool isMine;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final size = compact ? 30.0 : 34.0;
    final initial = _initialFor(name);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isMine
            ? palette.primary.withValues(alpha: .18)
            : palette.primaryDark.withValues(alpha: .13),
        shape: BoxShape.circle,
        border: Border.all(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: avatarPath?.isNotEmpty == true
          ? Image.network(
              _avatarUrl(avatarPath!),
              headers: authenticatedMediaHeaders(),
              cacheWidth: 128,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Text(
                initial,
                style: TextStyle(
                  color: palette.primary,
                  fontWeight: FontWeight.w900,
                  fontSize: compact ? 12 : 13,
                ),
              ),
            )
          : Text(
              initial,
              style: TextStyle(
                color: palette.primary,
                fontWeight: FontWeight.w900,
                fontSize: compact ? 12 : 13,
              ),
            ),
    );
  }
}

class _ConversationAvatar extends StatelessWidget {
  const _ConversationAvatar({
    required this.conversation,
    required this.size,
  });

  final ChatConversation? conversation;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final isGlobal = conversation?.type == 'global';
    final title = isGlobal ? 'Família' : conversation?.title ?? 'Pessoa';
    final initial = _initialFor(title);
    final avatarPath = conversation?.avatarPath;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.primary.withValues(alpha: .12),
        shape: BoxShape.circle,
        border: Border.all(color: palette.primary.withValues(alpha: .22)),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: isGlobal
          ? AppBrandLogo(
              width: size,
              height: size,
              fit: BoxFit.cover,
            )
          : avatarPath?.isNotEmpty == true
              ? Image.network(
                  _avatarUrl(avatarPath!),
                  headers: authenticatedMediaHeaders(),
                  cacheWidth: 128,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _AvatarInitial(
                    initial: initial,
                    color: palette.primary,
                  ),
                )
              : _AvatarInitial(
                  initial: initial,
                  color: palette.primary,
                ),
    );
  }
}

class _AvatarInitial extends StatelessWidget {
  const _AvatarInitial({required this.initial, required this.color});

  final String initial;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      initial,
      style: TextStyle(
        color: color,
        fontSize: 16,
        fontWeight: FontWeight.w900,
      ),
    );
  }
}

enum _MessageAction { reply, info, edit, delete }

class _MessageActionsSheet extends StatelessWidget {
  const _MessageActionsSheet({required this.canEdit, required this.isMine});

  final bool canEdit;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppSheetHeader(
            title: 'Mensagem',
            subtitle: 'Escolha uma ação para esta mensagem.',
            icon: FamilyIcons.chatBubbleOutline,
          ),
          const SizedBox(height: 12),
          _MessageActionTile(
            icon: FamilyIcons.reply,
            label: 'Responder',
            onTap: () => Navigator.pop(context, _MessageAction.reply),
          ),
          _MessageActionTile(
            icon: FamilyIcons.infoOutline,
            label: 'Informações',
            onTap: () => Navigator.pop(context, _MessageAction.info),
          ),
          if (isMine && canEdit)
            _MessageActionTile(
              icon: FamilyIcons.editOutlined,
              label: 'Editar',
              onTap: () => Navigator.pop(context, _MessageAction.edit),
            ),
          if (isMine)
            _MessageActionTile(
              icon: FamilyIcons.deleteOutline,
              label: 'Apagar',
              destructive: true,
              onTap: () => Navigator.pop(context, _MessageAction.delete),
            ),
        ],
      ),
    );
  }
}

class _MessageActionTile extends StatelessWidget {
  const _MessageActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final color = destructive ? Colors.redAccent : palette.foreground;
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(icon, color: color),
      title: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _MessageInfoSheet extends StatelessWidget {
  const _MessageInfoSheet({
    required this.message,
    required this.isMine,
    required this.wasRead,
  });

  final ChatMessage message;
  final bool isMine;
  final bool wasRead;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 460,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppSheetHeader(
            title: 'Informações',
            subtitle: 'Detalhes desta mensagem.',
            icon: FamilyIcons.infoOutline,
          ),
          const SizedBox(height: 14),
          _MessageInfoRow(
            icon: FamilyIcons.personOutline,
            label: 'Enviada por',
            value: message.senderName,
          ),
          _MessageInfoRow(
            icon: FamilyIcons.scheduleOutlined,
            label: 'Enviada em',
            value: _dateTimeLabel(message.at),
          ),
          if (message.editedAt != null)
            _MessageInfoRow(
              icon: FamilyIcons.editOutlined,
              label: 'Editada em',
              value: _dateTimeLabel(message.editedAt!),
            ),
          if (message.deletedAt != null)
            _MessageInfoRow(
              icon: FamilyIcons.deleteOutline,
              label: 'Apagada em',
              value: _dateTimeLabel(message.deletedAt!),
            ),
          _MessageInfoRow(
            icon: isMine && wasRead ? FamilyIcons.doneAll : FamilyIcons.done,
            label: 'Status',
            value: isMine ? (wasRead ? 'Visualizada' : 'Enviada') : 'Recebida',
          ),
        ],
      ),
    );
  }
}

class _MessageInfoRow extends StatelessWidget {
  const _MessageInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(icon, color: palette.primary, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    color: palette.foreground,
                    fontWeight: FontWeight.w800,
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

String _initialFor(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return '?';
  return trimmed.characters.first.toUpperCase();
}

bool _isMine(ChatMessage message, AppUser? user) {
  if (user == null) return false;
  if (message.senderId == user.id) return true;
  final displayName = user.name?.trim();
  final expected = displayName?.isNotEmpty == true ? displayName! : user.email;
  return message.senderId == null && message.senderName == expected;
}

class _ConversationSkeleton extends StatelessWidget {
  const _ConversationSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(12),
      itemCount: 4,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, __) => const Row(
        children: [
          SkeletonBox(width: 44, height: 44, borderRadius: 999),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 160, height: 16),
                SizedBox(height: 8),
                SkeletonBox(width: 110, height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MessagesSkeleton extends StatelessWidget {
  const _MessagesSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(18),
      children: const [
        Align(
          alignment: Alignment.centerLeft,
          child: SkeletonBox(width: 260, height: 70, borderRadius: 14),
        ),
        SizedBox(height: 14),
        Align(
          alignment: Alignment.centerRight,
          child: SkeletonBox(width: 310, height: 78, borderRadius: 14),
        ),
        SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: SkeletonBox(width: 220, height: 64, borderRadius: 14),
        ),
      ],
    );
  }
}

String _mediaUrl(String url) {
  if (url.startsWith('http')) return url;
  return AppConfig.apiUri('/fotos/file?path=${Uri.encodeQueryComponent(url)}')
      .toString();
}

void _openImagePreview(BuildContext context, String url) {
  showAppSheet<void>(
    context: context,
    builder: (sheetContext) => SizedBox(
      width: 900,
      height: MediaQuery.sizeOf(sheetContext).height * .72,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: ColoredBox(
          color: Colors.black,
          child: InteractiveViewer(
            minScale: .8,
            maxScale: 4,
            child: Center(
              child: Image.network(
                url,
                headers: authenticatedMediaHeaders(),
                cacheWidth: 1600,
                fit: BoxFit.contain,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return const Center(
                    child: SkeletonBox(width: 84, height: 84, borderRadius: 16),
                  );
                },
                errorBuilder: (_, __, ___) => const Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      FamilyIcons.brokenImageOutlined,
                      color: Colors.white,
                      size: 54,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Não foi possível carregar a imagem.',
                      style: TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

String _avatarUrl(String path) {
  return AppConfig.apiUri('/auth/avatar?path=${Uri.encodeQueryComponent(path)}')
      .toString();
}

String _timeLabel(DateTime value) {
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

String _dateTimeLabel(DateTime value) {
  final day = value.day.toString().padLeft(2, '0');
  final month = value.month.toString().padLeft(2, '0');
  final year = value.year.toString();
  return '$day/$month/$year às ${_timeLabel(value)}';
}

String _dayLabel(DateTime value) {
  final now = DateTime.now();
  if (_isSameDay(value, now)) return 'Hoje';
  if (_isSameDay(value, now.subtract(const Duration(days: 1)))) return 'Ontem';
  final day = value.day.toString().padLeft(2, '0');
  final month = value.month.toString().padLeft(2, '0');
  final year = value.year.toString();
  return '$day/$month/$year';
}

bool _isSameDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}
