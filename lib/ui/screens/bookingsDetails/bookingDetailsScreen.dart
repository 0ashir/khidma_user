import 'package:e_demand/app/generalImports.dart';
import 'package:e_demand/cubits/bookingCubits/fetchBookingDetailsCubit.dart';
import 'package:e_demand/ui/screens/bookingsDetails/widgets/suggestedTimeCard.dart';
import 'package:e_demand/utils/ratingPrompt.dart';
import 'package:e_demand/ui/screens/bookingsDetails/paymentGatewayManager.dart';
import 'package:e_demand/ui/screens/bookingsDetails/widgets/bookingActionBar.dart';
import 'package:e_demand/ui/screens/bookingsDetails/rateReviewsScreen.dart';
import 'package:e_demand/ui/screens/bookingsDetails/widgets/notesWidget.dart';
import 'package:e_demand/ui/screens/bookingsDetails/widgets/bookingDetailSection.dart';
import 'package:e_demand/ui/screens/bookingsDetails/widgets/bookingRouteMapCard.dart';
import 'package:e_demand/ui/screens/checkout/widgets/paymentMethodSelector.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

typedef PaymentGatewayDetails = ({String paymentType, String paymentImage});

// ignore: must_be_immutable
class BookingDetails extends StatefulWidget {
  BookingDetailModel? bookingDetails;
  final String? bookingId;
  final String? customRequestOrder;

  BookingDetails({
    final Key? key,
    this.bookingDetails,
    this.bookingId,
    this.customRequestOrder,
  }) : assert(
         bookingDetails != null || bookingId != null,
         'Either bookingDetails or bookingId must be provided',
       ),
       super(key: key);

  static Route route(final RouteSettings routeSettings) {
    final Map parameters = routeSettings.arguments as Map;

    final bool hasBookingId =
        parameters.containsKey("bookingId") && parameters["bookingId"] != null;

    return CupertinoPageRoute(
      builder: (final BuildContext context) => Builder(
        builder: (context) {
          return MultiBlocProvider(
            providers: [
              BlocProvider<AddTransactionCubit>(
                create: (context) =>
                    AddTransactionCubit(bookingRepository: BookingRepository()),
              ),
              BlocProvider<ChangeBookingStatusCubit>(
                create: (context) => ChangeBookingStatusCubit(
                  bookingRepository: BookingRepository(),
                ),
              ),
              BlocProvider<FetchBookingDetailsCubit>(
                create: (context) => FetchBookingDetailsCubit(),
              ),
            ],
            child: hasBookingId
                ? BookingDetails(
                    bookingId: parameters["bookingId"],
                    customRequestOrder: parameters["customRequestOrder"],
                  )
                : BookingDetails(bookingDetails: parameters["bookingDetails"]),
          );
        },
      ),
    );
  }

  @override
  State<BookingDetails> createState() => _BookingDetailsState();
}

class _BookingDetailsState extends State<BookingDetails> {
  BookingDetailModel? _bookingDetails;

  ValueNotifier<bool> isBillDetailsCollapsed = ValueNotifier(true);
  ValueNotifier<String> paymentButtonName = ValueNotifier('');
  ValueNotifier<bool> isPaymentLoading = ValueNotifier(false);

  PaymentGatewayManager? _paymentManager;
  late List<Map<String, dynamic>> enabledPaymentMethods = [];
  late String selectedPaymentMethod = '';

  dynamic selectedDate;
  dynamic selectedTime;
  String? message;

  late final bool _navigatedByBookingId = widget.bookingId != null;

  bool get isPayLaterAllowed => _bookingDetails?.isPayLaterAllowed ?? false;

  bool get isOnlineAllowed =>
      context.read<SystemSettingCubit>().isOnlinePaymentAllowedGlobally;

  bool get isBookingCompleted => _bookingDetails?.status == "completed";

  bool get isBookingCancelled => _bookingDetails?.status == "cancelled";

  bool get isBookingAwaiting => _bookingDetails?.status == "awaiting";

