// Accessible date picker: the shared entry point every
// feature uses instead of the framework date picker dialog.
//
// Why it exists: the framework Material 3 date picker dialog
// is 328dp wide with 12dp of grid padding, so on a 360dp
// phone each calendar day cell is only about 43.4dp wide —
// below the 48dp minimum tap target. Widening the dialog to
// the full screen width on narrow screens makes each day
// cell exactly 48dp; on wider screens the dialog keeps its
// standard size. Below 360dp seven 48dp columns plus grid
// padding cannot fit the screen at all, so the picker opens
// in text-input entry mode there instead of presenting
// undersized day targets. Dependencies: material_ui only;
// no backend or permission involvement.
import 'package:material_ui/material_ui.dart';

/// Shows the standard date picker dialog, widened on narrow
/// screens so calendar day cells meet the 48dp tap-target
/// minimum. Arguments mirror the framework picker.
Future<DateTime?> showAccessibleDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  final narrow = MediaQuery.sizeOf(context).width < 360;
  return showDatePicker(
    context: context,
    initialDate: initialDate,
    firstDate: firstDate,
    lastDate: lastDate,
    initialEntryMode: narrow
        ? DatePickerEntryMode.input
        : DatePickerEntryMode.calendar,
    builder: (context, child) {
      final size = MediaQuery.sizeOf(context);
      // The dialog subtracts its own 16dp horizontal inset
      // padding from the constraints it is given, so offering
      // screen-width-plus-insets lets it reach the full
      // screen width (day cells 48dp at 360dp) while wider
      // screens keep the standard dialog size.
      return OverflowBox(
        maxWidth: size.width + 32,
        maxHeight: size.height,
        child: child,
      );
    },
  );
}
