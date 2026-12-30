import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

/// ADD / − n + button for a service.
///
/// Optimistic: a tap changes the number on screen at once and the cart is
/// updated on the server in the background. Taps made while a request is
/// running are merged, so only the latest number is sent next. If the server
/// refuses, the number goes back to what the cart really holds and the error
/// is shown.
class AddButton extends StatefulWidget {
  const AddButton({
    required this.alreadyAddedQuantity,
    required this.serviceId,
    required this.maximumAllowedQuantity,
    final Key? key,
    this.height,
    this.width,
    this.isProviderAvailableAtLocation,
    this.addButtonWithIcon,
    this.padding,
    this.backgroundColor,
    this.serviceProviderName,
    this.iconSize,
    this.countFontSize,
    this.plusIconLabel,
    required this.providerId,
  }) : super(key: key);

  final String serviceId;
  final String providerId;
  final String? isProviderAvailableAtLocation;
  final int maximumAllowedQuantity;
  final int alreadyAddedQuantity;
  final double? height;
  final double? width;
  final bool? addButtonWithIcon;
  final Color? backgroundColor;
  final double? padding;
  final String? serviceProviderName;
  final double? iconSize;
  final double? countFontSize;

  /// When set, the ADD state shows a plus icon followed by this label.
  final String? plusIconLabel;

  @override
  State<AddButton> createState() => _AddButtonState();
}

class _AddButtonState extends State<AddButton> {
  /// Number the user asked for and that the server has not confirmed yet.
  int? _target;
  bool _sending = false;

  int get _shown => _target ?? widget.alreadyAddedQuantity;

  bool get _unavailable => widget.isProviderAvailableAtLocation == '0';

  @override
  void didUpdateWidget(covariant final AddButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The cart caught up with what the user asked for.
    if (!_sending && _target == widget.alreadyAddedQuantity) {
      _target = null;
    }
  }

  bool _askLoginIfGuest() {
    if (context.read<AuthenticationCubit>().state is! UnAuthenticatedState) {
      return false;
    }
    UiUtils.showBottomSheet(
      context: context,
      enableDrag: true,
      isScrollControlled: true,
      useSafeArea: true,
      child: const LoginRequiredBottomSheet(),
    );
    return true;
  }

  /// Same checks as before: provider limits and the cart count limits.
  bool _canIncrease() {
    if (_shown >= widget.maximumAllowedQuantity) {
      UiUtils.showMessage(
        context,
        'maximumLimitReached'.translate(context: context),
        ToastificationType.warning,
      );
      return false;
    }
    final cartSettings = context.read<SystemSettingCubit>().cartSettings;
    final restrictionError = context.read<CartCubit>().checkCartRestrictions(
      providerId: widget.providerId,
      maxItemsPerProvider: cartSettings?.maxItemsPerProvider ?? 5,
      maxCartsPerUser: cartSettings?.maxCartsPerUser ?? 3,
    );
    if (restrictionError != null) {
      UiUtils.showMessage(
        context,
        restrictionError.translate(context: context),
        ToastificationType.warning,
      );
      return false;
    }
    return true;
  }

  void _onAddFirst() {
    if (_unavailable) {
      UiUtils.showMessage(
        context,
        'currentlyNotAvailableAtSelectedAddress'.translate(context: context),
        ToastificationType.warning,
      );
      return;
    }
    if (_askLoginIfGuest() || !_canIncrease()) return;
    _setTarget(1);
  }

  void _onPlus() {
    if (_askLoginIfGuest() || !_canIncrease()) return;
    _setTarget(_shown + 1);
  }

  void _onMinus() {
    if (_askLoginIfGuest() || _shown <= 0) return;
    _setTarget(_shown - 1);
  }

  void _setTarget(final int value) {
    setState(() => _target = value);
    _sync();
  }

  /// Sends the latest wanted number; runs again if more taps came meanwhile.
  Future<void> _sync() async {
    if (_sending || !mounted) return;
    final int? wanted = _target;
    if (wanted == null || wanted == widget.alreadyAddedQuantity) {
      if (wanted != null) setState(() => _target = null);
      return;
    }
    _sending = true;
    bool ok;
    try {
      ok = wanted <= 0 ? await _remove() : await _add(wanted);
    } catch (_) {
      ok = false;
    }
    _sending = false;
    if (!mounted) return;
    if (!ok) {
      // Server refused: show what the cart really holds.
      setState(() => _target = null);
      return;
    }
    if (_target != wanted) {
      _sync(); // more taps came while this one was sending
    } else if (widget.alreadyAddedQuantity == wanted) {
      setState(() => _target = null);
    }
  }

