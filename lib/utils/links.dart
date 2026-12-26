import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

import '../core/l10n.dart';
import '../widgets/common.dart';

Future<void> shareAppText(BuildContext context) async {
  try {
    await Share.share(
      context.l.tr('shareAppText'),
      subject: 'SweepBox',
    );
  } catch (_) {
    if (context.mounted) {
      showAppSnackBar(context, context.l.tr('operationFailed'));
    }
  }
}
