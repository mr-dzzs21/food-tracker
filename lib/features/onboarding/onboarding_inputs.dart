part of 'onboarding_page.dart';

/// A question: big title, an optional hint, the answers, an optional line
/// below them.
class _Question extends StatelessWidget {
  const _Question({
    required this.title,
    required this.child,
    this.text,
    this.footer,
  });

  final String title;
  final String? text;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = this.text;
    final footer = this.footer;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        Spacing.l,
        Spacing.xl,
        Spacing.l,
        Spacing.l,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: theme.textTheme.headlineSmall),
          ),
          if (text != null) ...[
            const SizedBox(height: Spacing.s),
            Text(
              text,
              style: theme.textTheme.bodyMedium!.copyWith(
                color: context.appColors.inkMuted,
              ),
            ),
          ],
          const SizedBox(height: Spacing.xl),
          child,
          if (footer != null) ...[const SizedBox(height: Spacing.l), footer],
        ],
      ),
    );
  }
}

/// Big answer rows; the chosen one has a green edge and a check.
class _Choices<T> extends StatelessWidget {
  const _Choices({
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<(T, String, String?, IconData)> options;
  final T? selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final theme = Theme.of(context);
    return Column(
      children: [
        for (final (index, (value, label, subtitle, icon)) in options.indexed)
          Appear(
            index: index,
            delay: const Duration(milliseconds: 140),
            child: Padding(
              padding: const EdgeInsets.only(bottom: Spacing.s),
              child: Semantics(
                selected: value == selected,
                child: Pop(
                  trigger: value == selected,
                  child: AnimatedContainer(
                    duration: shortAnimationDuration,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(Radii.card + 2),
                      border: Border.all(
                        color: value == selected
                            ? colors.brand
                            : const Color(0x00000000),
                        width: 2,
                      ),
                    ),
                    child: AppCard(
                      onTap: () => onSelected(value),
                      child: Row(
                        children: [
                          IconSquare(
                            icon: icon,
                            background: value == selected
                                ? colors.brand
                                : colors.surfaceAlt,
                            foreground: value == selected
                                ? colors.onCta
                                : colors.ink,
                            size: 40,
                            iconSize: 22,
                          ),
                          const SizedBox(width: Spacing.m),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(label, style: theme.textTheme.titleSmall),
                                if (subtitle != null)
                                  Text(
                                    subtitle,
                                    style: theme.textTheme.bodySmall!.copyWith(
                                      color: colors.inkMuted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          AnimatedScale(
                            scale: value == selected ? 1 : 0.4,
                            duration: const Duration(milliseconds: 320),
                            curve: Curves.easeOutBack,
                            child: AnimatedOpacity(
                              opacity: value == selected ? 1 : 0,
                              duration: shortAnimationDuration,
                              child: Icon(
                                Icons.check_circle_rounded,
                                color: colors.brand,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A wheel of [values] (iOS style); starts at [selected].
class _Wheel<T> extends StatefulWidget {
  const _Wheel({
    required this.values,
    required this.selected,
    required this.label,
    required this.onChanged,
  });

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  @override
  State<_Wheel<T>> createState() => _WheelState<T>();
}

class _WheelState<T> extends State<_Wheel<T>> {
  late final FixedExtentScrollController _scroll = FixedExtentScrollController(
    initialItem: widget.values
        .indexOf(widget.selected)
        .clamp(0, widget.values.length - 1),
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 240,
      child: CupertinoPicker(
        scrollController: _scroll,
        itemExtent: 52,
        onSelectedItemChanged: (index) =>
            widget.onChanged(widget.values[index]),
        children: [
          for (final value in widget.values)
            Center(
              child: Text(
                widget.label(value),
                style: theme.textTheme.headlineSmall!.copyWith(
                  fontFeatures: tabularFigures,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
