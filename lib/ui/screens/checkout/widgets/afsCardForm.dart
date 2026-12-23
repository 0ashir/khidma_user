import 'dart:ui' show ImageFilter;

import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'afsUiPreview.dart';
import 'paymentMethodSelector.dart';

/// The AFS card fields inside the checkout page, under the card choice.
class AfsCardForm extends StatefulWidget {
  const AfsCardForm({required this.controller, super.key});

  final AfsFormController controller;

  @override
  State<AfsCardForm> createState() => _AfsCardFormState();
}

class _AfsCardFormState extends State<AfsCardForm> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.controller.status == AfsFormStatus.idle) _open();
    });
  }

  void _open() => widget.controller.openForm(arabic: isArabicApp(context));

  @override
  Widget build(final BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (final context, _) {
      final AfsFormController form = widget.controller;
      if (form.status == AfsFormStatus.error) {
        return _box(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                afsText(context, 'cardFormFailed'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.colors.textSecondary,
                  fontSize: 13,
                ),
              ),
              TextButton(
                onPressed: _open,
                child: Text(afsText(context, 'tryAgain')),
              ),
            ],
          ),
        );
      }
      final bool ready = form.status == AfsFormStatus.ready;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: ready ? form.height : 180,
        margin: const EdgeInsets.only(top: 4),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
        child: Stack(
          children: [
            if (form.status != AfsFormStatus.idle && !form.isLent)
              Positioned.fill(
                child: Opacity(
                  opacity: ready ? 1 : 0.01,
                  child: WebViewWidget(
                    key: ObjectKey(form.web),
                    controller: form.web,
                  ),
                ),
              ),
            if (form.isPaying)
              const Positioned.fill(child: _PayingCover())
            else if (!ready || form.isLent)
              Center(
                child: CustomCircularProgressIndicator(
                  color: context.colors.textBrand,
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _box({required final Widget child}) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 6, bottom: 4),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: context.colors.backgroundSecondary,
      borderRadius: BorderRadius.circular(12),
    ),
    child: child,
  );
}

/// The blurred form with a loader. A blur of the web view itself would show the
/// bank's pages passing by, so this covers it with a blurred copy of the form.
class _PayingCover extends StatelessWidget {
  const _PayingCover();

  @override
  Widget build(final BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 200),
    builder: (_, final opacity, final child) =>
        Opacity(opacity: opacity, child: child),
    child: ColoredBox(
      color: afsPanelColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            child: ExcludeFocus(
              child: IgnorePointer(
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                  child: const SingleChildScrollView(
                    physics: NeverScrollableScrollPhysics(),
                    child: AfsCardFormPreview(filled: true),
                  ),
                ),
              ),
            ),
          ),
          CustomCircularProgressIndicator(color: context.colors.textBrand),
        ],
      ),
    ),
  );
}

/// Scrolls [child] into the free space above the keyboard when the customer
/// types in it. The card fields are a web page, so Flutter does not do this by
/// itself.
class AboveKeyboard extends StatefulWidget {
  const AboveKeyboard({required this.child, super.key});

  final Widget child;

  @override
  State<AboveKeyboard> createState() => AboveKeyboardState();
}

class AboveKeyboardState extends State<AboveKeyboard>
    with WidgetsBindingObserver {
  double _keyboard = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _keyboard = View.of(context).viewInsets.bottom;
  }

  /// Called for every step of the keyboard's opening. There is only room to
  /// scroll once it is fully open, so the last step counts.
  @override
  void didChangeMetrics() {
    if (!mounted) return;
    final double before = _keyboard;
    _keyboard = View.of(context).viewInsets.bottom;
    if (_keyboard > before && !_typingElsewhere) show();
  }

  bool get _typingElsewhere =>
      ModalRoute.of(context)?.isCurrent == false || _otherFieldFocused;

  bool get _otherFieldFocused {
    final BuildContext? field = FocusManager.instance.primaryFocus?.context;
    return field != null &&
        field.findAncestorWidgetOfExactType<EditableText>() != null &&
        field.findAncestorStateOfType<AboveKeyboardState>() != this;
  }

  void show() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.05,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(final BuildContext context) => Listener(
    // A text field of the app does not notice that the web page is tapped.
    // Done on touch down: later it would close the web page's own keyboard.
    onPointerDown: (_) {
      if (_otherFieldFocused) FocusManager.instance.primaryFocus?.unfocus();
    },
    child: widget.child,
  );
}
