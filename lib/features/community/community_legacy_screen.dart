import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/services/app_preferences.dart';
import '../../core/services/firestore_service.dart';

import '../rewards/rewards_models.dart';

import 'community_models.dart';
import 'community_service.dart';

const _violet = Color(0xFF6546ED);
const _green = Color(0xFF328A68);
const _gold = Color(0xFFB48230);
const _blue = Color(0xFF3980CF);

enum _CommunityTab { home, friends, requests, challenge, privacy }

Color _readable(BuildContext context, Color color) {
  return Theme.of(context).brightness == Brightness.dark
      ? Color.lerp(color, Colors.white, 0.45)!
      : color;
}

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  final _preferences = AppPreferences.instance;

  final _searchController = TextEditingController();

  final String? _uid = FirebaseAuth.instance.currentUser?.uid;

  CommunityService? _service;

  StreamSubscription<User?>? _authSubscription;

  CommunityData _data = const CommunityData();

  CommunityProfile? _foundProfile;

  _CommunityTab _tab = _CommunityTab.home;

  bool _loading = true;
  bool _busy = false;
  bool _invalidSession = false;

  String? _error;
  String? _searchMessage;

  bool get _authorized {
    final user = FirebaseAuth.instance.currentUser;

    return !_invalidSession &&
        _uid != null &&
        user?.uid == _uid &&
        user?.emailVerified == true;
  }

  bool get _canEdit =>
      _authorized && !_loading && !_busy && _error == null && _service != null;

  bool get _hasProfile => _data.me != null;

  bool get _reduced =>
      MediaQuery.of(context).disableAnimations || _preferences.reduceMotion;

  Color get _accent => _readable(context, _violet);

  @override
  void initState() {
    super.initState();

    if (_authorized) {
      _service = CommunityService.forCurrentUser();
    }

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (!mounted) return;

      if (user?.uid != _uid || user?.emailVerified != true) {
        setState(() {
          _invalidSession = true;
          _data = const CommunityData();
          _foundProfile = null;
          _searchController.clear();
        });
      }
    });

    _refresh();
  }

  // ================================================
  // CARGAR Y ACTUALIZAR
  // ================================================

  Future<void> _readData() async {
    try {
      final result = await _service!.load();

      if (!mounted || !_authorized) return;

      setState(() {
        _data = result;
        _error = null;
        _foundProfile = null;
        _searchMessage = null;
      });
    } catch (error) {
      if (!mounted || !_authorized) return;

      setState(() {
        _data = const CommunityData();
        _foundProfile = null;
        _error = _errorText(error);
      });
    }
  }

  Future<void> _refresh() async {
    if (!_authorized || _service == null) {
      if (mounted) {
        setState(() => _loading = false);
      }

      return;
    }

    if (_busy) return;

    setState(() {
      _loading = true;
      _error = null;
      _foundProfile = null;
    });

    try {
      await _readData();
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _perform(
    Future<void> Function() operation, {
    String? success,
  }) async {
    if (!_canEdit) return;

    setState(() => _busy = true);

    try {
      await operation();

      if (!mounted || !_authorized) return;

      await _readData();

      if (!mounted || !_authorized) return;

      if (_error == null) {
        _haptic();

        if (success != null) {
          _message(success);
        }
      } else {
        _message(
          'El cambio fue enviado, pero no se pudo '
          'actualizar la comunidad.',
        );
      }
    } catch (error) {
      _message(_errorText(error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  String _errorText(Object error) {
    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return 'La operación no está autorizada. '
              'Comprueba las reglas de Firebase, '
              'tu perfil social y el estado de la amistad.';

        case 'unavailable':
          return 'No se pudo conectar con Firebase. '
              'Comprueba tu conexión a Internet.';

        case 'unauthenticated':
          return 'Debes iniciar sesión nuevamente.';

        case 'not-found':
          return 'El perfil o la solicitud ya no existe.';

        case 'resource-exhausted':
          return 'Se alcanzó un límite del servicio. '
              'Inténtalo más adelante.';
      }
    }

    return 'No se pudo completar la operación.';
  }

  void _message(String text) {
    if (!mounted || !_authorized) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _haptic() {
    if (_preferences.haptics) {
      HapticFeedback.selectionClick();
    }
  }

  void _select(_CommunityTab tab) {
    _haptic();

    setState(() => _tab = tab);
  }

  // ================================================
  // PERFIL SOCIAL VOLUNTARIO
  // ================================================

  Future<void> _editProfile() async {
    if (!_canEdit) return;

    String draft = _data.me?.alias ?? '';

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(_hasProfile ? 'Editar mi alias' : 'Crear perfil social'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'El alias será visible para usuarios '
                'verificados que conozcan tu código de amistad. '
                'No es necesario utilizar tu nombre real.',
              ),
              const SizedBox(height: 16),
              TextFormField(
                initialValue: draft,
                maxLength: 24,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Mi alias',
                  hintText: 'Ej. Explorador',
                ),
                onChanged: (value) => draft = value,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, draft.trim()),
              child: Text(_hasProfile ? 'Guardar' : 'Crear perfil'),
            ),
          ],
        );
      },
    );

    if (!mounted || result == null) return;

    if (result.length < 2 || result.length > 24) {
      _message('Escribe un alias de entre 2 y 24 caracteres.');

      return;
    }

    await _perform(
      () => _service!.saveAlias(result),
      success: 'Perfil social actualizado.',
    );
  }

  Future<void> _disableProfile() async {
    if (!_canEdit || !_hasProfile) return;

    final confirmed = await _confirm(
      'Desactivar perfil social',
      'Tu alias, insignia compartida y participación '
          'dejarán de estar disponibles en tu perfil. '
          'Las amistades y bloqueos se conservarán. '
          'Podrás volver a activar tu perfil más adelante.',
    );

    if (!confirmed || !mounted) return;

    await _perform(
      () => _service!.disableProfile(),
      success: 'Tu perfil social fue desactivado.',
    );
  }

  Future<void> _copyCode() async {
    if (!_authorized || !_hasProfile) return;

    await Clipboard.setData(ClipboardData(text: _uid!));

    _message('Código de amistad copiado.');
  }

  // ================================================
  // BUSCADOR DE AMIGOS
  // ================================================

  Future<void> _search() async {
    if (!_canEdit || !_hasProfile) return;

    final code = _searchController.text.trim();

    if (!isValidCommunityId(code)) {
      _message('Introduce un código de amistad válido.');
      return;
    }

    if (code == _uid) {
      _message('Este es tu propio código de amistad.');
      return;
    }

    if (_data.blocked.contains(code)) {
      _message('Este usuario está en tu lista de bloqueados.');
      return;
    }

    setState(() {
      _busy = true;
      _foundProfile = null;
      _searchMessage = null;
    });

    try {
      final profile = await _service!.findProfile(code);

      if (!mounted || !_authorized) return;

      setState(() {
        _foundProfile = profile;

        if (profile == null) {
          _searchMessage = 'No se encontró un perfil disponible.';
        }
      });
    } on FirebaseException catch (error) {
      if (!mounted || !_authorized) return;

      setState(() {
        _searchMessage = error.code == 'permission-denied'
            ? 'Este perfil no está disponible.'
            : _errorText(error);
      });
    } catch (_) {
      if (!mounted || !_authorized) return;

      setState(() {
        _searchMessage = 'No se pudo realizar la búsqueda.';
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _sendRequest(CommunityProfile profile) async {
    if (!_hasProfile) return;

    await _perform(
      () => _service!.sendRequest(profile.uid),
      success: 'Solicitud de amistad enviada.',
    );
  }

  Future<void> _accept(CommunityLink link) async {
    if (!_hasProfile) return;

    await _perform(
      () => _service!.acceptRequest(link),
      success: '¡Ahora son amigos!',
    );
  }

  Future<void> _remove(CommunityLink link) async {
    final confirmed = await _confirm(
      link.accepted ? 'Eliminar amistad' : 'Eliminar solicitud',
      link.accepted
          ? 'Esta cuenta dejará de aparecer como tu amiga.'
          : 'Se eliminará la solicitud de amistad.',
    );

    if (!confirmed || !mounted) return;

    await _perform(
      () => _service!.removeRelationship(link),
      success: 'Relación actualizada.',
    );
  }

  // ================================================
  // BLOQUEOS
  // ================================================

  Future<void> _block(String uid, String alias) async {
    final confirmed = await _confirm(
      'Bloquear a $alias',
      'Se eliminará la amistad o solicitud existente. '
          'Mientras el bloqueo esté activo, no podrán '
          'consultar sus perfiles ni enviarse solicitudes.',
    );

    if (!confirmed || !mounted) return;

    await _perform(
      () => _service!.blockUser(uid),
      success: 'Usuario bloqueado.',
    );
  }

  Future<void> _unblock(String uid) async {
    final confirmed = await _confirm(
      'Desbloquear usuario',
      'Este usuario podrá volver a consultar tu perfil '
          'si está activo. La amistad anterior no se restaurará.',
    );

    if (!confirmed || !mounted) return;

    await _perform(
      () => _service!.unblockUser(uid),
      success: 'Usuario desbloqueado.',
    );
  }

  Future<bool> _confirm(String title, String description) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: Text(description),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirmar'),
            ),
          ],
        );
      },
    );

    return result == true;
  }

  // ================================================
  // COMPARTIR LOGROS VOLUNTARIAMENTE
  // ================================================

  Future<void> _chooseBadge() async {
    if (!_canEdit || !_hasProfile) return;

    List<RewardAchievement> unlocked = [];

    setState(() => _busy = true);

    try {
      final logs = await FirestoreService().watchLogs().first.timeout(
        const Duration(seconds: 12),
      );

      final progress = RewardsProgress.calculate(
        logs.map(
          (log) => RewardRecord(
            day: log.day,
            kind: log.kind.name,
            label: log.label,
            value: log.value,
          ),
        ),
        now: DateTime.now(),
      );

      unlocked = progress.achievements
          .where((achievement) => achievement.unlocked)
          .toList();
    } catch (_) {
      _message('No se pudieron consultar tus insignias.');

      return;
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }

    if (!mounted || !_authorized) return;

    if (unlocked.isEmpty) {
      _message(
        'Todavía no tienes insignias disponibles '
        'en el período actual.',
      );
      return;
    }

    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * 0.60,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Compartir una insignia',
                    style: Theme.of(sheetContext).textTheme.titleLarge,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18),
                  child: Text(
                    'Solo se compartirá el nombre de la '
                    'insignia seleccionada.',
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: ListView(
                    children: [
                      for (final achievement in unlocked)
                        ListTile(
                          leading: const Icon(
                            Icons.workspace_premium_rounded,
                            color: _gold,
                          ),
                          title: Text(achievement.definition.title),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            Navigator.pop(
                              sheetContext,
                              achievement.definition.id,
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || selected == null) return;

    await _perform(
      () => _service!.shareBadge(selected),
      success: 'Insignia compartida en tu perfil.',
    );
  }

  Future<void> _removeBadge() async {
    await _perform(
      () => _service!.shareBadge(''),
      success: 'Insignia retirada del perfil.',
    );
  }

  // ================================================
  // DESAFÍO SEMANAL
  // ================================================

  Future<void> _joinChallenge() async {
    final confirmed = await _confirm(
      'Participar en el desafío',
      'Compartirás la cantidad de días que marques '
          'voluntariamente durante esta semana. '
          'El dato aparecerá en tu perfil social.',
    );

    if (!confirmed || !mounted) return;

    await _perform(
      () => _service!.joinChallenge(),
      success: 'Ya participas en el desafío semanal.',
    );
  }

  Future<void> _checkIn() async {
    await _perform(
      () => _service!.checkInToday(),
      success: 'Participación de hoy registrada.',
    );
  }

  Future<void> _leaveChallenge() async {
    final confirmed = await _confirm(
      'Abandonar desafío',
      'Se retirará tu participación y el progreso '
          'compartido de esta semana.',
    );

    if (!confirmed || !mounted) return;

    await _perform(
      () => _service!.leaveChallenge(),
      success: 'Has salido del desafío semanal.',
    );
  }

  // ================================================
  // COMPONENTES VISUALES
  // ================================================

  Widget _heading(String title, {String? subtitle}) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 7),
          Text(subtitle, style: theme.textTheme.bodyMedium),
        ],
      ],
    );
  }

  Widget _card(Widget child) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(padding: const EdgeInsets.all(18), child: child),
    );
  }

  Widget _avatar(String alias, {Color color = _violet, double radius = 24}) {
    final clean = alias.trim();

    final initial = clean.isEmpty
        ? '?'
        : String.fromCharCode(clean.runes.first).toUpperCase();

    return CircleAvatar(
      radius: radius,
      backgroundColor: color.withValues(alpha: 0.13),
      child: Text(
        initial,
        style: TextStyle(
          color: _readable(context, color),
          fontWeight: FontWeight.w800,
          fontSize: radius * 0.90,
        ),
      ),
    );
  }

  Widget _button(String label, IconData icon, VoidCallback? action) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 50)),
        onPressed: action,
        icon: Icon(icon),
        label: Text(label),
      ),
    );
  }

  Widget _empty(IconData icon, String title, String description) {
    return _card(
      Column(
        children: [
          Icon(icon, color: _accent, size: 46),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(description, textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _tabs() {
    const labels = ['Inicio', 'Amigos', 'Solicitudes', 'Desafío', 'Privacidad'];

    const icons = [
      Icons.home_outlined,
      Icons.people_outline_rounded,
      Icons.person_add_alt_1_rounded,
      Icons.emoji_events_outlined,
      Icons.shield_outlined,
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
      child: Row(
        children: [
          for (var i = 0; i < _CommunityTab.values.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: Icon(icons[i], size: 18),
                label: Text(labels[i]),
                selected: _tab == _CommunityTab.values[i],
                onSelected: (_) {
                  _select(_CommunityTab.values[i]);
                },
              ),
            ),
        ],
      ),
    );
  }

  // ================================================
  // TARJETA DEL PERFIL
  // ================================================

  Widget _profileCard() {
    final me = _data.me;

    if (me == null) {
      return _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.person_add_alt_1_rounded, color: _accent, size: 40),
            const SizedBox(height: 14),
            _heading('Crea tu perfil social'),
            const SizedBox(height: 8),
            const Text(
              'Conecta con tus amigos utilizando '
              'un alias. Participar es completamente opcional.',
            ),
            const SizedBox(height: 18),
            _button(
              'Crear mi perfil',
              Icons.person_add_alt_1_rounded,
              _canEdit ? _editProfile : null,
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7354C8), Color(0xFF41479D)],
        ),
        boxShadow: [
          BoxShadow(
            color: _violet.withValues(alpha: 0.16),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: Colors.white.withValues(alpha: 0.20),
                child: Text(
                  me.alias.trim().isEmpty
                      ? '?'
                      : String.fromCharCode(me.alias.trim().runes.first)
                            .toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 28,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      me.alias,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Mi perfil social',
                      style: TextStyle(color: Color(0xFFE5DDFF)),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Editar alias',
                onPressed: _canEdit ? _editProfile : null,
                icon: const Icon(Icons.edit_outlined, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Icon(
                Icons.workspace_premium_rounded,
                color: Color(0xFFFFDC8D),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  me.badgeLabel,
                  style: const TextStyle(color: Color(0xFFFFE9B6)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(17),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'TU CÓDIGO DE AMISTAD',
                        style: TextStyle(
                          color: Color(0xFFE5DDFF),
                          fontSize: 10,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        me.uid,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Copiar código',
                  onPressed: _copyCode,
                  icon: const Icon(Icons.copy_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ================================================
  // BUSCADOR Y RESULTADOS
  // ================================================

  Widget _searchCard() {
    final found = _foundProfile;

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading(
            'Encontrar amigos',
            subtitle: 'Introduce el código que te compartieron.',
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _searchController,
            enabled: _canEdit && _hasProfile,
            maxLength: 128,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: const InputDecoration(
              hintText: 'Código de amistad',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          _button(
            'Buscar usuario',
            Icons.search_rounded,
            _canEdit && _hasProfile ? _search : null,
          ),
          if (_searchMessage != null) ...[
            const SizedBox(height: 14),
            Text(_searchMessage!),
          ],
          if (found != null) ...[
            const SizedBox(height: 16),
            const Divider(),
            _searchResult(found),
          ],
        ],
      ),
    );
  }

  Widget _searchResult(CommunityProfile profile) {
    final link = _data.relationshipWith(_uid!, profile.uid);

    final relation = link == null
        ? 'Enviar solicitud'
        : link.accepted
        ? 'Ya son amigos'
        : link.isIncoming(_uid)
        ? 'Aceptar solicitud'
        : 'Solicitud enviada';

    final VoidCallback? action;

    if (!_canEdit || !_hasProfile) {
      action = null;
    } else if (link == null) {
      action = () => _sendRequest(profile);
    } else if (link.isIncoming(_uid)) {
      action = () => _accept(link);
    } else {
      action = null;
    }

    return Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: _avatar(profile.alias),
          title: Text(
            profile.alias,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: Text(profile.badgeLabel),
        ),
        const SizedBox(height: 10),
        _button(
          relation,
          link?.accepted == true
              ? Icons.check_circle_rounded
              : Icons.person_add_alt_1_rounded,
          action,
        ),
        TextButton.icon(
          onPressed: _canEdit ? () => _block(profile.uid, profile.alias) : null,
          icon: const Icon(Icons.block_rounded),
          label: const Text('Bloquear usuario'),
        ),
      ],
    );
  }

  // ================================================
  // ACCESOS RÁPIDOS
  // ================================================

  Widget _quickCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(23),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(23),
          color: Color.lerp(scheme.surface, color, 0.13),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    width: 55,
                    height: 55,
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Icon(
                      icon,
                      color: _readable(context, color),
                      size: 29,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(subtitle, style: theme.textTheme.bodySmall),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    color: _readable(context, color),
                    size: 19,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _quickGrid() {
    final cards = [
      _quickCard(
        title: 'Mis amigos',
        subtitle: '${_data.friends(_uid!).length} visibles',
        icon: Icons.people_alt_rounded,
        color: _violet,
        onTap: () => _select(_CommunityTab.friends),
      ),
      _quickCard(
        title: 'Solicitudes',
        subtitle: '${_data.incoming(_uid).length} recibidas',
        icon: Icons.person_add_alt_1_rounded,
        color: _blue,
        onTap: () => _select(_CommunityTab.requests),
      ),
      _quickCard(
        title: 'Desafío semanal',
        subtitle: 'Participa a tu ritmo',
        icon: Icons.flag_rounded,
        color: _green,
        onTap: () => _select(_CommunityTab.challenge),
      ),
      _quickCard(
        title: 'Clasificación',
        subtitle: 'Entre amigos',
        icon: Icons.emoji_events_rounded,
        color: _gold,
        onTap: () => _select(_CommunityTab.challenge),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            constraints.maxWidth >= 280 &&
                MediaQuery.textScalerOf(context).scale(16) <= 22
            ? 2
            : 1;

        final width = (constraints.maxWidth - (columns - 1) * 12) / columns;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final card in cards) SizedBox(width: width, child: card),
          ],
        );
      },
    );
  }

  // ================================================
  // LISTADO DE AMIGOS
  // ================================================

  Widget _friendTile(CommunityLink link) {
    final target = link.otherUid(_uid!);
    final profile = _data.profiles[target];

    final alias = profile?.alias ?? 'Perfil no disponible';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: _avatar(alias),
        title: Text(alias, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(profile?.badgeLabel ?? 'Este perfil no está visible.'),
        trailing: PopupMenuButton<String>(
          enabled: _canEdit,
          onSelected: (value) {
            if (value == 'remove') {
              _remove(link);
            } else if (value == 'block') {
              _block(target, alias);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'remove', child: Text('Eliminar amistad')),
            PopupMenuItem(value: 'block', child: Text('Bloquear usuario')),
          ],
        ),
      ),
    );
  }

  Widget _friends() {
    final friends = _data.friends(_uid!);

    final unavailable = _data.links
        .where(
          (link) =>
              link.accepted &&
              !_data.blocked.contains(link.otherUid(_uid)) &&
              !_data.profiles.containsKey(link.otherUid(_uid)),
        )
        .toList();

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        _heading('Mis amigos', subtitle: 'Personas con las que has conectado.'),
        const SizedBox(height: 18),
        _searchCard(),
        const SizedBox(height: 22),
        _heading('${friends.length} amigos visibles'),
        const SizedBox(height: 12),
        if (friends.isEmpty)
          _empty(
            Icons.people_outline_rounded,
            'Todavía no tienes amigos visibles.',
            'Comparte tu código o busca a alguien '
                'para enviar una solicitud.',
          )
        else
          for (final link in friends) _friendTile(link),
        if (unavailable.isNotEmpty) ...[
          const SizedBox(height: 20),
          _heading('Perfiles no disponibles'),
          const SizedBox(height: 12),
          for (final link in unavailable) _friendTile(link),
        ],
      ],
    );
  }

  // ================================================
  // SOLICITUDES
  // ================================================

  Widget _requestCard(CommunityLink link, {required bool incoming}) {
    final target = link.otherUid(_uid!);
    final profile = _data.profiles[target];

    final alias = profile?.alias ?? 'Perfil no disponible';

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _avatar(alias, color: _blue),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alias,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      incoming ? 'Solicitud recibida' : 'Solicitud pendiente',
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (incoming)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: _canEdit ? () => _remove(link) : null,
                  child: const Text('Rechazar'),
                ),
                FilledButton.icon(
                  onPressed: _canEdit && _hasProfile && profile != null
                      ? () => _accept(link)
                      : null,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Aceptar'),
                ),
              ],
            )
          else
            OutlinedButton.icon(
              onPressed: _canEdit ? () => _remove(link) : null,
              icon: const Icon(Icons.close_rounded),
              label: const Text('Cancelar solicitud'),
            ),
          TextButton.icon(
            onPressed: _canEdit ? () => _block(target, alias) : null,
            icon: const Icon(Icons.block_rounded),
            label: const Text('Bloquear'),
          ),
        ],
      ),
    );
  }

  Widget _requests() {
    final incoming = _data.incoming(_uid!);
    final outgoing = _data.outgoing(_uid);

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        _heading(
          'Solicitudes de amistad',
          subtitle: 'Tú decides con quién quieres conectar.',
        ),
        const SizedBox(height: 24),
        _heading('Recibidas (${incoming.length})'),
        const SizedBox(height: 12),
        if (incoming.isEmpty)
          _empty(
            Icons.person_add_alt_1_rounded,
            'Sin solicitudes recibidas',
            'Las nuevas solicitudes aparecerán aquí.',
          )
        else
          for (final link in incoming) ...[
            _requestCard(link, incoming: true),
            const SizedBox(height: 12),
          ],
        const SizedBox(height: 24),
        _heading('Enviadas (${outgoing.length})'),
        const SizedBox(height: 12),
        if (outgoing.isEmpty)
          _empty(
            Icons.send_outlined,
            'Sin solicitudes enviadas',
            'Busca a un amigo mediante su código.',
          )
        else
          for (final link in outgoing) ...[
            _requestCard(link, incoming: false),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  // ================================================
  // PROGRESO SEMANAL
  // ================================================

  Widget _challengeCard() {
    final now = DateTime.now();

    final me = _data.me;

    final joined = me?.participates(now) == true;

    final score = me?.score(now) ?? 0;

    final todayCompleted = me?.completedToday(now) == true;

    final monday = communityWeekStart(now);

    final sunday = DateTime(monday.year, monday.month, monday.day + 6);

    const labels = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF267652), Color(0xFF316F76)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.flag_rounded, color: Colors.white, size: 32),
          const SizedBox(height: 15),
          const Text(
            'Juntos, a nuestro ritmo.',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 25,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${monday.day}/${monday.month}'
            ' – ${sunday.day}/${sunday.month}/${sunday.year}',
            style: const TextStyle(color: Color(0xFFE2F3E9)),
          ),
          const SizedBox(height: 12),
          const Text(
            'Dedica un momento a tu bienestar. '
            'Descansar también es una actividad válida.',
            style: TextStyle(color: Colors.white, height: 1.5),
          ),
          const SizedBox(height: 18),
          if (joined) ...[
            Text(
              '$score de 7 días',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 29,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: score / 7),
              duration: _reduced
                  ? Duration.zero
                  : const Duration(milliseconds: 500),
              builder: (context, value, child) {
                return LinearProgressIndicator(
                  value: value,
                  minHeight: 8,
                  color: const Color(0xFFC9E9D6),
                  backgroundColor: Colors.white.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(20),
                );
              },
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (var index = 0; index < 7; index++)
                  _challengeDay(
                    labels[index],
                    me!.challengeDays.contains(index + 1),
                  ),
              ],
            ),
            const SizedBox(height: 18),
          ],
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF267652),
                minimumSize: const Size(48, 52),
              ),
              onPressed: !_canEdit || !_hasProfile || todayCompleted
                  ? null
                  : joined
                  ? _checkIn
                  : _joinChallenge,
              icon: Icon(
                todayCompleted
                    ? Icons.check_circle_rounded
                    : Icons.add_task_rounded,
              ),
              label: Text(
                todayCompleted
                    ? 'Hoy ya participaste'
                    : joined
                    ? 'Registrar mi participación'
                    : 'Unirme al desafío',
              ),
            ),
          ),
          if (joined)
            Center(
              child: TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: _canEdit ? _leaveChallenge : null,
                child: const Text('Abandonar desafío'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _challengeDay(String label, bool completed) {
    return Container(
      width: 34,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        color: completed ? Colors.white : Colors.white.withValues(alpha: 0.13),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              color: completed ? const Color(0xFF267652) : Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Icon(
            completed
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 15,
            color: completed
                ? const Color(0xFF267652)
                : const Color(0xFFC9E9D6),
          ),
        ],
      ),
    );
  }

  // ================================================
  // CLASIFICACIÓN ENTRE AMIGOS
  // ================================================

  Widget _ranking() {
    final now = DateTime.now();

    final participants = _data.ranking(_uid!, now);

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading(
            'Participación entre amigos',
            subtitle: 'Días registrados voluntariamente esta semana.',
          ),
          const SizedBox(height: 18),
          if (participants.isEmpty)
            const Text(
              'Todavía no hay participantes en tu grupo '
              'de amigos.',
            )
          else
            for (var index = 0; index < participants.length; index++)
              _rankingTile(
                participants[index],
                _rankingPosition(participants, index, now),
                now,
              ),
          const SizedBox(height: 14),
          const Text(
            'Los resultados son autodeclarados. '
            'No representan una medición médica ni '
            'una competición deportiva verificada.',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }

  int _rankingPosition(
    List<CommunityProfile> participants,
    int index,
    DateTime now,
  ) {
    final score = participants[index].score(now);

    return participants.where((profile) => profile.score(now) > score).length +
        1;
  }

  Widget _rankingTile(CommunityProfile profile, int position, DateTime now) {
    final isMe = profile.uid == _uid;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(17),
        color: isMe ? _violet.withValues(alpha: 0.08) : Colors.transparent,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '$position',
              style: TextStyle(
                color: _readable(context, position == 1 ? _gold : _violet),
                fontWeight: FontWeight.w800,
                fontSize: 17,
              ),
            ),
          ),
          _avatar(profile.alias, radius: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isMe ? '${profile.alias} (tú)' : profile.alias,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            '${profile.score(now)}/7',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  Widget _challenge() {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        _heading(
          'Desafío de la semana',
          subtitle: 'Comparte pequeños avances con tus amigos.',
        ),
        const SizedBox(height: 18),
        if (!_hasProfile) ...[_profileCard(), const SizedBox(height: 18)],
        _challengeCard(),
        const SizedBox(height: 22),
        _ranking(),
        const SizedBox(height: 18),
        const Text(
          'No es necesario participar todos los días. '
          'No hay premios por entrenar más, '
          'comer menos o perder peso.',
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  // ================================================
  // PRIVACIDAD
  // ================================================

  Widget _privacy() {
    final me = _data.me;

    final blocked = _data.blocked.toList()..sort();

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        _heading(
          'Mi privacidad',
          subtitle: 'Controla qué información deseas compartir.',
        ),
        const SizedBox(height: 18),
        _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.shield_outlined, color: _green, size: 36),
              const SizedBox(height: 14),
              _heading('Información social'),
              const SizedBox(height: 10),
              const Text(
                'Solo se publican tu alias, la insignia '
                'seleccionada y tu participación voluntaria. '
                'Estos datos pueden ser consultados por '
                'usuarios verificados que conozcan tu código, '
                'excepto si existe un bloqueo.',
              ),
              const SizedBox(height: 12),
              const Text(
                'No compartimos tu correo electrónico, '
                'peso, edad, historial médico, diario '
                'personal ni registros detallados.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: Icon(
              me == null
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              color: _accent,
            ),
            title: Text(
              me == null ? 'Perfil social desactivado' : 'Perfil social activo',
            ),
            subtitle: const Text('Participar en la comunidad es opcional.'),
            trailing: TextButton(
              onPressed: _canEdit
                  ? me == null
                        ? _editProfile
                        : _disableProfile
                  : null,
              child: Text(me == null ? 'Activar' : 'Desactivar'),
            ),
          ),
        ),
        if (me != null) ...[
          const SizedBox(height: 12),
          _card(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _heading('Insignia compartida'),
                const SizedBox(height: 12),
                Text(me.badgeLabel),
                const SizedBox(height: 14),
                _button(
                  'Elegir insignia',
                  Icons.workspace_premium_rounded,
                  _canEdit ? _chooseBadge : null,
                ),
                if (me.badge.isNotEmpty)
                  TextButton(
                    onPressed: _canEdit ? _removeBadge : null,
                    child: const Text('Dejar de compartir insignia'),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        _heading(
          'Usuarios bloqueados',
          subtitle: 'Puedes gestionar tus bloqueos desde aquí.',
        ),
        const SizedBox(height: 12),
        if (blocked.isEmpty)
          _empty(
            Icons.block_rounded,
            'Sin usuarios bloqueados',
            'Los usuarios que bloquees aparecerán aquí.',
          )
        else
          for (final target in blocked)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: const Icon(Icons.block_rounded),
                title: const Text('Usuario bloqueado'),
                subtitle: Text(
                  target,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: TextButton(
                  onPressed: _canEdit ? () => _unblock(target) : null,
                  child: const Text('Desbloquear'),
                ),
              ),
            ),
      ],
    );
  }

  // ================================================
  // PANTALLA PRINCIPAL
  // ================================================

  Widget _home() {
    final theme = Theme.of(context);

    final friends = _data.friends(_uid!);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
      children: [
        Text(
          'MOBILEFITNESS COMMUNITY',
          style: TextStyle(
            color: _accent,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 10),
        Text('Crece en comunidad.', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 8),
        const Text('Comparte pequeños avances con tus amigos.'),
        const SizedBox(height: 22),
        _profileCard(),
        const SizedBox(height: 18),
        if (_hasProfile) ...[_searchCard(), const SizedBox(height: 22)],
        _quickGrid(),
        const SizedBox(height: 24),
        _challengeCard(),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(child: _heading('Mis amigos')),
            TextButton(
              onPressed: () => _select(_CommunityTab.friends),
              child: const Text('Ver todos'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (friends.isEmpty)
          _empty(
            Icons.people_outline_rounded,
            'Tu comunidad comienza aquí.',
            'Comparte tu código con las personas '
                'que quieras añadir.',
          )
        else
          for (final friend in friends.take(3)) _friendTile(friend),
        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: () => _select(_CommunityTab.privacy),
          icon: const Icon(Icons.shield_outlined),
          label: const Text('Administrar mi privacidad'),
        ),
      ],
    );
  }

  Widget _content() {
    return switch (_tab) {
      _CommunityTab.home => _home(),
      _CommunityTab.friends => _friends(),
      _CommunityTab.requests => _requests(),
      _CommunityTab.challenge => _challenge(),
      _CommunityTab.privacy => _privacy(),
    };
  }

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 48),
            const SizedBox(height: 16),
            Text(
              _error ?? 'No se pudo cargar la comunidad.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _busy ? null : _refresh,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_authorized) {
      return Scaffold(
        appBar: AppBar(title: const Text('Comunidad')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Para utilizar la comunidad debes iniciar '
              'sesión con un correo verificado.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Comunidad'),
        actions: [
          IconButton(
            tooltip: 'Privacidad',
            onPressed: () => _select(_CommunityTab.privacy),
            icon: const Icon(Icons.shield_outlined),
          ),
          IconButton(
            tooltip: 'Actualizar comunidad',
            onPressed: _loading || _busy ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            _tabs(),
            if (_busy) const LinearProgressIndicator(),
            if (_data.limited && !_loading)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Se alcanzó el límite de resultados '
                  'de esta primera versión.',
                ),
              ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? _errorView()
                  : AnimatedSwitcher(
                      duration: _reduced
                          ? Duration.zero
                          : const Duration(milliseconds: 250),
                      child: KeyedSubtree(
                        key: ValueKey(_tab),
                        child: _content(),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _authSubscription?.cancel();

    _searchController.dispose();

    super.dispose();
  }
}
