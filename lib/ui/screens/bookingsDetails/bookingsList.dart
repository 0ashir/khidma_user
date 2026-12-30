import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

class BookingsList extends StatefulWidget {
  const BookingsList({
    super.key,
    required this.onRefresh,
    this.isCustomBooking = false,
    this.bucket = 'all',
  });

  final VoidCallback onRefresh;
  final bool isCustomBooking;

  /// all, upcoming, ongoing, completed or cancelled.
  final String bucket;

  @override
  State<BookingsList> createState() => _BookingsListState();
}

class _BookingsListState extends State<BookingsList> {

  Widget _getBookingShimmerLoading(final BuildContext context) {
    final bool isTablet = ResponsiveHelper.isTabletDevice(context);
    return isTablet
        ? GridView.builder(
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
          );
  }

  /// Whether either card in the tablet row starting at [start] shows a
  /// "+N more" line.
  bool _pairHasMoreServices(
    final List<BookingListItem> items,
    final int start,
  ) => items
      .skip(start)
      .take(2)
      .any((final b) => (b.otherServicesCount ?? 0) > 0);

  Widget _buildCardsBody(
    final BuildContext context,
    final List<BookingListItem> items,
  ) {
    final bool isTablet = ResponsiveHelper.isTabletDevice(context);
    if (!isTablet) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in items)
            MyBookingCard(
              booking: item,
              isCustomJobBooking: widget.isCustomBooking,
            ),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < items.length; i += 2)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: MyBookingCard(
                    booking: items[i],
                    isCustomJobBooking: widget.isCustomBooking,
                    reserveMoreServicesLine: _pairHasMoreServices(items, i),
                  ),
                ),
                const CustomSizedBox(width: 12),
                Expanded(
                  child: i + 1 < items.length
                      ? MyBookingCard(
                          booking: items[i + 1],
                          isCustomJobBooking: widget.isCustomBooking,
                          reserveMoreServicesLine: _pairHasMoreServices(
                            items,
                            i,
                          ),
                        )
                      : const CustomSizedBox(),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildBucketsBody(
    final BuildContext context,
    final BookingBuckets buckets,
  ) {
    final ongoing = buckets.ongoingBookings ?? [];
    final upcoming = buckets.upcomingBookings ?? [];
    final completed = buckets.completedBookings ?? [];
    final cancelled = buckets.cancelledBookings ?? [];

    if (ongoing.isEmpty &&
        upcoming.isEmpty &&
        completed.isEmpty &&
        cancelled.isEmpty) {
      return Center(
        child: NoDataFoundWidget(
          titleKey: 'noBookingFound'.translate(context: context),
          subtitleKey: 'noBookingFoundSubTitle'.translate(context: context),
        ),
      );
    }

    final String bucket = widget.bucket;
    final List<BookingListItem> items = [
      if (bucket == 'all' || bucket == 'ongoing') ...ongoing,
      if (bucket == 'all' || bucket == 'upcoming') ...upcoming,
      if (bucket == 'all' || bucket == 'completed') ...completed,
      if (bucket == 'all' || bucket == 'cancelled') ...cancelled,
    ];

    return CustomRefreshIndicator(
      onRefreshCallback: widget.onRefresh,
      displacment: 12,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsetsDirectional.only(
          start: 16,
          end: 16,
          top: 4,
          bottom: UiUtils.getScrollViewBottomPadding(context) + 16,
        ),
        children: [
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 40),
              child: NoDataFoundWidget(
                titleKey: 'noBookingFound'.translate(context: context),
                subtitleKey: 'noBookingFoundSubTitle'.translate(
                  context: context,
                ),
              ),
            )
          else
            _buildCardsBody(context, items),
        ],
      ),
    );
  }

  @override
  Widget build(final BuildContext context) =>
      BlocBuilder<BookingCubit, BookingState>(
        builder: (final BuildContext context, final BookingState state) {
          if (state is BookingFetchFailure) {
            return ErrorContainer(
              errorMessage: state.errorMessage.translate(context: context),
              onTapRetry: widget.onRefresh,
            );
          }
          if (state is BookingFetchSuccess) {
            return _buildBucketsBody(context, state.buckets);
          }
          return _getBookingShimmerLoading(context);
        },
      );
}
