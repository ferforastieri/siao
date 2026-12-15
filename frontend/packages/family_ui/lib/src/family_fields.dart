import 'package:flutter/material.dart';
import 'family_icons.dart';
import 'package:flutter/services.dart';

/// Altura padrão de campos de texto, selects e seletores de data.
const double familyFieldHeight = 40;

/// Espaçamento interno padrão dos campos para manter todos com a mesma altura.
const EdgeInsets familyFieldContentPadding = EdgeInsets.symmetric(
  horizontal: 14,
  vertical: 8,
);

class FamilySelectOption<T> {
  const FamilySelectOption({required this.value, required this.label});

  final T value;
  final String label;
}

class FamilyTextField extends StatelessWidget {
  const FamilyTextField({
    super.key,
    this.controller,
    this.initialValue,
    this.label,
    this.hint,
    this.decoration,
    this.obscureText = false,
    this.readOnly = false,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.validator,
    this.autovalidateMode,
    this.onSaved,
    this.onChanged,
    this.onSubmitted,
    this.prefixIcon,
    this.suffixIcon,
    this.enabled = true,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.expands = false,
    this.style,
    this.textAlign = TextAlign.start,
    this.inputFormatters,
    this.focusNode,
    this.onTap,
    this.onEditingComplete,
    this.scrollPadding = const EdgeInsets.all(20),
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.autofocus = false,
  });

  final TextEditingController? controller;
  final String? initialValue;
  final String? label;
  final String? hint;
  final InputDecoration? decoration;
  final bool obscureText;
  final bool readOnly;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final String? Function(String?)? validator;
  final AutovalidateMode? autovalidateMode;
  final void Function(String?)? onSaved;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final bool enabled;
  final int? maxLines;
  final int? minLines;
  final int? maxLength;
  final bool expands;
  final TextStyle? style;
  final TextAlign textAlign;
  final List<TextInputFormatter>? inputFormatters;
  final FocusNode? focusNode;
  final VoidCallback? onTap;
  final VoidCallback? onEditingComplete;
  final EdgeInsets scrollPadding;
  final bool autocorrect;
  final bool enableSuggestions;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      initialValue: initialValue,
      focusNode: focusNode,
      obscureText: obscureText,
      readOnly: readOnly,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      autofillHints: autofillHints,
      validator: validator,
      autovalidateMode: autovalidateMode,
      onSaved: onSaved,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
      enabled: enabled,
      maxLines: obscureText ? 1 : maxLines,
      minLines: minLines,
      maxLength: maxLength,
      expands: expands,
      style: style,
      textAlign: textAlign,
      inputFormatters: inputFormatters,
      onTap: onTap,
      onEditingComplete: onEditingComplete,
      scrollPadding: scrollPadding,
      autocorrect: autocorrect,
      enableSuggestions: enableSuggestions,
      autofocus: autofocus,
      decoration:
          decoration ??
          InputDecoration(
            labelText: label,
            hintText: hint,
            prefixIcon: prefixIcon,
            suffixIcon: suffixIcon,
          ),
    );
  }
}

class FamilySelect<T> extends StatefulWidget {
  const FamilySelect({
    super.key,
    required this.options,
    required this.onChanged,
    this.value,
    this.label,
    this.hint,
    this.enabled = true,
  });

  final List<FamilySelectOption<T>> options;
  final ValueChanged<T?>? onChanged;
  final T? value;
  final String? label;
  final String? hint;
  final bool enabled;

  @override
  State<FamilySelect<T>> createState() => _FamilySelectState<T>();
}

class _FamilySelectState<T> extends State<FamilySelect<T>> {
  final LayerLink _link = LayerLink();
  final GlobalKey _fieldKey = GlobalKey();
  OverlayEntry? _menu;
  bool _open = false;