  Future<bool> _add(final int quantity) async {
    final cubit = context.read<AddServiceIntoCartCubit>();
    await cubit.addServiceIntoCart(
      serviceId: int.parse(widget.serviceId),
      quantity: quantity,
      serviceProviderId: widget.providerId,
      serviceProviderName: widget.serviceProviderName,
      cartCubit: context.read<CartCubit>(),
    );
    final state = cubit.state;
    return state is AddServiceIntoCartSuccess && !state.error;
  }

  Future<bool> _remove() async {
    final cubit = context.read<RemoveServiceFromCartCubit>();
    await cubit.removeServiceFromCart(
      serviceId: int.parse(widget.serviceId),
      providerId: widget.providerId,
    );
    final state = cubit.state;
    return state is RemoveServiceFromCartSuccess && !state.error;
  }

  @override
  Widget build(final BuildContext context) {
    return BlocListener<AddServiceIntoCartCubit, AddServiceIntoCartState>(
      listener: (final context, final state) {
        if (state is AddServiceIntoCartFailure) {
          UiUtils.showMessage(
            context,
            state.errorMessage,
            ToastificationType.error,
          );
        }
        if (state is AddServiceIntoCartSuccess) {
          if (state.error == false) {
            context.read<CartCubit>().updateCartDetails(state.cartDetails);
          } else {
            UiUtils.showMessage(
              context,
              state.successMessage,
              ToastificationType.error,
            );
          }
        }
      },
      child: BlocListener<RemoveServiceFromCartCubit, RemoveServiceFromCartState>(
        listener: (final context, final state) {
          if (state is RemoveServiceFromCartFailure) {
            UiUtils.showMessage(
              context,
              state.errorMessage,
              ToastificationType.error,
            );
          }
          if (state is RemoveServiceFromCartSuccess && state.error == false) {
            final removedCart = state.cartDetails;
            final hasValidCart =
                removedCart != null &&
                (removedCart.carId?.isNotEmpty ?? false) &&
                (int.tryParse(removedCart.totalQuantity ?? '0') ?? 0) > 0;
            if (hasValidCart) {
              context.read<CartCubit>().updateCartDetails(removedCart);
            } else {
              context.read<CartCubit>().getCartDetails(isReorderCart: false);
            }
          }
        },
        child: _shown <= 0 ? _buildAdd() : _buildCounter(),
      ),
    );
  }

  Color get _addColor =>
      _unavailable ? context.colors.textTertiary : context.colors.textBrand;

  Widget _buildAdd() {
    if (widget.addButtonWithIcon == true) {
      return CustomInkWellContainer(
        onTap: _onAddFirst,
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CustomText(
                'add'.translate(context: context),
                textAlign: TextAlign.left,
                color: _addColor,
                fontSize: 14,
              ),
              const CustomSizedBox(width: 10),
              Icon(
                Icons.add_circle_rounded,
                color: context.colors.iconBrand,
                size: 20,
              ),
            ],
          ),
        ),
      );
    }
    return CustomInkWellContainer(
      onTap: _onAddFirst,
      child: CustomContainer(
        borderRadius: UiUtils.borderRadiusOf8,
        color: widget.backgroundColor,
        border: Border.all(color: context.colors.borderBrand),
        height: widget.height ?? 35,
        width: widget.padding != null ? null : (widget.width ?? 80),
        padding: widget.padding != null
            ? EdgeInsets.symmetric(horizontal: widget.padding!)
            : null,
        child: Center(
          child: widget.plusIconLabel != null
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add_circle_outline_rounded,
                      size: 17,
                      color: _addColor,
                    ),
                    const SizedBox(width: 4),
                    CustomText(
                      widget.plusIconLabel!,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _addColor,
                    ),
                  ],
                )
              : CustomText(
                  'add'.translate(context: context),
                  textAlign: TextAlign.center,
                  color: _addColor,
                  fontSize: 14,
                ),
        ),
      ),
    );
  }

  Widget _buildCounter() {
    final double iconSize = widget.iconSize ?? 24;
    return CustomContainer(
      height: widget.height ?? 35,
      width: widget.padding != null ? null : (widget.width ?? 80),
      padding: widget.padding != null
          ? EdgeInsets.symmetric(horizontal: widget.padding!)
          : null,
      color: widget.backgroundColor,
      border: Border.all(color: context.colors.borderBrand),
      borderRadius: UiUtils.borderRadiusOf8,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          CustomInkWellContainer(
            onTap: _onMinus,
            child: Icon(
              _shown == 1 ? Icons.delete_outline : Icons.remove,
              size: iconSize,
              color: context.colors.iconBrand,
            ),
          ),
          CustomText(
            _shown.toString(),
            color: context.colors.textBrand,
            fontSize: widget.countFontSize ?? 16,
            fontWeight: FontWeight.w500,
          ),
          CustomInkWellContainer(
            onTap: _onPlus,
            child: Icon(
              Icons.add,
              size: iconSize,
              color: context.colors.iconBrand,
            ),
          ),
        ],
      ),
    );
  }
}
