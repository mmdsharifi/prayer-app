import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// The back chevron, pointing the way the page came from: right in RTL
/// (Persian, Kurdish, Arabic), left in LTR. `CupertinoIcons.chevron_back`
/// does not mirror on its own.
class BackChevron extends StatelessWidget {
  final double? size;
  final Color? color;
  const BackChevron({super.key, this.size, this.color});

  @override
  Widget build(BuildContext context) => Icon(
    Directionality.of(context) == TextDirection.rtl
        ? CupertinoIcons.chevron_forward
        : CupertinoIcons.chevron_back,
    size: size,
    color: color,
  );
}

/// The one back button for every top bar: mirrored chevron, Persian tooltip.
class AppBackButton extends StatelessWidget {
  final double? size;
  final Color? color;
  const AppBackButton({super.key, this.size, this.color});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'بازگشت',
    icon: BackChevron(size: size, color: color),
    onPressed: () => Navigator.of(context).maybePop(),
  );
}
