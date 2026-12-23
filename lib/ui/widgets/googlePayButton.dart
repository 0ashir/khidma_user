import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

/// Google's own Google Pay button (PayButton API, see MainActivity.kt). Google
/// requires it instead of a drawn one; it follows Google's branding and the
/// phone's language by itself.
class GooglePayButton extends StatefulWidget {
  const GooglePayButton({
    required this.onPressed,
    this.busy = false,
    this.height = 50,
    this.radius = 9,
    super.key,
  });

  final VoidCallback onPressed;

  /// Shows a spinner over the button while the payment is going on.
  final bool busy;
  final double height;
  final double radius;

  @override
  State<GooglePayButton> createState() => _GooglePayButtonState();
}

class _GooglePayButtonState extends State<GooglePayButton> {
  MethodChannel? _channel;

  void _created(final int id) {
    _channel = MethodChannel('khidma/google_pay_button_$id')
      ..setMethodCallHandler((final call) async {
        if (call.method == 'tap' && !widget.busy) widget.onPressed();
      });
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(final BuildContext context) => SizedBox(
    height: widget.height,
    width: double.infinity,
    child: Stack(
      children: [
        Positioned.fill(
          child: AndroidView(
            viewType: 'khidma/google_pay_button',
            creationParams: {
              'allowedPaymentMethods': AfsGooglePay.buttonMethods,
              'radius': widget.radius,
            },
            creationParamsCodec: const StandardMessageCodec(),
            onPlatformViewCreated: _created,
            gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
              const Factory<TapGestureRecognizer>(TapGestureRecognizer.new),
            },
          ),
        ),
        if (widget.busy)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(widget.radius),
              ),
              child: const Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
