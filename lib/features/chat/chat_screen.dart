import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'chat_models.dart';
import 'chat_service.dart';

// ==================================================
// COLORES DE MOBILEFITNESS SOCIAL
// ==================================================

Color _chatAccent(BuildContext context) {
  return Theme.of(context).brightness ==
      Brightness.dark
      ? const Color(0xFFC4B1FF)
      : const Color(0xFF7955D9);
}

Color _chatBackground(BuildContext context) {
  return Theme.of(context).brightness ==
      Brightness.dark
      ? const Color(0xFF181827)
      : const Color(0xFFF5F4FC);
}

// ==================================================
// PROTECCION VISUAL DE SESION
// ==================================================

class _ChatSessionGuard extends StatefulWidget {
  final String uid;
  final Widget child;

  const _ChatSessionGuard({
    super.key,
    required this.uid,
    required this.child,
  });

  @override
  State<_ChatSessionGuard> createState() =>
      _ChatSessionGuardState();
}

class _ChatSessionGuardState
    extends State<_ChatSessionGuard> {
  final _auth = FirebaseAuth.instance;

  late final Stream<User?> _session;

  @override
  void initState() {
    super.initState();

    _session = _auth.userChanges();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _session,
      initialData: _auth.currentUser,

      builder: (context, snapshot) {
        final user = snapshot.data;

        final valid =
            !snapshot.hasError &&
                user != null &&
                user.uid == widget.uid &&
                user.emailVerified &&
                _auth.currentUser?.uid == widget.uid &&
                _auth.currentUser?.emailVerified == true;

        if (!valid) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('MobileFitness Social'),
            ),

            body: const _ChatNotice(
              icon: Icons.lock_outline_rounded,
              title: 'SesiÃ³n no disponible',
              description:
              'Inicia sesiÃ³n con una cuenta verificada.',
            ),
          );
        }

        return widget.child;
      },
    );
  }
}

// ==================================================
// PANTALLA PRINCIPAL
// ==================================================

class ChatScreen extends StatelessWidget {
  final WidgetBuilder? legacyBuilder;

  const ChatScreen({
    super.key,
    this.legacyBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null || !user.emailVerified) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('MobileFitness Social'),
        ),

        body: const _ChatNotice(
          icon: Icons.lock_outline_rounded,
          title: 'SesiÃ³n no disponible',
          description:
          'Inicia sesiÃ³n para consultar tus amigos.',
        ),
      );
    }

    return _ChatSessionGuard(
      key: ValueKey(user.uid),
      uid: user.uid,

      child: _ChatInbox(
        uid: user.uid,
        legacyBuilder: legacyBuilder,
      ),
    );
  }
}

// ==================================================
// BANDEJA DE CONVERSACIONES
// ==================================================

class _ChatInbox extends StatefulWidget {
  final String uid;
  final WidgetBuilder? legacyBuilder;

  const _ChatInbox({
    required this.uid,
    this.legacyBuilder,
  });

  @override
  State<_ChatInbox> createState() =>
      _ChatInboxState();
}

class _ChatInboxState extends State<_ChatInbox> {
  late final ChatService _service;

  late Future<List<ChatPreview>> _inbox;

  String _query = '';

  @override
  void initState() {
    super.initState();

    _service = ChatService(uid: widget.uid);

    _inbox = _service.loadInbox();
  }

  bool get _authorized =>
      FirebaseAuth.instance.currentUser?.uid ==
          widget.uid &&
          FirebaseAuth.instance.currentUser
              ?.emailVerified ==
              true;

  void _refresh() {
    if (!mounted || !_authorized) return;

    setState(() {
      _inbox = _service.loadInbox();
    });
  }

  // ================================================
  // ABRIR CONVERSACION
  // ================================================