  bool get isOTPSystemEnabled =>
      context.read<SystemSettingCubit>().isOTPSystemEnable;

  // Driven by the backend's own next_status_available list rather than a
  // client-side guess from the raw status string, so the button set always
  // matches what the API actually allows right now.
  bool get isBookingCancelable =>
      _bookingDetails?.nextStatusAvailable?.contains('cancelled') ?? false;

  bool get canReschedule =>
      _bookingDetails?.nextStatusAvailable?.contains('rescheduled') ?? false;

  bool get isCustomJobRequest => _bookingDetails?.isCustomJobRequest ?? false;

  BookingDetailsService? get _customJobService =>
      (_bookingDetails?.services?.isNotEmpty ?? false)
      ? _bookingDetails!.services![0]
      : null;

  bool get _customJobRatingPromptVisible =>
      isCustomJobRequest && isBookingCompleted && _customJobService != null;

  bool get hasAdditionalCharges => _hasAdditionalChargesCondition();

  bool get hasUnpaidAdditionalCharges => _hasUnpaidAdditionalChargesCondition();

  bool get hasRemarks => _bookingDetails?.remarks?.isNotEmpty ?? false;

  bool get isAtStoreBooking => _bookingDetails?.bookingType == 'at_store';

  bool get canTrackOrder =>
      _bookingDetails?.status == "on_the_way" &&
      !isAtStoreBooking &&
      (_bookingDetails?.liveTrackingStarted ?? false);

  String get _totalAdditionalCharge {
    final charges = _bookingDetails?.additionalCharges;
    if (charges == null || charges.isEmpty) return '0';
    final double sum = charges.fold(
      0.0,
      (total, charge) => total + (double.tryParse(charge.charge ?? '0') ?? 0.0),
    );
    return sum.toString();
  }

  bool _hasAdditionalChargesCondition() {
    return _bookingDetails?.additionalCharges != null &&
        _bookingDetails!.additionalCharges!.isNotEmpty &&
        _isValueGreaterThanZero(_totalAdditionalCharge);
  }

  bool _hasUnpaidAdditionalChargesCondition() {
    if (!hasAdditionalCharges) return false;

    final String? paymentStatus =
        _bookingDetails?.additionalChargesPaymentStatus;
    final bool isCod =
        _bookingDetails?.additionalChargesPaymentMethod?.toLowerCase() == 'cod';

    if (paymentStatus == '') return true;
    if (paymentStatus == '2') return true;
    if (paymentStatus == '0') return !isCod;
    return false;
  }

  bool _isValueGreaterThanZero(String? value) {
    if (value == null || value.isEmpty || value == 'null') {
      return false;
    }
    final doubleValue = double.tryParse(value.replaceAll(",", '')) ?? 0.0;
    return doubleValue > 0;
  }

