import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pad_input/pad_input.dart';

import 'pad_core.dart';
import 'theme.dart';

/// Asks for a short text (a name, a sticker's word). With a controller
/// ([pad]: its kind) it is typed on an on-screen keyboard: the d-pad
/// moves, south types, west rubs out, north is a space, Select changes
/// case, Start is done and east cancels. Otherwise it is a text box
/// (a keyboard, or the phone's own).
///
/// [allowed]: one character that may be typed; [upper]: capitals only.
Future<String?> askText(
  BuildContext context, {
  required String title,
  String initial = '',
  int maxLength = 24,
  RegExp? allowed,
  bool upper = false,
  PadKind? pad,
}) => showDialog<String>(
  context: context,
  builder: (context) => Theme(
    data: Cc.theme(),
    child: pad == null
        ? _TextBox(
            title: title,
            initial: initial,
            maxLength: maxLength,
            allowed: allowed,
            upper: upper,
          )
        : PadKeyboard(
            title: title,
            initial: initial,
            maxLength: maxLength,
            allowed: allowed,
            upper: upper,
            kind: pad,
          ),
  ),
);

class _TextBox extends StatefulWidget {
  const _TextBox({
    required this.title,
    required this.initial,
    required this.maxLength,
    required this.allowed,
    required this.upper,
  });
  final String title, initial;
  final int maxLength;
  final RegExp? allowed;
  final bool upper;

  @override
  State<_TextBox> createState() => _TextBoxState();
}

class _TextBoxState extends State<_TextBox> {
  late final _text = TextEditingController(text: widget.initial)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initial.length,
    );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() => Navigator.pop(
    context,
    widget.upper ? _text.text.trim().toUpperCase() : _text.text.trim(),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.title.toUpperCase(),
      style: Cc.head(22, color: Cc.amber),
    ),
    content: TextField(
      key: const Key('askText'),
      controller: _text,
      autofocus: true,
      style: Cc.head(18, color: Cc.text),
      maxLength: widget.maxLength,
      textCapitalization: widget.upper
          ? TextCapitalization.characters
          : TextCapitalization.words,
      inputFormatters: [
        if (widget.allowed case final a?)
          TextInputFormatter.withFunction(
            (old, now) => now.text.split('').every(a.hasMatch) ? now : old,
          ),
      ],
      onSubmitted: (_) => _done(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text('Cancel', style: Cc.head(18, color: Cc.dim)),
      ),
      TextButton(
        onPressed: _done,
        child: Text('Done', style: Cc.head(18, color: Cc.amber)),
      ),
    ],
  );
}

/// The on-screen keyboard a controller types on.
class PadKeyboard extends StatefulWidget {
  const PadKeyboard({
    super.key,
    required this.title,
    required this.kind,
    this.initial = '',
    this.maxLength = 24,
    this.allowed,
    this.upper = false,
  });
  final String title, initial;
  final int maxLength;
  final RegExp? allowed;
  final bool upper;
  final PadKind kind;

  @override
  State<PadKeyboard> createState() => PadKeyboardState();
}

class PadKeyboardState extends State<PadKeyboard> {
  static const _rows = ['1234567890', 'QWERTYUIOP', "ASDFGHJKL'", 'ZXCVBNM-!?'];

  late String text = widget.initial;
  late bool _caps = widget.upper || widget.initial.isEmpty;

  bool _may(String c) => widget.allowed?.hasMatch(c) ?? true;

  void type(String c) {
    if (text.length >= widget.maxLength || !_may(c)) return;
    setState(() {
      text += _caps ? c.toUpperCase() : c.toLowerCase();
      // (A name starts with a capital, then goes on in small letters.)
      if (!widget.upper) _caps = c == ' ';
    });
  }