  Future<void> _openChat(
      ChatFriend friend,
      ) async {
    if (!_authorized) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ChatThreadScreen(
          uid: widget.uid,
          friend: friend,
        ),
      ),
    );

    if (mounted && _authorized) {
      _refresh();
    }
  }

  // ================================================
  // COMUNIDAD ANTERIOR
  // ================================================

  Future<void> _openCommunity() async {
    final builder = widget.legacyBuilder;

    if (builder == null || !_authorized) {
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: builder,
      ),
    );

    if (mounted && _authorized) {
      _refresh();
    }
  }

  // ================================================
  // ENCABEZADO
  // ================================================

  Widget _hero() {
    return Container(
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),

        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF9274E8),
            Color(0xFF5141AE),
          ],
        ),
      ),

      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,

              children: [
                Text(
                  'MOBILEFITNESS SOCIAL',

                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),

                SizedBox(height: 12),

                Text(
                  'Crece en compaÃ±Ã­a.',

                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                SizedBox(height: 10),

                Text(
                  'Conecta con tus amigos en '
                      'un espacio de respeto.',

                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          Container(
            width: 70,
            height: 70,

            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: 0.15,
              ),

              borderRadius:
              BorderRadius.circular(23),
            ),

            child: const Icon(
              Icons.forum_rounded,
              color: Colors.white,
              size: 42,
            ),
          ),
        ],
      ),
    );
  }

  // ================================================
  // TARJETA DE AMIGO
  // ================================================

  Widget _friendCard(ChatPreview preview) {
    final accent = _chatAccent(context);

    final unread = preview.hasUnread(
      widget.uid,
    );

    final message = preview.latest;

    final subtitle = !preview.available
        ? 'ConversaciÃ³n no disponible'
        : unread
        ? 'Tienes un mensaje nuevo'
        : message == null
        ? 'Iniciar conversaciÃ³n'
        : 'Abrir conversaciÃ³n';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),

      child: ListTile(
        contentPadding:
        const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 8,
        ),

        leading: CircleAvatar(
          radius: 24,

          backgroundColor: accent.withValues(
            alpha: 0.13,
          ),

          child: Text(
            preview.friend.initial,

            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w800,
              fontSize: 21,
            ),
          ),
        ),

        title: Text(
          preview.friend.alias,

          style: TextStyle(
            fontWeight: unread
                ? FontWeight.w800
                : FontWeight.w600,
          ),
        ),

        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(subtitle),
        ),

        trailing: unread
            ? Semantics(
          label: 'Mensaje nuevo',

          child: Container(
            width: 10,
            height: 10,

            decoration: BoxDecoration(
              color: accent,
              shape: BoxShape.circle,
            ),
          ),
        )
            : const Icon(
          Icons.chevron_right_rounded,
        ),

        onTap: preview.available
            ? () => _openChat(preview.friend)
            : null,
      ),
    );
  }

  // ================================================
  // LISTADO DE CONVERSACIONES
  // ================================================

  Widget _conversationList() {
    return FutureBuilder<List<ChatPreview>>(
      future: _inbox,

      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(25),

            child: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (snapshot.hasError) {
          return _ChatNotice(
            icon: Icons.cloud_off_rounded,

            title: 'No se pudieron consultar tus amigos',

            description:
            'Comprueba tu conexiÃ³n, tu sesiÃ³n '
                'y las reglas de Firebase.',

            action: OutlinedButton(
              onPressed: _refresh,
              child: const Text('Reintentar'),
            ),
          );
        }

        final all =
            snapshot.data ?? <ChatPreview>[];

        final query = normalizeChatText(
          _query.trim(),
        );

        final visible = all.where(
              (item) => normalizeChatText(
            item.friend.alias,
          ).contains(query),
        ).toList();

        if (visible.isEmpty) {
          return _ChatNotice(
            icon: Icons.forum_outlined,

            title: all.isEmpty
                ? 'TodavÃ­a no tienes conversaciones'
                : 'No encontramos amigos',

            description: all.isEmpty
                ? 'AÃ±ade amigos desde la comunidad '
                'y espera a que acepten tu solicitud.'
                : 'Prueba con otro nombre.',

            action: all.isEmpty &&
                widget.legacyBuilder != null
                ? FilledButton.icon(
              onPressed: _openCommunity,

              icon: const Icon(
                Icons.group_add_outlined,
              ),

              label: const Text(
                'Abrir comunidad',
              ),
            )
                : null,
          );
        }

        final unread = all.where(
              (item) => item.hasUnread(widget.uid),
        ).length;

        return Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,

          children: [
            Text(
              '${visible.length} amigos'
                  ' Â· $unread conversaciones '
                  'con indicador de mensaje nuevo',

              style: const TextStyle(
                fontSize: 12,
              ),
            ),

            const SizedBox(height: 12),

            for (final preview in visible)
              _friendCard(preview),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = _chatAccent(context);

    return Scaffold(
      backgroundColor: _chatBackground(context),

      appBar: AppBar(
        title: const Text('Mis conversaciones'),

        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _refresh,

            icon: const Icon(
              Icons.refresh_rounded,
            ),
          ),

          if (widget.legacyBuilder != null)
            IconButton(
              tooltip: 'Comunidad',
              onPressed: _openCommunity,

              icon: const Icon(
                Icons.groups_rounded,
              ),
            ),
        ],
      ),

      body: SafeArea(
        top: false,

        child: ListView(
          padding: const EdgeInsets.all(16),

          children: [
            _hero(),

            const SizedBox(height: 18),

            if (widget.legacyBuilder != null) ...[
              FilledButton.tonalIcon(
                onPressed: _openCommunity,

                icon: const Icon(
                  Icons.groups_outlined,
                ),

                label: const Text(
                  'Amigos y comunidad',
                ),
              ),

              const SizedBox(height: 16),
            ],

            TextField(
              onChanged: (value) {
                setState(() {
                  _query = value;
                });
              },

              decoration: const InputDecoration(
                hintText: 'Buscar amigos...',

                prefixIcon: Icon(
                  Icons.search_rounded,
                ),
              ),
            ),

            const SizedBox(height: 23),

            const Text(
              'Mis amigos',

              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 15),

            _conversationList(),

            const SizedBox(height: 18),

            Card(
              child: ListTile(
                leading: Icon(
                  Icons.shield_outlined,
                  color: accent,
                ),

                title: const Text(
                  'Privacidad y respeto',
                ),

                subtitle: const Text(
                  'Solo puedes conversar con '
                      'amistades aceptadas. '
                      'Puedes denunciar mensajes '
                      'y bloquear usuarios.',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================================================
// ACCESO PROTEGIDO A LA CONVERSACION
// ==================================================

class ChatThreadScreen extends StatelessWidget {
  final String uid;
  final ChatFriend friend;

  const ChatThreadScreen({
    super.key,
    required this.uid,
    required this.friend,
  });

  @override
  Widget build(BuildContext context) {
    return _ChatSessionGuard(
      uid: uid,

      child: _ChatThread(
        uid: uid,
        friend: friend,
      ),
    );
  }
}

// ==================================================
// CONVERSACION INDIVIDUAL
// ==================================================

class _ChatThread extends StatefulWidget {
  final String uid;
  final ChatFriend friend;

  const _ChatThread({
    required this.uid,
    required this.friend,
  });

  @override
  State<_ChatThread> createState() =>
      _ChatThreadState();
}

class _ChatThreadState extends State<_ChatThread> {
  late final ChatService _service;

  late Stream<ChatFeed> _messages;

  final _controller =
  TextEditingController();

  bool _busy = false;

  String? _markedReadId;

  bool get _authorized =>
      FirebaseAuth.instance.currentUser?.uid ==
          widget.uid &&
          FirebaseAuth.instance.currentUser
              ?.emailVerified ==
              true;

  @override
  void initState() {
    super.initState();

    _service = ChatService(
      uid: widget.uid,
    );

    _messages = _service.watchMessages(
      widget.friend,
    );
  }

  void _message(String message) {
    if (!mounted || !_authorized) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _retry() {
    if (!_authorized || _busy) return;

    setState(() {
      _messages = _service.watchMessages(
        widget.friend,
      );
    });
  }

  // ================================================
  // ENVIAR MENSAJE
  // ================================================

  Future<void> _send() async {
    if (_busy || !_authorized) return;

    final text = _controller.text.trim();

    final error = validateChatText(text);

    if (error != null) {
      _message(error);
      return;
    }

    setState(() {
      _busy = true;
    });

    try {
      await _service.send(
        friend: widget.friend,
        text: text,
      );

      if (!mounted || !_authorized) return;

      _controller.clear();
    } on ChatAccessException catch (error) {
      _message(error.message);
    } catch (_) {
      _message(
        'No se pudo confirmar el envÃ­o. '
            'Comprueba la conversaciÃ³n antes de reintentar.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // ================================================
  // MARCAR CONVERSACION COMO LEIDA
  // ================================================

  Future<void> _markRead(
      ChatMessage message,
      ) async {
    if (_busy || !_authorized) return;

    setState(() => _busy = true);

    try {
      await _service.markRead(
        friend: widget.friend,
        messageId: message.id,
      );

      if (!mounted || !_authorized) return;

      setState(() {
        _markedReadId = message.id;
      });

      _message(
        'ConversaciÃ³n marcada como leÃ­da.',
      );
    } catch (_) {
      _message(
        'No se pudo actualizar el indicador.',
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ================================================
  // DENUNCIAR MENSAJE
  // ================================================

  Future<void> _report(
      ChatMessage message,
      ) async {
    if (_busy ||
        !_authorized ||
        message.isMine(widget.uid)) {
      return;
    }

    final reason =
    await showDialog<ChatReportReason>(
      context: context,

      builder: (dialogContext) {
        return SimpleDialog(
          title: const Text(
            'Denunciar mensaje',
          ),

          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(
                24, 0, 24, 14,
              ),

              child: Text(
                'Al seleccionar un motivo, '
                    'se enviarÃ¡ una copia de este '
                    'mensaje para revisiÃ³n por '
                    'administradores autorizados.',
              ),
            ),

            for (final reason
            in ChatReportReason.values)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(
                  dialogContext,
                  reason,
                ),

                child: Padding(
                  padding:
                  const EdgeInsets.symmetric(
                    vertical: 8,
                  ),

                  child: Text(reason.label),
                ),
              ),

            SimpleDialogOption(
              onPressed: () =>
                  Navigator.pop(dialogContext),

              child: const Text('Cancelar'),
            ),
          ],
        );
      },
    );

    if (!mounted ||
        !_authorized ||
        reason == null ||
        _busy) {
      return;
    }

    setState(() => _busy = true);

    try {
      await _service.report(
        friend: widget.friend,
        message: message,
        reason: reason,
      );

      _message(
        'Denuncia registrada para revisiÃ³n.',
      );
    } catch (_) {
      _message(
        'No se pudo registrar la denuncia. '
            'Es posible que ya exista o que '
            'la conversaciÃ³n no estÃ© disponible.',
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ================================================
  // BLOQUEAR USUARIO
  // ================================================

  Future<void> _block() async {
    if (_busy || !_authorized) return;

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Bloquear usuario',
        ),

        content: Text(
          'Â¿Quieres bloquear a '
              '${widget.friend.alias}?\n\n'
              'Se eliminarÃ¡ la amistad y se impedirÃ¡ '
              'el acceso a la conversaciÃ³n desde '
              'el servidor mientras exista el bloqueo.\n\n'
              'Puedes gestionar tus bloqueos '
              'desde la comunidad.',
        ),

        actions: [
          TextButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              false,
            ),

            child: const Text('Cancelar'),
          ),

          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              true,
            ),

            child: const Text('Bloquear'),
          ),
        ],
      ),
    );

    if (!mounted ||
        !_authorized ||
        confirmed != true ||
        _busy) {
      return;
    }

    setState(() => _busy = true);

    try {
      await _service.block(
        widget.friend,
      );

      if (!mounted || !_authorized) return;

      _message(
        'Usuario bloqueado.',
      );

      Navigator.of(context).pop();
    } catch (_) {
      _message(
        'No se pudo confirmar el bloqueo.',
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ================================================
  // BURBUJA DE MENSAJE
  // ================================================

  Widget _bubble(ChatMessage message) {
    final mine = message.isMine(
      widget.uid,
    );

    final scheme =
        Theme.of(context).colorScheme;

    final background = mine
        ? const Color(0xFF7955D9)
        : scheme.surface;

    final foreground = mine
        ? Colors.white
        : scheme.onSurface;

    final muted = mine
        ? Colors.white70
        : scheme.onSurfaceVariant;

    return Align(
      alignment: mine
          ? Alignment.centerRight
          : Alignment.centerLeft,

      child: Container(
        constraints: BoxConstraints(
          maxWidth:
          MediaQuery.sizeOf(context).width *
              0.79,
        ),

        margin: const EdgeInsets.only(
          bottom: 10,
        ),

        padding: const EdgeInsets.fromLTRB(
          14, 10, 10, 10,
        ),

        decoration: BoxDecoration(
          color: background,

          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(19),
            topRight: const Radius.circular(19),

            bottomLeft: Radius.circular(
              mine ? 19 : 5,
            ),

            bottomRight: Radius.circular(
              mine ? 5 : 19,
            ),
          ),
        ),

        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,

          mainAxisSize: MainAxisSize.min,

          children: [
            SelectableText(
              message.text,

              style: TextStyle(
                color: foreground,
                fontSize: 14,
                height: 1.4,
              ),
            ),

            const SizedBox(height: 6),

            Row(
              mainAxisSize: MainAxisSize.min,

              children: [
                Flexible(
                  child: Text(
                    '${message.dateLabel} '
                        'Â· ${message.timeLabel}',

                    style: TextStyle(
                      color: muted,
                      fontSize: 10,
                    ),
                  ),
                ),

                if (!mine)
                  PopupMenuButton<String>(
                    tooltip: 'Opciones del mensaje',

                    enabled: !_busy,

                    padding: EdgeInsets.zero,

                    iconSize: 17,

                    onSelected: (_) =>
                        _report(message),

                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'report',

                        child: Row(
                          children: [
                            Icon(
                              Icons.flag_outlined,
                            ),

                            SizedBox(width: 8),

                            Text('Denunciar'),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ================================================
  // EDITOR DE MENSAJES
  // ================================================

  Widget _composer({
    required bool confirmed,
  }) {
    final enabled =
        confirmed && !_busy && _authorized;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        12, 10, 12, 6,
      ),

      color:
      Theme.of(context).colorScheme.surface,

      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.end,

        children: [
          Expanded(
            child: TextField(
              controller: _controller,

              enabled: enabled,

              minLines: 1,
              maxLines: 4,

              maxLength: chatMessageLimit,

              textCapitalization:
              TextCapitalization.sentences,

              decoration: const InputDecoration(
                hintText: 'Escribe un mensaje...',
              ),
            ),
          ),

          const SizedBox(width: 8),

          Padding(
            padding:
            const EdgeInsets.only(bottom: 22),

            child: FilledButton(
              onPressed: enabled ? _send : null,

              style: FilledButton.styleFrom(
                backgroundColor:
                const Color(0xFF7955D9),

                foregroundColor: Colors.white,

                padding: const EdgeInsets.all(13),

                shape: const CircleBorder(),
              ),

              child: const Icon(
                Icons.send_rounded,
                size: 23,
                semanticLabel: 'Enviar mensaje',
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ================================================
  // CONTENIDO DE LA CONVERSACION
  // ================================================

  Widget _conversation() {
    return StreamBuilder<ChatFeed>(
      stream: _messages,

      builder: (context, snapshot) {
        final feed = snapshot.data;

        final confirmed =
            !snapshot.hasError &&
                feed?.confirmed == true &&
                _authorized;

        final messages = confirmed
            ? feed!.messages
            : const <ChatMessage>[];

        return Column(
          children: [
            if (_busy)
              const LinearProgressIndicator(
                minHeight: 3,
              ),

            if (confirmed)
              Container(
                width: double.infinity,

                padding: const EdgeInsets.all(9),

                color: _chatAccent(context)
                    .withValues(alpha: 0.08),

                child: const Text(
                  'ConversaciÃ³n entre amigos Â· '
                      'Ãšltimos 50 mensajes',

                  textAlign: TextAlign.center,

                  style: TextStyle(
                    fontSize: 11,
                  ),
                ),
              ),

            if (messages.isNotEmpty)
              TextButton.icon(
                onPressed: _busy ||
                    _markedReadId ==
                        messages.first.id
                    ? null
                    : () => _markRead(
                  messages.first,
                ),

                icon: const Icon(
                  Icons.done_all_rounded,
                  size: 19,
                ),

                label: const Text(
                  'Marcar como leÃ­da',
                ),
              ),

            Expanded(
              child: snapshot.hasError
                  ? _ChatNotice(
                icon:
                Icons.lock_outline_rounded,

                title:
                'ConversaciÃ³n no disponible',

                description:
                'La amistad puede haber '
                    'cambiado o puede existir '
                    'un problema de conexiÃ³n.',

                action: OutlinedButton(
                  onPressed: _retry,
                  child: const Text(
                    'Reintentar',
                  ),
                ),
              )
                  : !confirmed
                  ? _ChatNotice(
                icon:
                Icons.cloud_off_rounded,

                title:
                'Verificando conversaciÃ³n',

                description:
                'El chat necesita una '
                    'consulta confirmada '
                    'por el servidor.',

                action: TextButton(
                  onPressed: _retry,
                  child: const Text(
                    'Volver a consultar',
                  ),
                ),
              )
                  : messages.isEmpty
                  ? const _ChatNotice(
                icon:
                Icons.waving_hand_outlined,

                title:
                'Comienza una conversaciÃ³n',

                description:
                'EnvÃ­a un saludo '
                    'a tu amigo.',
              )
                  : ListView.builder(
                reverse: true,

                padding:
                const EdgeInsets.all(14),

                itemCount:
                messages.length,

                itemBuilder:
                    (context, index) {
                  return _bubble(
                    messages[index],
                  );
                },
              ),
            ),

            _composer(
              confirmed: confirmed,
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = _chatAccent(context);

    return Scaffold(
      backgroundColor:
      _chatBackground(context),

      appBar: AppBar(
        titleSpacing: 0,

        title: Row(
          children: [
            CircleAvatar(
              radius: 19,

              backgroundColor:
              accent.withValues(alpha: 0.13),

              child: Text(
                widget.friend.initial,

                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),

            const SizedBox(width: 10),

            Expanded(
              child: Text(
                widget.friend.alias,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),

        actions: [
          PopupMenuButton<String>(
            tooltip: 'Opciones de conversaciÃ³n',

            enabled: !_busy,

            onSelected: (value) {
              if (value == 'block') {
                _block();
              } else if (value == 'refresh') {
                _retry();
              }
            },

            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'refresh',

                child: Text(
                  'Actualizar conversaciÃ³n',
                ),
              ),

              PopupMenuItem(
                value: 'block',

                child: Text(
                  'Bloquear usuario',
                ),
              ),
            ],
          ),
        ],
      ),

      body: SafeArea(
        top: false,
        child: _conversation(),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

// ==================================================
// COMPONENTE DE ESTADOS Y MENSAJES
// ==================================================

class _ChatNotice extends StatelessWidget {
  final IconData icon;

  final String title;

  final String description;

  final Widget? action;

  const _ChatNotice({
    required this.icon,
    required this.title,
    required this.description,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Icon(
              icon,
              color: _chatAccent(context),
              size: 45,
            ),

            const SizedBox(height: 15),

            Text(
              title,

              textAlign: TextAlign.center,

              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 9),

            Text(
              description,

              textAlign: TextAlign.center,

              style: TextStyle(
                color: Theme.of(context)
                    .colorScheme
                    .onSurfaceVariant,

                height: 1.4,
              ),
            ),

            if (action != null) ...[
              const SizedBox(height: 15),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
