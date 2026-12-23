part of 'goal_page.dart';

// -----------------------------------------------------------------------------
// Small widgets

/// A small heading above a group of choices.
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.s),
      child: Semantics(
        header: true,
        child: Text(text, style: Theme.of(context).textTheme.titleSmall),
      ),
    );
  }
}

/// A text field for a number with a unit after it.
class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.suffix,
    required this.validator,
    this.decimal = true,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String suffix;
  final FormFieldValidator<String> validator;
  final bool decimal;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(labelText: label, suffixText: suffix),
      validator: validator,
      onChanged: onChanged == null ? null : (_) => onChanged(),
    );
  }
}

/// A soft info card with a title (no red, no warning colour): the hint for
/// people younger than 18 (owner's decision: the calculator still works) and
/// the hints about a low BMI.
class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    return AppCard(
      color: colors.tonal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_rounded, color: colors.onTonal),
          const SizedBox(width: Spacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall!.copyWith(
                    color: colors.onTonal,
                  ),
                ),
                const SizedBox(height: Spacing.xs),
                Text(
                  text,
                  style: theme.textTheme.bodyMedium!.copyWith(
                    color: colors.onTonal,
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