  /// A key of a real keyboard: it types here too. Backspace rubs out and
  /// does nothing else (it never closes the keyboard), Enter is done,
  /// Escape cancels. The arrows and a controller's own keys go on to the
  /// cursor.
  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final k = e.logicalKey;
    if (isGameButtonKey(k)) return KeyEventResult.ignored;
    final down = e is KeyDownEvent || e is KeyRepeatEvent;
    if (k == LogicalKeyboardKey.backspace || k == LogicalKeyboardKey.delete) {
      if (down) rubOut();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.escape) {
      if (e is KeyDownEvent) Navigator.pop(context);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) {
      if (e is KeyDownEvent) done();
      return KeyEventResult.handled;
    }
    final c = e.character;
    if (c == null || c.length != 1 || c.codeUnitAt(0) < 0x20) {
      return KeyEventResult.ignored;
    }
    if (down && text.length < widget.maxLength && _may(c)) {
      setState(() {
        text += widget.upper ? c.toUpperCase() : c;
        if (!widget.upper) _caps = c == ' ';
      });
    }
    return KeyEventResult.handled;
  }

  void rubOut() {
    if (text.isEmpty) return;
    setState(() {
      text = text.substring(0, text.length - 1);
      if (!widget.upper && text.isEmpty) _caps = true;
    });
  }

  void shift() {
    if (!widget.upper) setState(() => _caps = !_caps);
  }

  void done() => Navigator.pop(context, text.trim());

  /// The buttons that type without moving the cursor.
  bool _onPad(PadButton b) {
    switch (b) {
      case PadButton.west:
        rubOut();
      case PadButton.north:
        type(' ');
      case PadButton.select:
        shift();
      case PadButton.start:
        done();
      default:
        return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width;
    // Ten keys across: as big as the screen lets them be (a TV: 64).
    final key = ((wide - 56) / 10).clamp(34.0, 64.0);
    Widget hint(PadButton b, String what) => Padding(
      padding: const EdgeInsets.only(right: 14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PadGlyph(b, widget.kind, size: key > 50 ? 26 : 20),
          const SizedBox(width: 5),
          Text(what, style: Cc.label(key > 50 ? 18 : 13, color: Cc.text)),
        ],
      ),
    );
    // (It takes the controller while it is open: the d-pad moves over the
    // keys, A presses one, B cancels.)
    return PadScope(
      onButton: _onPad,
      autofocus: false,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _onKey,
        child: _dialog(key, hint),
      ),
    );
  }

  Widget _dialog(double key, Widget Function(PadButton, String) hint) {
    return Dialog(
      insetPadding: const EdgeInsets.all(8),
      backgroundColor: Cc.panel,
      shape: const RoundedRectangleBorder(
        side: BorderSide(color: Cc.bevelHi, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.title.toUpperCase(),
                style: Cc.head(key > 50 ? 20 : 14, color: Cc.amber),
              ),
              const SizedBox(height: 6),
              Container(
                width: key * 10,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Cc.ink,
                  border: Border.all(color: Cc.cyan, width: 2),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              text,
                              key: const Key('padText'),
                              maxLines: 1,
                              overflow: TextOverflow.fade,
                              softWrap: false,
                              style: Cc.head(key > 50 ? 30 : 20),
                            ),
                          ),
                          // The caret (drawn: the font has no block for it).
                          Container(
                            width: key > 50 ? 16 : 11,
                            height: 3,
                            margin: EdgeInsets.only(
                              left: 2,
                              top: key > 50 ? 22 : 15,
                            ),
                            color: Cc.amber,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${text.length}/${widget.maxLength}',
                      style: Cc.small(key > 50 ? 16 : 12, color: Cc.dim),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              FocusTraversalGroup(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (r, row) in _rows.indexed)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final c in row.split(''))
                            _Key(
                              width: key,
                              height: key,
                              label: _caps ? c : c.toLowerCase(),
                              enabled: _may(c),
                              // (With a name already there the cursor starts on
                              // DONE: A keeps it.)
                              autofocus:
                                  r == 1 && c == 'Q' && widget.initial.isEmpty,
                              onTap: () => type(c),
                            ),
                        ],
                      ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _Key(
                          width: key * 2,
                          height: key,
                          label: _caps ? 'ABC' : 'abc',
                          enabled: !widget.upper,
                          onTap: shift,
                        ),
                        _Key(
                          width: key * 3,
                          height: key,
                          label: 'SPACE',
                          enabled: _may(' '),
                          onTap: () => type(' '),
                        ),
                        _Key(
                          width: key * 2,
                          height: key,
                          icon: Icons.backspace_outlined,
                          onTap: rubOut,
                        ),
                        _Key(
                          width: key * 3,
                          height: key,
                          label: 'DONE',
                          strong: true,
                          autofocus: widget.initial.isNotEmpty,
                          onTap: done,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: key * 10,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      hint(PadButton.south, 'Type'),
                      hint(PadButton.west, 'Rub out'),
                      hint(PadButton.north, 'Space'),
                      if (!widget.upper) hint(PadButton.select, 'Aa'),
                      hint(PadButton.start, 'Done'),
                      hint(PadButton.east, 'Cancel'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Key extends StatefulWidget {
  const _Key({
    required this.width,
    required this.height,
    required this.onTap,
    this.label,
    this.icon,
    this.enabled = true,
    this.strong = false,
    this.autofocus = false,
  });
  final double width, height;
  final String? label;
  final IconData? icon;
  final bool enabled, strong, autofocus;
  final VoidCallback onTap;

  @override
  State<_Key> createState() => _KeyState();
}

class _KeyState extends State<_Key> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.enabled;
    final ink = !on
        ? Cc.line
        : widget.strong
        ? Cc.ink
        : Cc.text;
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: InkWell(
          autofocus: widget.autofocus,
          canRequestFocus: on,
          onTap: on ? widget.onTap : null,
          onFocusChange: (f) => setState(() => _focused = f),
          focusColor: Colors.transparent,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _focused
                  ? Cc.panelHi
                  : widget.strong
                  ? Cc.orange
                  : Cc.night,
              border: Border.all(
                color: _focused ? Cc.cyan : Cc.line,
                width: _focused ? 3 : 1,
              ),
            ),
            child: widget.icon != null
                ? Icon(widget.icon, color: ink, size: widget.height * 0.42)
                : Text(
                    widget.label!,
                    style: Cc.head(
                      (widget.label!.length > 1 ? 0.3 : 0.44) * widget.height,
                      color: _focused && widget.strong ? Cc.text : ink,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
