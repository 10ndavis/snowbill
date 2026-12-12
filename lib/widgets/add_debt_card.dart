import 'package:dotted_border/dotted_border.dart';
import 'package:material_ui/material_ui.dart';
import 'package:snowbill/theme.dart';
import 'package:snowbill/widgets/add_debt_sheet.dart';

class AddDebtCard extends StatelessWidget {
  const AddDebtCard({super.key});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('addDebt'),
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (BuildContext context) => const AddDebtSheet(),
        );
      },
      child: DottedBorder(
        options: RoundedRectDottedBorderOptions(
          radius: const Radius.circular(16),
          color: SnowbillColors.accent.withValues(alpha: 0.5),
          dashPattern: const [8, 5],
          strokeWidth: 1.5,
        ),
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add, color: SnowbillColors.accent, size: 20),
              SizedBox(width: 8),
              Text(
                'Add a debt',
                style: TextStyle(color: SnowbillColors.accent, fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
