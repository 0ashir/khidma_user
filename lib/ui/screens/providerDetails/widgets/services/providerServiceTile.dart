import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

/// Texts of the provider page redesign: the server language file wins when it
/// has the key (and, in Arabic, Arabic text); otherwise the built-in en/ar text.
const Map<String, (String, String)> _pdTexts = {
  'pdPopular': ('Popular', 'الأكثر طلباً'),
  'pdOff': ('{n}% OFF', 'خصم {n}%'),
  'pdAdd': ('ADD', 'أضف'),
  'pdServicesCount': ('{n} Services', '{n} خدمات'),
  'pdServiceCount': ('1 Service', 'خدمة واحدة'),
  'pdAllServices': ('All Services', 'كل الخدمات'),
  'pdReviewsCount': ('{n} Reviews', '{n} تقييمات'),
};

String pdText(BuildContext context, String key, [Map<String, Object> values = const {}]) {
  final (String en, String ar) = _pdTexts[key] ?? (key, key);
  final String server = key.translate(context: context);
  final bool isAr = Localizations.localeOf(context).languageCode == 'ar';
  final bool missing = server.isEmpty || server == key;
  String text = (!missing && (!isAr || RegExp('[\u0600-\u06FF]').hasMatch(server)))
      ? server
      : (isAr ? ar : en);
  values.forEach((k, v) => text = text.replaceAll('{$k}', '$v'));
  return text;
}

/// One service row of the provider page: photo (with an optional "Popular"
/// badge) on the start side; title, description, people, duration, price,
/// discount and the ADD button on the other side.
class ProviderServiceTile extends StatelessWidget {
  const ProviderServiceTile({
    required this.service,
    required this.providerId,
    required this.isProviderAvailableAtLocation,
    required this.onTap,
    this.serviceProviderName,
    super.key,
  });

  final Services service;
  final String providerId;
  final String isProviderAvailableAtLocation;
  final String? serviceProviderName;
  final VoidCallback onTap;

  /// "Popular" shows when the admin/provider put the tag "popular" on the service.
  bool get _isPopular => (service.tags ?? '')
      .split(',')
      .any((t) => t.trim().toLowerCase() == 'popular');

  @override
  Widget build(BuildContext context) {
    final String price = service.price ?? '0';
    final String discounted = service.discountedPrice ?? '0';
    final bool hasDiscount = discounted != '0' && discounted.isNotEmpty;
    final double percent = double.tryParse(service.discountPercentage ?? '0') ?? 0;
    final Color muted = context.colors.textSecondary;

    return CustomInkWellContainer(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: context.colors.backgroundPrimary,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.colors.borderMuted),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 96,
                height: 96,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomCachedNetworkImage(
                      networkImageUrl: service.imageOfTheService ?? '',
                      width: 96,
                      height: 96,
                      fit: BoxFit.cover,
                      avoideResponsive: true,
                    ),
                    if (_isPopular)
                      PositionedDirectional(
                        top: 6,
                        start: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: context.colors.backgroundBrand,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.star_rounded, size: 11, color: Color(0xFFFFC107)),
                              const SizedBox(width: 2),
                              Text(
                                pdText(context, 'pdPopular'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomText(
                    service.translatedTitle ?? service.title ?? '',
                    maxLines: 1,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: context.colors.textPrimary,
                  ),
                  if ((service.translatedDescription ?? '').isNotEmpty) ...[
                    const SizedBox(height: 2),
                    CustomText(
                      service.translatedDescription!,
                      maxLines: 1,
                      fontSize: 11,
                      color: muted,
                    ),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.person_outline_rounded, size: 13, color: muted),
                      const SizedBox(width: 3),
                      Flexible(
                        child: CustomText(
                          '${service.numberOfMembersRequired ?? '1'} ${'person'.translate(context: context)}',
                          maxLines: 1,
                          fontSize: 11,
                          color: muted,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Icon(Icons.access_time_rounded, size: 13, color: muted),
                      const SizedBox(width: 3),
                      Flexible(
                        child: CustomText(
                          '${service.duration ?? '0'} ${(service.durationType ?? 'minutes').translate(context: context)}',
                          maxLines: 1,
                          fontSize: 11,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 6,
                              children: [
                                CustomText(
                                  (hasDiscount ? discounted : price).countryPriceFormat(context),
                                  maxLines: 1,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: context.colors.textBrand,
                                ),
                                if (hasDiscount)
                                  CustomText(
                                    price.countryPriceFormat(context),
                                    maxLines: 1,
                                    fontSize: 12,
                                    color: context.colors.textTertiary,
                                    showLineThrough: true,
                                    underlineOrLineColor: context.colors.textTertiary,
                                  ),
                              ],
                            ),
                            if (hasDiscount && percent > 0) ...[
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: context.colors.backgroundSuccessSubtle,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.local_offer_rounded, size: 11, color: context.colors.iconSuccess),
                                    const SizedBox(width: 3),
                                    Text(
                                      pdText(context, 'pdOff', {'n': percent.round()}),
                                      style: TextStyle(
                                        color: context.colors.textSuccess,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      MultiBlocProvider(
                        providers: [
                          BlocProvider<AddServiceIntoCartCubit>(
                            create: (_) => AddServiceIntoCartCubit(CartRepository()),
                          ),
                          BlocProvider<RemoveServiceFromCartCubit>(
                            create: (_) => RemoveServiceFromCartCubit(CartRepository()),
                          ),
                        ],
                        child: AddButton(
                          serviceId: service.id ?? '',
                          providerId: providerId,
                          isProviderAvailableAtLocation: isProviderAvailableAtLocation,
                          backgroundColor: context.colors.backgroundPrimary,
                          maximumAllowedQuantity: int.tryParse(service.maxQuantityAllowed ?? '0') ?? 0,
                          alreadyAddedQuantity: isProviderAvailableAtLocation == '0'
                              ? 0
                              : int.parse(
                                  context.read<CartCubit>().getServiceCartQuantity(
                                        serviceId: service.id ?? '',
                                      ),
                                ),
                          height: 30,
                          padding: 8,
                          iconSize: 14,
                          countFontSize: 13,
                          plusIconLabel: pdText(context, 'pdAdd'),
                          serviceProviderName: serviceProviderName,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
