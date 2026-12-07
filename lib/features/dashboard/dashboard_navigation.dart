import 'package:material_ui/material_ui.dart';

class DashboardDestination {
  final String id;
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const DashboardDestination({
    required this.id,
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}

const dashboardDestinations = [
  DashboardDestination(
    id: 'home',
    label: 'Inicio',
    icon: Icons.home_outlined,
    activeIcon: Icons.home_rounded,
  ),
  DashboardDestination(
    id: 'explore',
    label: 'Módulos',
    icon: Icons.grid_view_outlined,
    activeIcon: Icons.grid_view_rounded,
  ),
  DashboardDestination(
    id: 'progress',
    label: 'Progreso',
    icon: Icons.bar_chart_outlined,
    activeIcon: Icons.bar_chart_rounded,
  ),
  DashboardDestination(
    id: 'community',
    label: 'Comunidad',
    icon: Icons.people_outline_rounded,
    activeIcon: Icons.people_alt_rounded,
  ),
  DashboardDestination(
    id: 'profile',
    label: 'Perfil',
    icon: Icons.person_outline_rounded,
    activeIcon: Icons.person_rounded,
  ),
];

// ==================================================
// BARRA DE NAVEGACION PREMIUM
// ==================================================

class DashboardNavigationBar extends StatelessWidget {
  final List<DashboardDestination> destinations;
  final String selected;
  final ValueChanged<String> onChanged;
  final bool reduceMotion;

  const DashboardNavigationBar({
    super.key,
    required this.destinations,
    required this.selected,
    required this.onChanged,
    this.reduceMotion = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final dark = theme.brightness == Brightness.dark;

    final reduced =
        reduceMotion ||
            MediaQuery.of(context).disableAnimations;

    final surface = dark
        ? const Color(0xFF24283B)
        : Colors.white;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          12, 6, 12, 8,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 5,
            vertical: 7,
          ),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(27),
            border: Border.all(
              color: scheme.outline.withValues(
                alpha: 0.12,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: dark ? 0.20 : 0.07,
                ),
                blurRadius: 22,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              for (final destination in destinations)
                Expanded(
                  child: _NavigationItem(
                    destination: destination,
                    selected:
                    destination.id == selected,
                    reduced: reduced,
                    onTap: () => onChanged(
                      destination.id,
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

class _NavigationItem extends StatelessWidget {
  final DashboardDestination destination;
  final bool selected;
  final bool reduced;
  final VoidCallback onTap;

  const _NavigationItem({
    required this.destination,
    required this.selected,
    required this.reduced,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final color = selected
        ? scheme.primary
        : scheme.onSurfaceVariant;

    final duration = reduced
        ? Duration.zero
        : const Duration(milliseconds: 230);

    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: Tooltip(
        message: destination.label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(19),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: 4,
                horizontal: 2,
              ),
              child: ExcludeSemantics(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      width: selected ? 51 : 42,
                      height: 32,
                      decoration: BoxDecoration(
                        color: selected
                            ? scheme.primary.withValues(
                          alpha: 0.13,
                        )
                            : Colors.transparent,
                        borderRadius:
                        BorderRadius.circular(15),
                      ),
                      child: AnimatedScale(
                        duration: duration,
                        scale: selected ? 1.10 : 1,
                        child: Icon(
                          selected
                              ? destination.activeIcon
                              : destination.icon,
                          color: color,
                          size: 22,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      destination.label,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: color,
                        fontSize: 10,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 5),
                    AnimatedContainer(
                      duration: duration,
                      width: selected ? 15 : 4,
                      height: 3,
                      decoration: BoxDecoration(
                        color: selected
                            ? scheme.primary
                            : Colors.transparent,
                        borderRadius:
                        BorderRadius.circular(8),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ==================================================
// ELEMENTOS DEL MENU LATERAL
// ==================================================

class DashboardMenuItem {
  final String label;
  final IconData icon;
  final String? subtitle;
  final VoidCallback onTap;

  const DashboardMenuItem({
    required this.label,
    required this.icon,
    required this.onTap,
    this.subtitle,
  });
}

class DashboardMenuSection {
  final String title;
  final List<DashboardMenuItem> items;

  const DashboardMenuSection({
    required this.title,
    required this.items,
  });
}

// ==================================================
// MENU LATERAL
// ==================================================

class DashboardDrawer extends StatelessWidget {
  final String name;
  final String email;
  final Widget avatar;
  final List<DashboardMenuSection> sections;
  final VoidCallback? onSignOut;

  const DashboardDrawer({
    super.key,
    required this.name,
    required this.email,
    required this.avatar,
    required this.sections,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final dark = theme.brightness == Brightness.dark;

    final width = (
        MediaQuery.sizeOf(context).width * 0.86
    ).clamp(0.0, 340.0).toDouble();

    return Drawer(
      width: width,
      backgroundColor: dark
          ? const Color(0xFF1D2133)
          : const Color(0xFFF9F8FD),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(
          right: Radius.circular(28),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(17),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius:
                  BorderRadius.circular(24),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.lerp(
                        scheme.primary,
                        const Color(0xFF25204B),
                        0.30,
                      )!,
                      const Color(0xFF34305F),
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        avatar,
                        const Spacer(),
                        IconButton(
                          tooltip: 'Cerrar menú',
                          onPressed: () {
                            Navigator.of(context).pop();
                          },
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 15),
                    const Text(
                      'MOBILEFITNESS',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                        letterSpacing: 1.3,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (email.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        email,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  13, 0, 13, 16,
                ),
                children: [
                  for (final section in sections) ...[
                    Padding(
                      padding:
                      const EdgeInsets.fromLTRB(
                        13, 12, 13, 8,
                      ),
                      child: Text(
                        section.title.toUpperCase(),
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          letterSpacing: 1,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    for (final item in section.items)
                      _DrawerTile(item: item),
                    const SizedBox(height: 8),
                    Divider(
                      color: scheme.outline.withValues(
                        alpha: 0.12,
                      ),
                    ),
                  ],
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: OutlinedButton.icon(
                      onPressed: onSignOut == null
                          ? null
                          : () {
                        Navigator.of(context).pop();
                        onSignOut!();
                      },
                      icon: const Icon(
                        Icons.logout_rounded,
                      ),
                      label: const Text('Cerrar sesión'),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.all(10),
                    child: Text(
                      'MobileFitness · Tu bienestar, tu ritmo.',
                      textAlign: TextAlign.center,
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

class _DrawerTile extends StatelessWidget {
  final DashboardMenuItem item;

  const _DrawerTile({
    required this.item,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 2,
          ),
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(
                alpha: 0.09,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              item.icon,
              color: scheme.primary,
              size: 20,
            ),
          ),
          title: Text(
            item.label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: item.subtitle == null
              ? null
              : Text(item.subtitle!),
          trailing: Icon(
            Icons.chevron_right_rounded,
            color: scheme.onSurfaceVariant,
            size: 18,
          ),
          onTap: () {
            Navigator.of(context).pop();
            item.onTap();
          },
        ),
      ),
    );
  }
}