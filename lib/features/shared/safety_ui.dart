import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// Vista de un estado: etiqueta en español, color de fondo, color de texto e
/// ícono. Es un record estructural, así que no necesita import para usarse.
typedef StatusView = ({String label, Color bg, Color fg, IconData icon});

/// Colores de estado y superficie fieles al prototipo nativo (Kotlin), que no
/// están en la paleta base compartida. Implementado por Mathias.
class SafetyPalette {
  SafetyPalette._();

  static const Color info = Color(0xFF1565C0); // azul: agrupándose / en curso
  static const Color warn = AppColors.pending; // ámbar: en revisión
  static const Color good = Color(0xFF2E7D32); // verde: cerrada
  static const Color grey = Color(0xFF5B6B7F); // gris: tardía / expirada / etc.
  static const Color critical = AppColors.critical;
  static const Color high = AppColors.high;

  static const Color cardBorder = Color(0xFFD9E1EC);
  static const Color noteBg = Color(0xFFE8EEF7); // banner azul claro
  static const Color noteFg = AppColors.primary;
  static const Color evidenceBg = Color(0xFFDCE6F3);
}

/// Píldora de estado: color de fondo, ícono a la izquierda y etiqueta en
/// mayúscula/minúscula (Title case), igual que el prototipo.
class SafetyStatusPill extends StatelessWidget {
  const SafetyStatusPill({super.key, required this.view, this.compact = false});

  final StatusView view;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 14,
        vertical: compact ? 6 : 7,
      ),
      decoration: BoxDecoration(
        color: view.bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(view.icon, size: compact ? 15 : 17, color: view.fg),
          const SizedBox(width: 6),
          Text(
            view.label,
            style: TextStyle(
              color: view.fg,
              fontWeight: FontWeight.w600,
              fontSize: compact ? 12 : 13,
            ),
          ),
        ],
      ),
    );
  }
}

/// Fila de pestañas de filtro segmentadas (All / Ongoing / Finished): la activa
/// va rellena en verde, las demás con borde.
class SafetyFilterTabs extends StatelessWidget {
  const SafetyFilterTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (var i = 0; i < labels.length; i++)
          _tab(labels[i], i == selected, () => onSelected(i)),
      ],
    );
  }

  Widget _tab(String label, bool active, VoidCallback onTap) {
    return Material(
      color: active ? AppColors.secondary : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: active
            ? BorderSide.none
            : const BorderSide(color: SafetyPalette.cardBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Text(
            label,
            style: TextStyle(
              color: active ? Colors.white : AppColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta blanca con borde fino y esquinas redondeadas (base de todas las
/// tarjetas del prototipo).
class SafetyCard extends StatelessWidget {
  const SafetyCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SafetyPalette.cardBorder),
      ),
      child: child,
    );
  }
}

/// Aviso en azul claro con ícono (banner informativo del prototipo).
class SafetyNoteBanner extends StatelessWidget {
  const SafetyNoteBanner({
    super.key,
    required this.message,
    this.icon = Icons.info_outline_rounded,
  });

  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SafetyPalette.noteBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: SafetyPalette.noteFg, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: SafetyPalette.noteFg, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

/// Barra de progreso segmentada (p. ej. 2 de 3 pasajeros), con tramos llenos en
/// verde y vacíos atenuados.
class SafetyProgressBar extends StatelessWidget {
  const SafetyProgressBar({super.key, required this.filled, required this.total});

  final int filled;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          Expanded(
            child: Container(
              height: 6,
              decoration: BoxDecoration(
                color: i < filled
                    ? AppColors.secondary
                    : AppColors.secondary.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          if (i < total - 1) const SizedBox(width: 6),
        ],
      ],
    );
  }
}

/// Caja de evidencia en azul claro. Sin imagen muestra el marcador con ícono de
/// cámara y un pie; con imagen la enmarca con las mismas esquinas.
class SafetyEvidenceBox extends StatelessWidget {
  const SafetyEvidenceBox({super.key, this.image, this.caption});

  final Widget? image;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    if (image != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: image,
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 26),
      decoration: BoxDecoration(
        color: SafetyPalette.evidenceBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          const Icon(Icons.photo_camera_outlined,
              size: 40, color: AppColors.primary),
          if (caption != null) ...[
            const SizedBox(height: 10),
            Text(
              caption!,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Estado vacío como tarjeta (ícono arriba a la izquierda, título y mensaje),
/// igual que "No alerts recorded" del prototipo.
class SafetyEmptyCard extends StatelessWidget {
  const SafetyEmptyCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafetyCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 30, color: AppColors.primary),
          const SizedBox(height: 14),
          Text(
            title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