  @override
  void initState() {
    super.initState();
    _bookingDetails = widget.bookingDetails;
    if (widget.bookingId != null && _bookingDetails == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        context.read<FetchBookingDetailsCubit>().fetchBookingDetails(
          bookingId: widget.bookingId!,
        );
      });
    } else {
      _initializePaymentMethods();
      getPaymentGatewayDetails();
    }
  }

  void _initializePaymentMethods() {
    enabledPaymentMethods = context
        .read<SystemSettingCubit>()
        .getEnabledPaymentMethods(
          isPayLaterAllowed: isPayLaterAllowed,
          isOnlinePaymentAllowed: isOnlineAllowed,
        );
    // The sheet with the list opens later, so the answer is there in time.
    AfsWallets.prepare().then((final changed) {
      if (changed && mounted) _initializePaymentMethods();
    });
  }

  @override
  void dispose() {
    _paymentManager?.dispose();
    paymentButtonName.dispose();
    isBillDetailsCollapsed.dispose();
    super.dispose();
  }

  ({String paymentImage, String paymentType}) getPaymentGatewayDetails() {
    switch (selectedPaymentMethod) {
      case "cod":
        return (paymentType: "cod", paymentImage: AppAssets.cod);
      case "stripe":
        return (paymentType: "stripe", paymentImage: AppAssets.card);
      case AfsMethod.card:
      case AfsMethod.applePay:
      case AfsMethod.googlePay:
        return (paymentType: "afs", paymentImage: AppAssets.card);
      case "razorpay":
        return (paymentType: "razorpay", paymentImage: AppAssets.razorpay);
      case "paystack":
        return (paymentType: "paystack", paymentImage: AppAssets.paystack);
      case "paypal":
        return (paymentType: "paypal", paymentImage: AppAssets.paypal);
      case "flutterwave":
        return (
          paymentType: "flutterwave",
          paymentImage: AppAssets.flutterwave,
        );
      case "cashfree":
        return (paymentType: "cashfree", paymentImage: AppAssets.cashfree);
      default:
        return (paymentType: "cod", paymentImage: AppAssets.cod);
    }
  }

  @override
  Widget build(final BuildContext context) {
    RatingPrompt.maybeAsk(
      bookingId: _bookingDetails?.id,
      status: _bookingDetails?.status,
    );
    return AnnotatedSafeArea(
    isAnnotated: true,
    applyBottomInset: false,
    child: Scaffold(
      appBar: UiUtils.getSimpleAppBar(
        context: context,
        centerTitle: true,
        elevation: 0,
        titleWidget: _buildHeaderTitle(),
        actions: const [SizedBox(width: 56)],
      ),
      body: _buildBody(),
    ),
  );
  }

  /// "Booking Details" with "Booking #id" and the status under it.
  Widget _buildHeaderTitle() {
    final BookingDetailModel? booking = _bookingDetails;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomText(
          'bookingDetails'.translate(context: context),
          fontSize: 19,
          fontWeight: FontWeight.w800,
          color: context.colors.textPrimary,
        ),
        if ((booking?.id ?? widget.bookingId ?? '').isNotEmpty) ...[
          const CustomSizedBox(height: 2),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomText(
                bdText(context, 'bdBookingNo', {
                  'id': booking?.id ?? widget.bookingId ?? '',
                }),
                fontSize: 13,
                color: context.colors.textSecondary,
              ),
              if ((booking?.status ?? '').isNotEmpty) ...[
                const CustomSizedBox(width: 6),
                Transform.scale(
                  scale: 0.85,
                  child: BookingStatusChip(status: booking!.status!),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildBody() {
    return BlocListener<ChangeBookingStatusCubit, ChangeBookingStatusState>(
      listener: (listenerContext, state) {
        _handleBookingStatusChange(
          listenerContext,
          state,
          parentContext: context,
        );
      },
      child: _navigatedByBookingId
          ? _buildFetchBookingDetailsBody()
          : BlocBuilder<BookingCubit, BookingState>(
              builder: (final BuildContext context, final BookingState state) {
                if (state is BookingFetchSuccess) {
                  return _buildBookingDetailsContent();
                }
                return ErrorContainer(
                  errorMessage: 'somethingWentWrong'.translate(
                    context: context,
                  ),
                );
              },
            ),
    );
  }

  Widget _buildFetchBookingDetailsBody() {
    return BlocConsumer<FetchBookingDetailsCubit, FetchBookingDetailsState>(
      listener: (context, state) {
        if (state is FetchBookingDetailsSuccess) {
          _bookingDetails = state.booking;
          _initializePaymentMethods();
          getPaymentGatewayDetails();
          setState(() {});
        }
      },
      builder: (context, state) {
        if (state is FetchBookingDetailsInProgress) {
          return _buildBookingDetailsShimmer();
        }

        if (state is FetchBookingDetailsFailure) {
          return ErrorContainer(
            errorMessage: state.errorMessage.translate(context: context),
            onTapRetry: () {
              context.read<FetchBookingDetailsCubit>().fetchBookingDetails(
                bookingId: widget.bookingId!,
              );
            },
          );
        }

        if (state is FetchBookingDetailsSuccess) {
          return _buildBookingDetailsContent();
        }

        return _buildBookingDetailsShimmer();
      },
    );
  }

  void _handleBookingStatusChange(
    BuildContext listenerContext,
    state, {
    required BuildContext parentContext,
  }) {
    if (state is ChangeBookingStatusFailure) {
      UiUtils.showMessage(
        context,
        state.errorMessage,
        ToastificationType.error,
      );
    } else if (state is ChangeBookingStatusSuccess) {
      UiUtils.showMessage(context, state.message, ToastificationType.success);
      _bookingDetails = state.bookingData;
      setState(() {});
      try {
        context.read<BookingCubit>().fetchAllBookings();
      } catch (_) {}
    }
  }

  bool get _showFixedActionBar =>
      isBookingCompleted ||
      canReschedule ||
      isBookingCancelable ||
      hasUnpaidAdditionalCharges;

  Widget _buildBookingDetailsContent() {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsetsDirectional.only(
              top: 16,
              bottom: _showFixedActionBar
                  ? 10
                  : 10 + MediaQuery.viewPaddingOf(context).bottom,
            ),
            child: _buildCardStackBookingContent(),
          ),
        ),
        if (_showFixedActionBar)
          BookingActionBar(
            booking: _bookingDetails!,
            isBookingCompleted: isBookingCompleted,
            showReorder:
                !isCustomJobRequest && widget.customRequestOrder != '1',
            canReschedule: canReschedule,
            isBookingCancelable: isBookingCancelable,
            hasUnpaidAdditionalCharges: hasUnpaidAdditionalCharges,
            totalAdditionalCharge: _totalAdditionalCharge,
            onReschedule: _handleRescheduleButton,
            onPayAdditionalCharges: _showAdditionalPaymentBottomSheet,
            onCancel: _handleCancelBooking,
          ),
      ],
    );
  }

  Widget _buildCardStackBookingContent() {
    final booking = _bookingDetails!;
    const Widget gap = CustomSizedBox(height: 14);
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (canTrackOrder) ...[
            _buildTrackOrderMiniMap(),
            gap,
          ] else if (BookingRouteMapCard.canShow(booking)) ...[
            BookingRouteMapCard(booking: booking),
            gap,
          ],
          BookingDetailSummaryCard(
            bookingDetails: booking,
            isOTPSystemEnabled: isOTPSystemEnabled,
            serviceName: isCustomJobRequest ? _customJobService?.title : null,
            serviceCategory: isCustomJobRequest
                ? _customJobService?.categoryName
                : null,
            servicePrice: isCustomJobRequest ? _customJobService?.price : null,
          ),
          gap,
          if (booking.hasSuggestedTime) ...[
            SuggestedTimeCard(
              booking: booking,
              onAnswered: (final BookingDetailModel fresh) {
                setState(() => _bookingDetails = fresh);
                try {
                  context.read<BookingCubit>().fetchAllBookings();
                } catch (_) {}
              },
            ),
            gap,
          ],
          if (_customJobRatingPromptVisible) ...[
            _buildCustomJobRatingCard(),
            gap,
          ],
          if (!isBookingAwaiting) ServiceStatusRow(bookingDetails: booking),
          if (!isCustomJobRequest) ...[
            BookingServicesCard(bookingDetails: booking),
            gap,
          ],
          ServiceTeamCard(bookingDetails: booking),
          if (_hasCustomJobProviderNote()) ...[
            gap,
            _buildCustomJobProviderNoteContainer(),
          ],
          // Newer bookings show each plate with its service instead.
          if ((booking.carPlateNumber ?? '').isNotEmpty &&
              !(booking.services ?? const []).any(
                (final s) => s.units.any((final u) => u.plate.isNotEmpty),
              )) ...[
            gap,
            _buildCarPlateSection(booking.carPlateNumber!),
          ],
          if (hasRemarks) ...[gap, _buildRemarksSection()],
          if ((booking.workStartedProof?.isNotEmpty ?? false) ||
              (booking.workCompletedProof?.isNotEmpty ?? false)) ...[
            gap,
            ServiceGalleryCard(bookingDetails: booking),
          ],
          gap,
          PriceBreakdownCard(bookingDetails: booking),
        ],
      ),
    );
  }

  Widget _buildTrackOrderMiniMap() {
    return LiveTrackingMiniMapSection(
      orderId: _bookingDetails!.id!,
      addressId: _bookingDetails!.addressId ?? '',
    );
  }

  Widget _buildCarPlateSection(final String plate) {
    final String label = 'carPlateNumber'.translate(context: context);
    // Several cars are stored comma-separated, one plate per car.
    final List<String> plates = plate
        .split(',')
        .map((final String p) => p.trim())
        .where((final String p) => p.isNotEmpty)
        .toList();
    return CustomContainer(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      color: context.colors.backgroundPrimary,
      borderRadius: 12,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.directions_car_outlined,
            size: 22,
            color: context.colors.iconBrand,
          ),
          const CustomSizedBox(width: 10),
          Expanded(
            child: CustomText(
              label == 'carPlateNumber' ? 'Car plate number' : label,
              fontSize: 14,
              color: context.colors.textSecondary,
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (int i = 0; i < plates.length; i++)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
                  child: CustomText(
                    plates.length > 1 ? '${i + 1}. ${plates[i]}' : plates[i],
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.colors.textPrimary,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRemarksSection() {
    return NotesWidget(notes: _bookingDetails!.remarks!);
  }

  Widget _buildCustomJobProviderNoteContainer() {
    return CustomContainer(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      color: context.colors.backgroundPrimary,
      borderRadius: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomText(
            'noteForProvider'.translate(context: context),
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: context.colors.textPrimary,
          ),
          const CustomSizedBox(height: 12),
          CustomContainer(height: 1, color: context.colors.borderDefault),
          const CustomSizedBox(height: 12),
          CustomReadMoreTextContainer(
            text: _bookingDetails?.customJobRequest?.providerBidNote ?? '',
            textStyle: TextStyle(
              color: context.colors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  /// Loading placeholder shaped like the real page: map, summary card, then
  /// the Services, Service Provider and Invoice sections.
  Widget _buildBookingDetailsShimmer() {
    Widget bar(final double? w, final double h, [final double r = 6]) =>
        CustomShimmerLoadingContainer(width: w, height: h, borderRadius: r);
    Widget card(final Widget child) =>
        BdCard(padding: EdgeInsets.zero, child: child);
    Widget header() => Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: bdSoftBg(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Row(
        children: [bar(20, 20, 10), const SizedBox(width: 8), bar(120, 14)],
      ),
    );
    Widget section(final Widget body) => card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header(),
          Padding(padding: const EdgeInsets.all(12), child: body),
        ],
      ),
    );
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(14),
      child: Column(
        spacing: 12,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          bar(double.infinity, 170, 16),
          card(
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      bar(20, 20, 10),
                      const SizedBox(width: 8),
                      bar(110, 12),
                      const Spacer(),
                      bar(80, 20, 8),
                    ],
                  ),
                  const SizedBox(height: 10),
                  bar(220, 14),
                  const SizedBox(height: 12),
                  Container(height: 1, color: context.colors.borderDefault),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            bar(50, 10),
                            const SizedBox(height: 6),
                            bar(100, 14),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            bar(50, 10),
                            const SizedBox(height: 6),
                            bar(80, 14),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          section(
            Row(
              children: [
                bar(84, 64, 10),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      bar(130, 14),
                      const SizedBox(height: 6),
                      bar(80, 11),
                      const SizedBox(height: 6),
                      bar(50, 11),
                    ],
                  ),
                ),
                bar(64, 30, 8),
              ],
            ),
          ),
          section(
            Row(
              children: [
                bar(60, 60, 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      bar(140, 14),
                      const SizedBox(height: 6),
                      bar(90, 11),
                    ],
                  ),
                ),
                bar(36, 36, 8),
              ],
            ),
          ),
          section(
            Column(
              spacing: 10,
              children: [
                for (int i = 0; i < 3; i++)
                  Row(children: [bar(110, 12), const Spacer(), bar(60, 12)]),
                bar(double.infinity, 44, 10),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _hasCustomJobProviderNote() {
    final providerNote = _bookingDetails?.customJobRequest?.providerBidNote;
    return providerNote != null && providerNote.isNotEmpty;
  }

  Future<void> _openCustomJobRateReviewsScreen(
    final BookingDetailsService service,
  ) async {
    final BookingRepository repository = BookingRepository();
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (final _) => RateReviewsScreen(
          title: 'rateServices'.translate(context: context),
          items: [
            RateableCardConfig(
              avatarUrl: service.image ?? '',
              avatarSize: 40,
              avatarRadius: 8,
              titleWidget: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  CustomText(
                    service.title ?? '',
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    maxLines: 1,
                    color: context.colors.textPrimary,
                  ),
                  CustomText(
                    (service.price ?? '0').priceFormat(
                      context,
                      currencySymbol: _bookingDetails?.currencySymbol,
                      decimalPlaces: _bookingDetails?.currencyDecimalPlaces,
                    ),
                    fontSize: 12,
                    color: context.colors.textPrimary,
                  ),
                ],
              ),
              existingRating: service.hasReview ? service.rating : null,
              existingReview: service.review ?? '',
              existingImages: service.reviewImages ?? [],
              onSubmit:
                  ({
                    required final rating,
                    required final review,
                    required final newImages,
                    required final deletedImages,
                  }) => repository.submitReviewToService(
                    serviceId: service.serviceId ?? '',
                    ratingStar: rating.toString(),
                    reviewComment: review,
                    reviewImages: newImages,
                    customJobRequestId: _bookingDetails?.customJobRequest?.id,
                    deletedPastReviewImages: deletedImages,
                  ),
              onSuccess: (final data) {
                if (!mounted) return;
                setState(() {
                  _bookingDetails!.services?[0] = service.copyWith(
                    rating: int.tryParse(data?['rating']?.toString() ?? ''),
                    review: data?['comment']?.toString(),
                    reviewImages: (data?['images'] as List?)
                        ?.map((final e) => e.toString())
                        .toList(),
                  );
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomJobRatingCard() {
    final BookingDetailsService? service = _customJobService;
    if (service == null) return const SizedBox.shrink();
    final bool isRated = service.hasReview;
    return CustomContainer(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      color: context.colors.surfacePrimary,
      borderRadius: 12,
      child: RatingPromptRow(
        title: 'rateYourExperience'.translate(context: context),
        subtitleKey: 'rateYourExperienceWithService',
        onRate: () => _openCustomJobRateReviewsScreen(service),
        buttonLabelKey: (isRated ? 'edit' : 'rate').translate(context: context),
      ),
    );
  }

  void _handleRescheduleButton() {
    Navigator.pushNamed(
      context,
      rescheduleServiceRoute,
      arguments: {
        "bookingDetails": _bookingDetails,
        "selectedDate": selectedDate,
        "selectedTime": selectedTime,
      },
    ).then(_handleRescheduleResult);
  }

  void _handleRescheduleResult(dynamic value) {
    if (value == null) return;

    final bool isSaved = value['isSaved'];
    // selectedDate is now returned as String (YYYY-MM-DD format) from calenderBottomSheet
    final dateValue = value['selectedDate'];
    if (dateValue is String) {
      selectedDate = DateTime.parse(dateValue);
    } else if (dateValue is DateTime) {
      selectedDate = dateValue;
    }
    selectedTime = value['selectedTime'];
    message = value['message'];

    if (selectedTime != null && selectedDate != null && isSaved) {
      // Format selectedDate as date only (YYYY-MM-DD) without time
      final formattedDate = DateFormat(
        'yyyy-MM-dd',
      ).format(selectedDate as DateTime);
      context.read<ChangeBookingStatusCubit>().changeBookingStatus(
        pressedButtonName: "reschedule",
        bookingStatus: 'rescheduled',
        bookingId: _bookingDetails!.id!,
        selectedTime: selectedTime.toString(),
        selectedDate: formattedDate,
      );
    }
  }

  void _showAdditionalPaymentBottomSheet() {
    UiUtils.showBottomSheet(
      context: context,
      enableDrag: true,
      child: _buildAdditionalPaymentWidget(
        context: context,
        bookingDetails: _bookingDetails!,
      ),
    );
  }

  Future<void> _handleCancelBooking() async {
    final changeStatusCubit = context.read<ChangeBookingStatusCubit>();
    final bookingId = _bookingDetails!.id!;

    int reasonCount = 0;
    try {
      final reasons = await BookingRepository().getCancelReasons();
      reasonCount = reasons.length;
    } catch (_) {}

    if (!mounted) return;

    if (reasonCount == 0) {
      changeStatusCubit.changeBookingStatus(
        pressedButtonName: 'cancelBooking',
        bookingStatus: 'cancelled',
        bookingId: bookingId,
        cancelReasonId: '',
        additionalInfo: null,
      );
      return;
    }

    UiUtils.showBottomSheet(
      enableDrag: true,
      context: context,
      child: BlocProvider<FetchCancelReasonsCubit>(
        create: (_) =>
            FetchCancelReasonsCubit(bookingRepository: BookingRepository()),
        child: BookingCancelReasonBottomSheet(
          onConfirm: (reasonId, _, additionalInfo) {
            changeStatusCubit.changeBookingStatus(
              pressedButtonName: 'cancelBooking',
              bookingStatus: 'cancelled',
              bookingId: bookingId,
              cancelReasonId: reasonId,
              additionalInfo: additionalInfo,
            );
          },
        ),
      ),
    );
  }

  Widget _buildAdditionalPaymentWidget({
    required final BuildContext context,
    required final BookingDetailModel bookingDetails,
  }) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 8,
                  decoration: BoxDecoration(
                    color: context.colors.backgroundTertiary,
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
              const CustomSizedBox(height: 16),
              PaymentMethodSelector(
                methods: enabledPaymentMethods,
                selectedMethod: selectedPaymentMethod,
                title: 'payAdditionalCharges'.translate(context: context),
                onSelected: (method) {
                  setState(() {
                    selectedPaymentMethod = method;
                    paymentButtonName.value = method == 'cod'
                        ? 'payWithCash'.translate(context: context)
                        : 'makePayment'.translate(context: context);
                  });
                  ClarityService.logAction(
                    ClarityActions.paymentMethodSelected,
                    {
                      'order_id': _bookingDetails!.id ?? '',
                      'selected_method': method,
                      'current_method': _bookingDetails!.paymentMethod ?? '',
                    },
                  );
                  ClarityService.setTag('payment_method', method);
                },
              ),
              const CustomSizedBox(height: 16),
              if (paymentButtonName.value != '')
                BlocConsumer<AddTransactionCubit, AddTransactionState>(
                  listener: (context, state) {
                    if (state is AddTransactionSuccess) {
                      final totalAdditionalCharge = _totalAdditionalCharge;
                      isPaymentLoading.value = true;
                      _processPayment(
                        state: state,
                        totalAdditionalCharge: totalAdditionalCharge,
                      ).then((value) {
                        isPaymentLoading.value = false;
                      });
                    }
                  },
                  builder: (context, state) {
                    return ValueListenableBuilder(
                      valueListenable: paymentButtonName,
                      builder: (context, String value, _) {
                        return ValueListenableBuilder(
                          valueListenable: isPaymentLoading,
                          builder: (context, isLoading, _) {
                            final CustomRoundedButton
                            button = CustomRoundedButton(
                              buttonTitle: value,
                              showBorder: true,
                              widthPercentage: 0.8,
                              backgroundColor: context.colors.backgroundBrand,
                              onTap: () async {
                                if (isPaymentLoading.value) return;
                                isPaymentLoading.value = true;
                                ClarityService.logAction(
                                  ClarityActions.paymentStarted,
                                  {
                                    'order_id': _bookingDetails!.id ?? '',
                                    'payment_method': selectedPaymentMethod,
                                    'additional_charge_total':
                                        _totalAdditionalCharge,
                                  },
                                );
                                _paymentManager?.dispose();
                                _paymentManager = PaymentGatewayManager(
                                  placedOrderId: _bookingDetails!.id ?? '',
                                  context: context,
                                  paymentGatewaySetting: context
                                      .read<SystemSettingCubit>()
                                      .paymentGatewaysSettings,
                                );

                                if (selectedPaymentMethod == 'razorpay' ||
                                    selectedPaymentMethod == 'stripe' ||
                                    AfsMethod.isAfs(selectedPaymentMethod) ||
                                    selectedPaymentMethod == 'cashfree') {
                                  await _processDirectPayment(
                                    _totalAdditionalCharge,
                                  );
                                } else if (selectedPaymentMethod == 'cod') {
                                  await _processDirectPayment(
                                    _totalAdditionalCharge,
                                  );
                                } else {
                                  await context
                                      .read<AddTransactionCubit>()
                                      .addTransaction(
                                        status: "pending",
                                        orderID: _bookingDetails!.id ?? '',
                                        isAdditionalCharge: '1',
                                        paymentGatewayName:
                                            selectedPaymentMethod,
                                      );
                                }
                                isPaymentLoading.value = false;
                              },
                              child: isLoading
                                  ? Center(
                                      child: CustomCircularProgressIndicator(
                                        color: context.colors.textInverseLight,
                                      ),
                                    )
                                  : null,
                            );
                            // Google requires its own button for Google Pay.
                            if (selectedPaymentMethod == AfsMethod.googlePay &&
                                Platform.isAndroid) {
                              return FractionallySizedBox(
                                widthFactor: 0.8,
                                child: GooglePayButton(
                                  onPressed: () => button.onTap?.call(),
                                  busy: isLoading,
                                ),
                              );
                            }
                            return button;
                          },
                        );
                      },
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _processPayment({
    required AddTransactionSuccess state,
    required String? totalAdditionalCharge,
  }) async {
    String? paymentUrl;

    switch (selectedPaymentMethod) {
      case 'paystack':
        paymentUrl = state.paystackUrl;
        break;
      case 'flutterwave':
        paymentUrl = state.flutterwaveUrl;
        break;
      case 'paypal':
        paymentUrl = state.paypalUrl;
        break;
      case 'xendit':
        paymentUrl = state.xenditUrl;
        break;
    }

    if (paymentUrl != null && paymentUrl.isNotEmpty) {
      ClarityService.logAction(ClarityActions.paymentGatewayRedirected, {
        'order_id': _bookingDetails!.id ?? '',
        'payment_method': selectedPaymentMethod,
        'payment_url': paymentUrl,
        'amount': totalAdditionalCharge ?? '',
      });
      await _paymentManager?.processPayment(
        paymentMethod: selectedPaymentMethod,
        amount: double.parse(
          totalAdditionalCharge == '' ? '0' : totalAdditionalCharge ?? '0',
        ),
        orderId: _bookingDetails!.id ?? '',
        paymentUrl: paymentUrl,
      );
    }
  }

  Future<void> _processDirectPayment(String? totalAdditionalCharge) async {
    ClarityService.logAction(ClarityActions.paymentGatewayRedirected, {
      'order_id': _bookingDetails!.id ?? '',
      'payment_method': selectedPaymentMethod,
      'amount': totalAdditionalCharge ?? '',
      'flow': 'direct',
    });
    await _paymentManager?.processPayment(
      paymentMethod: selectedPaymentMethod,
      amount: double.parse(
        totalAdditionalCharge == '' ? '0' : totalAdditionalCharge ?? '0',
      ),
      orderId: _bookingDetails!.id ?? '',
    );
  }
}
