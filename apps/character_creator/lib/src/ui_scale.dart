// The whole interface is sized to the screen: it is laid out on a canvas
// about 720 high and drawn larger on anything bigger, so a 1080p or 4K TV
// (whatever Windows' own scaling is set to) shows the same big text and
// buttons, read from across the room. Phones and the Retroid are small
// already and stay as they are.
import 'dart:math' as math;

import 'package:app_shell/app_shell.dart';
import 'package:material_ui/material_ui.dart';

/// Makes everything bigger still, for whoever wants it.
const textSizeSetting = ChoiceSetting(
  key: 'textSize',
  title: 'Text size',
  subtitle: 'Makes everything on screen bigger',
  defaultValue: 'normal',
  choices: textSizes,
);

const textSizes = {
  'normal': 'Normal',
  'large': 'Large',
  'larger': 'Larger',
  'largest': 'Largest',
};

double _boost(String size) => switch (size) {
  'large' => 1.15,
  'larger' => 1.3,
  'largest' => 1.5,
  _ => 1,
};

/// The canvas a big screen is laid out on: this high, and at least this
/// wide.
const double canvasHeight = 720, canvasWidth = 1180;

/// How many times larger than its layout a screen of [size] is drawn.
double uiScaleFor(Size size, {String textSize = 'normal'}) {
  if (size.isEmpty) return 1;
  final wide = size.height <= size.width * 1.15;
  // (A screen below the canvas's size is laid out as it is.)
  final fit = wide
      ? math.max(
          1.0,
          math.min(size.height / canvasHeight, size.width / canvasWidth),
        )
      : 1.0;
  // (The text size never leaves less than a small phone's room.)
  final most = math.max(1.0, math.min(size.width, size.height) / 340);
  return math.min(fit * _boost(textSize), math.max(fit, most));
}

/// Lays [child] out on the canvas and draws it at the screen's size.
class UiScale extends StatelessWidget {
  const UiScale({super.key, required this.child});
  final Widget child;

  /// [AppShellConfig.appBuilder]: every page and dialog of the app.
  static Widget wrap(BuildContext context, Widget? child) =>
      UiScale(child: child ?? const SizedBox());

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final shell = context.dependOnInheritedWidgetOfExactType<Shell>();
    final k = uiScaleFor(
      mq.size,
      textSize: shell?.services.settings.get(textSizeSetting) ?? 'normal',
    );
    if ((k - 1).abs() < 0.01) return child;
    final size = mq.size / k;
    return MediaQuery(
      data: mq.copyWith(
        size: size,
        devicePixelRatio: mq.devicePixelRatio * k,
        padding: mq.padding * (1 / k),
        viewPadding: mq.viewPadding * (1 / k),
        viewInsets: mq.viewInsets * (1 / k),
      ),
      child: FittedBox(
        fit: BoxFit.fill,
        child: SizedBox(width: size.width, height: size.height, child: child),
      ),
    );
  }
}
