import 'package:flutter/material.dart';
import 'package:own/core/theme.dart';

/// Lays cards out side by side, as many as fit, all the same size.
class CardGrid extends StatelessWidget {
  final List<Widget> cards;
  final double minWidth;

  const CardGrid({super.key, required this.cards, this.minWidth = 230});

  static const double _gap = 12;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, size) {
        final fitting = ((size.maxWidth + _gap) / (minWidth + _gap)).floor();
        var columns = fitting.clamp(1, cards.length);
        // Never one card alone in the last row.
        while (columns > 2 && cards.length % columns == 1) {
          columns--;
        }
        final width = (size.maxWidth - _gap * (columns - 1)) / columns;
        return Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (final card in cards)
              // A hair less, so rounding can never push a card to a new row.
              SizedBox(width: width - 0.01, height: 106, child: card),
          ],
        );
      },
    );
  }
}

/// One number with its name.
class StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _IconCard(
      icon: icon,
      color: color,
      onTap: onTap,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

/// A button that opens one of the pages.
class ActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const ActionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _IconCard(
      icon: icon,
      color: color,
      onTap: onTap,
      trailing: const Icon(
        Icons.arrow_forward_ios_rounded,
        color: Color(0xFF9BA8BA),
        size: 14,
      ),
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.navy,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 12,
            height: 1.3,
          ),
        ),
      ],
    );
  }
}

class _IconCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final Widget? trailing;
  final List<Widget> children;

  const _IconCard({
    required this.icon,
    required this.color,
    required this.onTap,
    required this.children,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: children,
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}
