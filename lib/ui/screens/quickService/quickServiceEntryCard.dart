import 'package:e_demand/app/generalImports.dart';
import 'package:e_demand/data/model/quickService/quickServiceModels.dart';
import 'package:e_demand/data/repository/quickServiceRepository.dart';
import 'package:flutter/material.dart';

import 'quickServiceFormScreen.dart';
import 'quickServiceStatusScreen.dart';
import 'quickServiceTexts.dart';
import 'quickServiceWidgets.dart';

/// Banner on the Ladies Cleaning category page. Shows nothing unless Quick
/// Service is on for the customer's country and this is its category.
class QuickServiceEntryCard extends StatefulWidget {
  const QuickServiceEntryCard({required this.categoryId, super.key});

  final String categoryId;

  @override
  State<QuickServiceEntryCard> createState() => _QuickServiceEntryCardState();
}

class _QuickServiceEntryCardState extends State<QuickServiceEntryCard> {
  QuickServiceConfig? _config;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final QuickServiceConfig? c = await QuickServiceRepository().config(
        latitude: HiveRepository.getLatitude,
        longitude: HiveRepository.getLongitude,
      );
      if (mounted) setState(() => _config = c);
    } catch (_) {
      // No card is shown.
    }
  }

  Future<void> _open() async {
    final QuickServiceConfig? c = _config;
    if (c == null) return;
    if (c.activeRequest != null) {
      await Navigator.push(
        context,
        QuickServiceStatusScreen.route(c.activeRequest!.id),
      );
    } else {
      await Navigator.push(context, QuickServiceFormScreen.route(c));
    }
    if (mounted) await _load();
  }

  @override
  Widget build(final BuildContext context) {
    final QuickServiceConfig? c = _config;
    if (c == null || c.categoryId.isEmpty || c.categoryId != widget.categoryId) {
      return const SizedBox.shrink();
    }
    final bool active = c.activeRequest != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _open,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(
                colors: [
                  context.colors.backgroundBrand,
                  Color.lerp(context.colors.backgroundBrand, qsPink, 0.55)!,
                ],
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.bolt_rounded, color: Colors.white, size: 14),
                            const SizedBox(width: 2),
                            Text(
                              qsText(context, 'qsTag'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        active ? qsText(context, 'qsResume') : qsText(context, 'qsEntryTitle'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        active
                            ? qsText(context, 'qsSearchingTitle')
                            : qsFormat(context, 'qsEntryFrom', {'price': c.money(c.rateWithout)}),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    active ? qsText(context, 'qsResumeOpen') : qsText(context, 'qsBookNow'),
                    style: TextStyle(
                      color: context.colors.backgroundBrand,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
