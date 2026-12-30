// ignore_for_file: file_names

import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({required this.scrollController, final Key? key})
    : super(key: key);
  final ScrollController scrollController;

  @override
  State<BookingsScreen> createState() => BookingsScreenState();
}

class BookingsScreenState extends State<BookingsScreen>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late TabController _bookingTypeTabController;

  bool get isCustomBooking => _bookingTypeTabController.index == 1;

  /// Filter chips: they pick which group of the list is shown.
  static const List<(String key, IconData icon)> _quickFilters = [
    ('all', Icons.grid_view_rounded),
    ('upcoming', Icons.calendar_today_outlined),
    ('ongoing', Icons.sync_rounded),
    ('completed', Icons.check_circle_outline_rounded),
    ('cancelled', Icons.cancel_outlined),
  ];
  String _bucket = 'all';

  void fetchBookingDetails() {
    final AuthenticationState authStatus = context
        .read<AuthenticationCubit>()
        .state;
    if (authStatus is! AuthenticatedState) return;

    Future.delayed(Duration.zero).then((final value) {
      if (!mounted) return;
      context.read<BookingCubit>().fetchAllBookings(
        status: null,
        customRequestOrder: isCustomBooking ? "1" : '0',
      );
    });
  }

  @override
  void initState() {
    super.initState();
    _bookingTypeTabController = TabController(length: 2, vsync: this);

    _bookingTypeTabController.addListener(() {
      if (!_bookingTypeTabController.indexIsChanging) {
        setState(() {});
        fetchBookingDetails();
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      fetchBookingDetails();
    });
  }

  @override
  void dispose() {
    _bookingTypeTabController.dispose();
    super.dispose();
  }

  Widget _buildTitleRow() => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 12, 0),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomText(
                "myBookings".translate(context: context),
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: context.colors.textPrimary,
              ),
              const CustomSizedBox(height: 2),
              CustomText(
                bkText(context, 'bkSubtitle'),
                fontSize: 13,
                color: context.colors.textSecondary,
              ),
            ],
          ),
        ),
        if (HiveRepository.getUserToken != '')
          CustomInkWellContainer(
            borderRadius: BorderRadius.circular(24),
            onTap: () => Navigator.pushNamed(context, notificationRoute),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.colors.surfacePrimary,
                shape: BoxShape.circle,
                border: Border.all(color: context.colors.borderDefault),
                boxShadow: [
                  BoxShadow(
                    color: context.colors.overlayHeaderShadow,
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                Icons.notifications_none_rounded,
                size: 24,
                color: context.colors.iconPrimary,
              ),
            ),
          ),
      ],
    ),
  );

  Widget _segment(final int index, final String label) {
    final bool selected = _bookingTypeTabController.index == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (selected) return;
          _bookingTypeTabController.index = index;
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 11),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? context.colors.backgroundBrand
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: CustomText(
            label,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            maxLines: 1,
            color: selected
                ? context.colors.textInverseLight
                : context.colors.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildBookingTypeTabs() => Container(
    margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: context.colors.surfacePrimary,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: context.colors.borderDefault),
    ),
    child: Row(
      children: [
        _segment(0, bkText(context, 'bkGeneral')),
        const SizedBox(width: 4),
        _segment(1, 'customBooking'.translate(context: context)),
      ],
    ),
  );

  // Same pill style as the Services tab category chips.
  Widget _filterChip(final String key, final IconData icon) {
    final bool selected = _bucket == key;
    final Color brand = context.colors.backgroundBrand;
    return CustomInkWellContainer(
      borderRadius: BorderRadius.circular(100),
      onTap: () => setState(() => _bucket = key),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 34,
        padding: EdgeInsets.symmetric(horizontal: selected ? 14 : 11),
        decoration: BoxDecoration(
          color: selected ? brand : context.colors.backgroundPrimary,
          borderRadius: BorderRadius.circular(100),
          boxShadow: [
            BoxShadow(
              color: selected
                  ? brand.withValues(alpha: 0.25)
                  : Colors.black.withValues(alpha: 0.12),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected
                  ? context.colors.iconInverse
                  : key == 'completed'
                  ? context.colors.textSuccess
                  : key == 'cancelled'
                  ? context.colors.textError
                  : context.colors.iconBrand,
            ),
            const SizedBox(width: 5),
            CustomText(
              bkText(context, 'bk_$key'),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected
                  ? context.colors.iconInverse
                  : context.colors.textPrimary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickFilterRow() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    clipBehavior: Clip.none,
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
    child: Row(
      children: [
        for (int i = 0; i < _quickFilters.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          _filterChip(_quickFilters[i].$1, _quickFilters[i].$2),
        ],
      ],
    ),
  );

  @override
  Widget build(final BuildContext context) {
    super.build(context);
    return SafeArea(
      bottom: Platform.isIOS,
      top: false,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: UiUtils.getSystemUiOverlayStyle(context: context),
        child: Scaffold(
          appBar: PreferredSize(
            preferredSize: Size.fromHeight(
              200 + MediaQuery.paddingOf(context).top,
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildTitleRow(),
                  _buildBookingTypeTabs(),
                  _buildQuickFilterRow(),
                ],
              ),
            ),
          ),
          body: BlocBuilder<SystemSettingCubit, SystemSettingState>(
            builder: (context, systemState) {
              if (systemState is! SystemSettingFetchSuccess) {
                if (systemState is SystemSettingFetchFailure) {
                  return SingleChildScrollView(
                    controller: widget.scrollController,
                    child: ErrorContainer(
                      errorMessage: systemState.errorMessage
                          .toString()
                          .translate(context: context),
                      onTapRetry: () async {
                        await context
                            .read<SystemSettingCubit>()
                            .getSystemSettings();
                        fetchBookingDetails();
                      },
                    ),
                  );
                }
                return _getBookingScreenShimmerLoading();
              }

              return HiveRepository.getUserToken == ''
                  ? ErrorContainer(
                      errorMessage: 'youAreNotLoggedIn'.translate(
                        context: context,
                      ),
                      subErrorMessage: 'pleaseLoginToSeeYourBookings'.translate(
                        context: context,
                      ),
                      showRetryButton: true,
                      buttonName: 'login'.translate(context: context),
                      onTapRetry: () {
                        Navigator.pushNamed(
                          context,
                          loginRoute,
                          arguments: {'source': 'dialog'},
                        );
                      },
                    )
                  : BookingsList(
                      onRefresh: fetchBookingDetails,
                      isCustomBooking: isCustomBooking,
                      bucket: _bucket,
                    );
            },
          ),
        ),
      ),
    );
  }

  Widget _getBookingScreenShimmerLoading() {
    final bool isTablet = ResponsiveHelper.isTabletDevice(context);
    return Padding(
      padding: EdgeInsetsDirectional.only(
        bottom: UiUtils.getScrollViewBottomPadding(context),
      ),
      child: isTablet
          ? GridView.builder(
              controller: widget.scrollController,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(10),
              gridDelegate:
                  SliverGridDelegateWithFixedCrossAxisCountAndFixedHeight(
                    crossAxisCount: 2,
                    mainAxisSpacing: 15,
                    crossAxisSpacing: 15,
                    height: 230.rh(context),
                  ),
              itemCount: UiUtils.numberOfShimmerContainer,
              itemBuilder: (context, index) {
                return const CustomShimmerLoadingContainer(
                  height: 260,
                  borderRadius: 10,
                );
              },
            )
          : ListView.builder(
              controller: widget.scrollController,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              itemCount: UiUtils.numberOfShimmerContainer,
              itemBuilder: (context, index) {
                return const CustomShimmerLoadingContainer(
                  margin: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  height: 240,
                  borderRadius: 10,
                );
              },
            ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}
