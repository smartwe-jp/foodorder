import 'package:flutter/material.dart';

typedef KioskTapBuilder = Widget Function(
  BuildContext context,
  bool pressed,
  Widget child,
);

class KioskTapSettings extends InheritedNotifier<ValueNotifier<bool>> {
  const KioskTapSettings({
    super.key,
    required ValueNotifier<bool> quickTapEnabled,
    required super.child,
  }) : super(notifier: quickTapEnabled);
}

class KioskTap extends StatelessWidget {
  /// Overrides the device setting for this control.
  final bool? quickTapEnabled;
  final Widget child;
  final VoidCallback? onTap;
  final bool enabled;
  final HitTestBehavior behavior;
  final EdgeInsetsGeometry touchPadding;
  final double moveTolerance;
  final double releaseTolerance;
  final Duration maxTapDuration;
  final Duration debounceDuration;
  final ValueChanged<bool>? onPressedChanged;
  final KioskTapBuilder? builder;

  const KioskTap({
    Key? key,
    required this.child,
    this.onTap,
    this.quickTapEnabled,
    this.enabled = true,
    this.behavior = HitTestBehavior.opaque,
    this.touchPadding = EdgeInsets.zero,
    this.moveTolerance = 80,
    this.releaseTolerance = 32,
    this.maxTapDuration = const Duration(milliseconds: 900),
    this.debounceDuration = const Duration(milliseconds: 350),
    this.onPressedChanged,
    this.builder,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final quick = quickTapEnabled ??
        context
            .dependOnInheritedWidgetOfExactType<KioskTapSettings>()
            ?.notifier
            ?.value ??
        true;
    return _KioskTapControl(key: ValueKey(quick), config: this, quick: quick);
  }
}

class _KioskTapControl extends StatefulWidget {
  const _KioskTapControl(
      {required super.key, required this.config, required this.quick});

  final KioskTap config;
  final bool quick;

  @override
  State<_KioskTapControl> createState() => _KioskTapState();
}

class _KioskTapState extends State<_KioskTapControl> {
  KioskTap get config => widget.config;
  int? _activePointer;
  Offset? _downPosition;
  DateTime? _downTime;
  DateTime? _lastTapTime;
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
    config.onPressedChanged?.call(value);
  }

  bool _containsGlobalPosition(Offset globalPosition, {double inflate = 0}) {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return false;

    final localPosition = renderObject.globalToLocal(globalPosition);
    final rect = Offset.zero & renderObject.size;
    return rect.inflate(inflate).contains(localPosition);
  }

  bool _canTriggerTap() {
    final now = DateTime.now();
    final lastTapTime = _lastTapTime;
    if (lastTapTime == null) return true;
    return now.difference(lastTapTime) >= config.debounceDuration;
  }

  void _triggerTap() {
    if (!config.enabled || config.onTap == null || !_canTriggerTap()) return;
    _lastTapTime = DateTime.now();
    config.onTap?.call();
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!config.enabled || config.onTap == null || _activePointer != null) {
      return;
    }

    _activePointer = event.pointer;
    _downPosition = event.position;
    _downTime = DateTime.now();
    _setPressed(true);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer) return;

    final downPosition = _downPosition;
    if (downPosition == null) return;

    final movedTooFar =
        (event.position - downPosition).distance > config.moveTolerance;
    final stillNearButton = _containsGlobalPosition(
      event.position,
      inflate: config.releaseTolerance,
    );

    _setPressed(!movedTooFar || stillNearButton);
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.pointer != _activePointer) return;

    final downPosition = _downPosition;
    final downTime = _downTime;
    final wasPressed = _pressed;

    _activePointer = null;
    _downPosition = null;
    _downTime = null;
    _setPressed(false);

    if (!config.enabled ||
        config.onTap == null ||
        downPosition == null ||
        downTime == null ||
        !wasPressed) {
      return;
    }

    final duration = DateTime.now().difference(downTime);
    final distance = (event.position - downPosition).distance;
    final releasedNearButton = _containsGlobalPosition(
      event.position,
      inflate: config.releaseTolerance,
    );

    if (duration <= config.maxTapDuration &&
        (distance <= config.moveTolerance || releasedNearButton)) {
      _triggerTap();
    }
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    _downPosition = null;
    _downTime = null;
    _setPressed(false);
  }

  @override
  Widget build(BuildContext context) {
    final content = config.builder == null
        ? config.child
        : config.builder!(context, _pressed, config.child);

    final padded = Padding(padding: config.touchPadding, child: content);
    if (!widget.quick) {
      final enabled = config.enabled && config.onTap != null;
      return GestureDetector(
        behavior: config.behavior,
        onTapDown: enabled ? (_) => _setPressed(true) : null,
        onTapCancel: enabled ? () => _setPressed(false) : null,
        onTapUp: enabled ? (_) => _setPressed(false) : null,
        onTap: enabled ? _triggerTap : null,
        child: padded,
      );
    }

    return Listener(
      behavior: config.behavior,
      onPointerDown: _handlePointerDown,
      onPointerMove: _handlePointerMove,
      onPointerUp: _handlePointerUp,
      onPointerCancel: _handlePointerCancel,
      child: padded,
    );
  }
}
