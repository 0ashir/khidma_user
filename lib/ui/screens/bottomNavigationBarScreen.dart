import 'package:e_demand/app/generalImports.dart';
import 'package:e_demand/ui/widgets/chatUnreadCountBadge.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class CustomNavigationBar extends StatefulWidget {
  const CustomNavigationBar({final Key? key}) : super(key: key);

  @override
  State<CustomNavigationBar> createState() => CustomNavigationBarState();

  static Route route(final RouteSettings routeSettings) => CupertinoPageRoute(
    builder: (final BuildContext context) =>
        CustomNavigationBar(key: UiUtils.bottomNavigationBarGlobalKey),
  );
}

class CustomNavigationBarState extends State<CustomNavigationBar>
    with WidgetsBindingObserver {
  String? currentVersion;
  ValueNotifier<int> selectedIndexOfBottomNavigationBar = ValueNotifier(0);
  List<ScrollController> scrollControllerList = [];

  @override
  Future<void> didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state == AppLifecycleState.resumed) {
      unawaited(ActiveTripController.instance.refresh());
      final backgroundChatMessages = await ChatNotificationsRepository()
          .getBackgroundChatNotificationData();

      if (backgroundChatMessages.isNotEmpty) {
        //empty any old data and stream new once
        ChatNotificationsRepository().setBackgroundChatNotificationData(
          data: [],
        );
        for (int i = 0; i < backgroundChatMessages.length; i++) {
          ChatNotificationsUtils.addChatStreamValue(
            chatData: backgroundChatMessages[i],
          );
        }
      }
    }
  }

  @override
  void initState() {
    super.initState();

    if (enableAds) {
      MobileAds.instance.initialize();
    }

    WidgetsBinding.instance.addObserver(this);

    for (int i = 0; i < 5; i++) {
      scrollControllerList.add(ScrollController());
    }
    Future.delayed(Duration.zero).then((final value) {
      if (!mounted) return;
      context.read<VerifyOtpCubit>().setInitialState();
      context.read<SendVerificationCodeCubit>().setInitialState();
    });
    fetchCurrentVersion();
    // Technician already on the way: show the "on the way" bar right away.
    unawaited(ActiveTripController.instance.refresh());

    if (Routes.globelProviderSlugForDeeplink != '') {
      Navigator.pushNamed(
        context,
        providerRoute,
        arguments: {
          "providerId": Routes.globelProviderSlugForDeeplink,
          'type': ProviderDetailsParamType.slug,
        },
      );
    }
  }

  Future<void> fetchCurrentVersion() async {
    try {
      currentVersion = await PackageInfo.fromPlatform().then(
        (final value) => value.version,
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    selectedIndexOfBottomNavigationBar.dispose();

    // Use a more robust disposal approach
    for (int i = 0; i < scrollControllerList.length; i++) {
      final controller = scrollControllerList[i];
      try {
        // Check if controller is still valid before disposing
        if (controller.hasClients) {
          controller.dispose();
        }
      } catch (e) {
        // Log the error but don't crash the app
        debugPrint('Error disposing ScrollController $i: $e');
      }
    }

    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(
    final BuildContext context,
  ) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: UiUtils.getSystemUiOverlayStyle(context: context),
    child: Scaffold(
      body: ValueListenableBuilder(
        valueListenable: selectedIndexOfBottomNavigationBar,
        builder: (final context, final Object? value, final Widget? child) =>
            PopScope(
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop) {
                  selectedIndexOfBottomNavigationBar.value = 0;
                  return;
                }
              },
              canPop: selectedIndexOfBottomNavigationBar.value == 0,
              child: Stack(
                children: [
                  IndexedStack(
                    sizing: StackFit.passthrough,
                    index: selectedIndexOfBottomNavigationBar.value,
                    children: [
                      HomeScreen(scrollController: scrollControllerList[0]),
                      BookingsScreen(
                        key: UiUtils.bookingScreenGlobalKey,
                        scrollController: scrollControllerList[1],
                      ),
                      CategoryScreen(
                        scrollController: scrollControllerList[2],
                      ),
                      const ChatUsersScreen(),
                      ProfileScreen(
                        scrollController: scrollControllerList[4],
                        currentVersion: '1.0.0',
                      ),
                    ],
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: BlocBuilder<CartCubit, CartState>(
                      builder: (final context, final cartState) {
                        // The Home tab draws its own cart bar (see
                        // homeScreen.dart) flush above this bar with zero
                        // gap. When it's showing, this bar must render flat
                        // (no top radius/shadow of its own) so the two read
                        // as one seamless card with a single hairline
                        // divider — matching Figma's combined component.
                        final hasCartItems = homeCartBarShowing(cartState);
                        final attachedToCartBar =
                            selectedIndexOfBottomNavigationBar.value == 0 &&
                            hasCartItems;

                        // Clip the shadow at the bar's bottom edge so it does
                        // not bleed onto the system navigation bar area.
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Home draws it above its cart bar instead.
                            if (!attachedToCartBar) const ActiveTripBar(),
                            ClipShadowBottom(
                              child: CustomContainer(
                                width: double.infinity,
                                color: context.colors.backgroundPrimary,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                  horizontal: 4,
                                ),
                                borderRadiusStyle: attachedToCartBar
                                    ? null
                                    : const BorderRadius.vertical(
                                        top: Radius.circular(16),
                                      ),
                                clipBehavior: Clip.antiAlias,
                                border: attachedToCartBar
                                    ? Border(
                                        top: BorderSide(
                                          color: context.colors.borderDefault,
                                          width: 1,
                                        ),
                                      )
                                    : null,
                                boxShadow: attachedToCartBar
                                    ? null
                                    : [
                                        BoxShadow(
                                          color: context
                                              .colors
                                              .overlayFooterShadow,
                                          blurRadius: 16,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                child: SafeArea(
                                  top: false,
                                  child: Row(
                                    children: [
                                      _navItem(
                                        index: 0,
                                        icon: AppAssets.kpHome,
                                        activeIcon: AppAssets.kpHomeActive,
                                        title: 'home'.translate(
                                          context: context,
                                        ),
                                      ),
                                      _navItem(
                                        index: 1,
                                        icon: AppAssets.kpBooking,
                                        activeIcon: AppAssets.kpBookingActive,
                                        title: _navText('navBookings'),
                                      ),
                                      _navItem(
                                        index: 2,
                                        icon: AppAssets.kpServices,
                                        activeIcon: AppAssets.kpServicesActive,
                                        title: 'services'.translate(
                                          context: context,
                                        ),
                                      ),
                                      _navItem(
                                        index: 3,
                                        icon: AppAssets.kpChat,
                                        activeIcon: AppAssets.kpChatActive,
                                        title: 'chat'.translate(
                                          context: context,
                                        ),
                                        iconBuilder: (icon) =>
                                            _ChatNavIconWithBadge(icon: icon),
                                      ),
                                      _navItem(
                                        index: 4,
                                        icon: AppAssets.kpProfile,
                                        activeIcon: AppAssets.kpProfileActive,
                                        title: 'profile'.translate(
                                          context: context,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
      ),
    ),
  );

  static const Map<String, List<String>> _navTexts = {
    'navBookings': ['Bookings', 'الحجوزات'],
  };

  String _navText(final String key) {
    final String value = key.translate(context: context);
    final bool isArabic = Directionality.of(context) == TextDirection.rtl;
    if (value.isNotEmpty &&
        value != key &&
        (!isArabic || RegExp('[\u0600-\u06FF]').hasMatch(value))) {
      return value;
    }
    return (_navTexts[key] ?? [key, key])[isArabic ? 1 : 0];
  }

  void _onNavTap(final int selectedIndex) {
    final previousSelectedIndex = selectedIndexOfBottomNavigationBar.value;
    selectedIndexOfBottomNavigationBar.value = selectedIndex;
    // Tap the open tab again: scroll it back to the top.
    if (previousSelectedIndex == selectedIndex &&
        scrollControllerList[selectedIndex].hasClients &&
        scrollControllerList[selectedIndex].positions.isNotEmpty) {
      try {
        scrollControllerList[selectedIndex].animateTo(
          0,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      } catch (e) {
        debugPrint('Error animating scroll: $e');
      }
    }
    if (HiveRepository.getUserToken == '' &&
        selectedIndex == 1 &&
        previousSelectedIndex != 1) {
      UiUtils.showBottomSheet(
        context: context,
        enableDrag: true,
        isScrollControlled: true,
        useSafeArea: true,
        child: const LoginRequiredBottomSheet(),
      );
    }
  }

  /// One tab: icon over label. The open tab gets a soft brand-coloured
  /// rounded tile behind it, a filled icon and a bold brand label.
  Widget _navItem({
    required final int index,
    required final String icon,
    required final String activeIcon,
    required final String title,
    final Widget Function(Widget icon)? iconBuilder,
  }) {
    final bool selected = selectedIndexOfBottomNavigationBar.value == index;
    final Color color = selected
        ? context.colors.textBrand
        : context.colors.textSecondary;
    final Widget iconWidget = CustomSvgPicture(
      svgImage: selected ? activeIcon : icon,
      height: 24,
      width: 24,
      color: selected ? context.colors.textBrand : context.colors.iconSecondary,
      avoideResponsive: true,
    );
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: title,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _onNavTap(index),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: selected
                    ? context.colors.backgroundBrandSubtle
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  iconBuilder != null ? iconBuilder(iconWidget) : iconWidget,
                  const SizedBox(height: 4),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 16 / 12,
                      color: color,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatNavIconWithBadge extends StatelessWidget {
  final Widget icon;
  const _ChatNavIconWithBadge({required this.icon});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<EnquiryChatUserCubit, ChatUsersState>(
      builder: (context, enquiryState) {
        return BlocBuilder<BookingChatUserCubit, ChatUsersState>(
          builder: (context, bookingState) {
            final enquiryUnread = enquiryState is ChatUsersFetchSuccess
                ? enquiryState.totalUnreadUsers
                : 0;
            final bookingUnread = bookingState is ChatUsersFetchSuccess
                ? bookingState.totalUnreadUsers
                : 0;
            final totalUnread = enquiryUnread + bookingUnread;
            if (totalUnread <= 0) {
              return icon;
            }
            return Stack(
              clipBehavior: Clip.none,
              children: [
                icon,
                PositionedDirectional(
                  top: 0,
                  end: 0,
                  child: ChatUnreadCountBadge(
                    count: totalUnread,
                    fontSize: 10.0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    borderColor: context.colors.borderWhite,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