  @override
  void dispose() {
    _removeMenu();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant FamilySelect<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && _open) {
      _closeMenu();
    }
  }

  void _removeMenu() {
    _menu?.remove();
    _menu = null;
  }

  void _closeMenu() {
    if (_menu == null) return;
    _removeMenu();
    if (mounted) {
      setState(() => _open = false);
    } else {
      _open = false;
    }
  }

  void _toggleMenu() {
    if (!widget.enabled) return;
    if (_open) {
      _closeMenu();
    } else {
      _openMenu();
    }
  }

  void _openMenu() {
    if (!mounted || _menu != null) return;
    final fieldContext = _fieldKey.currentContext;
    final fieldBox = fieldContext?.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context);
    final overlayBox = overlay.context.findRenderObject() as RenderBox?;
    if (fieldBox == null || overlayBox == null) return;
    final fieldSize = fieldBox.size;
    final origin = fieldBox.localToGlobal(Offset.zero, ancestor: overlayBox);
    final heightBelow =
        overlayBox.size.height -
        (origin.dy + fieldSize.height) -
        8 -
        MediaQuery.viewPaddingOf(context).bottom;
    final maxHeight = heightBelow.clamp(44.0, 420.0);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = widget.value;
    final entry = OverlayEntry(
      builder: (overlayContext) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _closeMenu,
            ),
          ),
          CompositedTransformFollower(
            link: _link,
            showWhenUnlinked: false,
            targetAnchor: Alignment.bottomLeft,
            followerAnchor: Alignment.topLeft,
            offset: const Offset(0, 6),
            child: Material(
              color: scheme.surface,
              elevation: 12,
              shadowColor: Colors.black.withValues(alpha: .20),
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: scheme.outlineVariant),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: fieldSize.width,
                  maxWidth: fieldSize.width,
                  maxHeight: maxHeight,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final option in widget.options)
                        _FamilySelectOptionRow<T>(
                          option: option,
                          selected: option.value == selected,
                          onTap: () {
                            _closeMenu();
                            widget.onChanged?.call(option.value);
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    _menu = entry;
    overlay.insert(entry);
    setState(() => _open = true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    FamilySelectOption<T>? selected;
    for (final option in widget.options) {
      if (option.value == widget.value) {
        selected = option;
        break;
      }
    }
    return CompositedTransformTarget(
      link: _link,
      child: Semantics(
        button: true,
        enabled: widget.enabled,
        label: widget.label,
        value: selected?.label ?? widget.hint,
        child: GestureDetector(
          key: _fieldKey,
          behavior: HitTestBehavior.opaque,
          onTap: widget.enabled ? _toggleMenu : null,
          child: InputDecorator(
            isEmpty: selected == null,
            isFocused: _open,
            decoration: InputDecoration(
              labelText: widget.label,
              hintText: widget.hint,
              enabled: widget.enabled,
              contentPadding: familyFieldContentPadding,
              constraints: const BoxConstraints(minHeight: familyFieldHeight),
              suffixIcon: Icon(
                Icons.keyboard_arrow_down_rounded,
                color: scheme.onSurfaceVariant,
              ),
              prefixIconConstraints: const BoxConstraints.tightFor(
                width: familyFieldHeight,
                height: familyFieldHeight,
              ),
              suffixIconConstraints: const BoxConstraints.tightFor(
                width: familyFieldHeight,
                height: familyFieldHeight,
              ),
            ),
            child: Text(
              selected?.label ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onSurface,
                height: 1.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FamilySelectOptionRow<T> extends StatelessWidget {
  const _FamilySelectOptionRow({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final FamilySelectOption<T> option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: familyFieldHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? scheme.primary : scheme.onSurface,
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 8),
                Icon(Icons.check_rounded, size: 18, color: scheme.primary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class FamilyDatePicker {
  const FamilyDatePicker._();

  static Future<DateTime?> show(
    BuildContext context, {
    DateTime? initialDate,
    DateTime? firstDate,
    DateTime? lastDate,
    String? helpText,
  }) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: initialDate ?? now,
      firstDate: firstDate ?? DateTime(1900),
      lastDate: lastDate ?? DateTime(now.year + 20),
      helpText: helpText,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            datePickerTheme: DatePickerThemeData(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}

class FamilyDateField extends StatelessWidget {
  const FamilyDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
    this.enabled = true,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final formatted = value == null
        ? 'Selecionar data'
        : '${value!.day.toString().padLeft(2, '0')}/'
              '${value!.month.toString().padLeft(2, '0')}/'
              '${value!.year}';
    return InkWell(
      onTap: enabled
          ? () async {
              final picked = await FamilyDatePicker.show(
                context,
                initialDate: value,
                firstDate: firstDate,
                lastDate: lastDate,
                helpText: label,
              );
              if (picked != null) onChanged(picked);
            }
          : null,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          enabled: enabled,
          contentPadding: familyFieldContentPadding,
          constraints: const BoxConstraints(minHeight: familyFieldHeight),
          prefixIconConstraints: const BoxConstraints.tightFor(
            width: familyFieldHeight,
            height: familyFieldHeight,
          ),
          suffixIconConstraints: const BoxConstraints.tightFor(
            width: familyFieldHeight,
            height: familyFieldHeight,
          ),
          suffixIcon: const Icon(FamilyIcons.calendarTodayOutlined, size: 18),
        ),
        child: Text(formatted),
      ),
    );
  }
}
