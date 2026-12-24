import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/components/record.dart';
import 'package:shuffle_alarm/design/fonts.dart';
import 'package:shuffle_alarm/design/tokens.dart';

/// The name of the app as a wordmark: a small record, and `wakemix`,
/// lowercase.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const RecordMark(),
        const SizedBox(width: Space.s8 + 2),
        Text(
          'wakemix',
          semanticsLabel: 'Wakemix',
          style: WakemixFonts.headingStyle(
            size: TypeScale.pageAbove,
            color: WakemixColors.of(context).text,
          ),
        ),
      ],
    );
  }
}
