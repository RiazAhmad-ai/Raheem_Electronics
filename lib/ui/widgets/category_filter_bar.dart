import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class CategoryFilterBar extends StatefulWidget {
  const CategoryFilterBar({
    super.key,
    required this.categories,
    required this.selectedCategory,
    required this.onSelectCategory,
    this.backgroundColor = Colors.white,
  });

  final List<String> categories;
  final String selectedCategory;
  final ValueChanged<String> onSelectCategory;
  final Color backgroundColor;

  @override
  State<CategoryFilterBar> createState() => _CategoryFilterBarState();
}

class _CategoryFilterBarState extends State<CategoryFilterBar> {
  final ScrollController _scrollController = ScrollController();
  bool _canScrollLeft = false;
  bool _canScrollRight = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateScrollArrows);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollArrows());
  }

  @override
  void didUpdateWidget(covariant CategoryFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categories.length != widget.categories.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollArrows());
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_updateScrollArrows);
    _scrollController.dispose();
    super.dispose();
  }

  void _updateScrollArrows() {
    if (!mounted || !_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final left = pos.pixels > 2;
    final right = pos.pixels < pos.maxScrollExtent - 2;
    if (left != _canScrollLeft || right != _canScrollRight) {
      setState(() {
        _canScrollLeft = left;
        _canScrollRight = right;
      });
    }
  }

  void _scrollBy(double delta) {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final target = (pos.pixels + delta).clamp(0.0, pos.maxScrollExtent);
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: widget.backgroundColor,
        border: const Border(bottom: BorderSide(color: AppTheme.borderSubtle)),
      ),
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (_) {
          _updateScrollArrows();
          return false;
        },
        child: Row(
          children: [
            const Icon(
              Icons.category_outlined,
              size: 15,
              color: AppTheme.textSecondary,
            ),
            const SizedBox(width: 6),
            if (_canScrollLeft)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: _ScrollArrowButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Scroll categories left',
                  onTap: () => _scrollBy(-220),
                ),
              ),
            Expanded(
              child: Listener(
                onPointerSignal: (event) {
                  if (event is PointerScrollEvent &&
                      _scrollController.hasClients) {
                    final delta = event.scrollDelta.dy != 0
                        ? event.scrollDelta.dy
                        : event.scrollDelta.dx;
                    final pos = _scrollController.position;
                    final target =
                        (pos.pixels + delta).clamp(0.0, pos.maxScrollExtent);
                    _scrollController.jumpTo(target);
                  }
                },
                child: SingleChildScrollView(
                  controller: _scrollController,
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text(
                          'All Categories',
                          style: TextStyle(fontSize: 12),
                        ),
                        selected: widget.selectedCategory.isEmpty,
                        selectedColor: AppTheme.primaryLight,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => widget.onSelectCategory(''),
                      ),
                      const SizedBox(width: 6),
                      for (final cat in widget.categories) ...[
                        ChoiceChip(
                          label: Text(
                            cat,
                            style: const TextStyle(fontSize: 12),
                          ),
                          selected: widget.selectedCategory == cat,
                          selectedColor: AppTheme.primaryLight,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => widget.onSelectCategory(
                            widget.selectedCategory == cat ? '' : cat,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (_canScrollRight)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: _ScrollArrowButton(
                  icon: Icons.chevron_right_rounded,
                  tooltip: 'Scroll categories right',
                  onTap: () => _scrollBy(220),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ScrollArrowButton extends StatelessWidget {
  const _ScrollArrowButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            width: 26,
            height: 26,
            child: Icon(icon, size: 18, color: AppTheme.textPrimary),
          ),
        ),
      ),
    );
  }
}
