import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/tokens.dart';

/// A title above a group, such as "All alarms", with an optional [trailing]
/// text in a small round, such as a count, and an optional [action] at the
/// end, such as a button.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {this.trailing, this.action, super.key});

  final String text;
  final String? trailing;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Layout.gutter,
        Space.s20,
        Layout.gutter,
        Space.s12,
      ),
      child: Row(
        children: [
          Expanded(
            // One thing to a screen reader, such as "All alarms, 3".
            child: Semantics(
              header: true,
              label: trailing == null ? text : '$text, $trailing',
              excludeSemantics: true,
              child: Row(
                children: [
                  Flexible(child: Text(text, style: theme.titleLarge)),
                  if (trailing != null) ...[
                    const SizedBox(width: Space.s8 + 2),
                    Container(
                      constraints: const BoxConstraints(
                        minWidth: 26,
                        minHeight: 26,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: Space.s8,
                        vertical: 2,
                      ),
                      decoration: ShapeDecoration(
                        color: c.tint,
                        shape: const StadiumBorder(),
                      ),
                      child: Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: Text(
                          trailing!,
                          style: theme.titleSmall!.copyWith(
                            color: c.accentText,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}
