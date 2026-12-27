import 'package:e_demand/app/generalImports.dart';
import 'package:e_demand/data/model/quickService/quickServiceModels.dart';
import 'package:e_demand/data/repository/quickServiceRepository.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'quickServiceFormScreen.dart';
import 'quickServiceStatusScreen.dart';
import 'quickServiceTexts.dart';
import 'quickServiceWidgets.dart';

/// Opened by a tap on the hourly maids category. Loads the settings for the
/// customer's location and replaces itself with the booking form (or the
/// request in progress). A slow or failed check offers "Try again" and a
/// location without the service says so; neither falls back to the old page.
///
/// Pops with false when the server moved Quick Service to another category, so
/// the normal category page should open instead.
class QuickServiceGateScreen extends StatefulWidget {
  const QuickServiceGateScreen({required this.categoryId, super.key});

  final String categoryId;

  static Route<bool> route(final String categoryId) => CupertinoPageRoute<bool>(
    builder: (final _) => QuickServiceGateScreen(categoryId: categoryId),
  );

  @override
  State<QuickServiceGateScreen> createState() => _QuickServiceGateScreenState();
}

enum _GateState { loading, failed, notInArea }

class _QuickServiceGateScreenState extends State<QuickServiceGateScreen> {
  _GateState _state = _GateState.loading;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    QuickServiceConfig? config;
    try {
      config = await QuickServiceRepository()
          .config(
            latitude: HiveRepository.getLatitude,
            longitude: HiveRepository.getLongitude,
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      if (mounted) setState(() => _state = _GateState.failed);
      return;
    }
    if (!mounted) return;
    if (config == null) {
      setState(() => _state = _GateState.notInArea);
      return;
    }
    // The customer already went back while the answer was on its way.
    if (ModalRoute.of(context)?.isCurrent != true) return;
    if (config.categoryId != widget.categoryId) {
      Navigator.pop(context, false);
      return;
    }
    await Navigator.pushReplacement(
      context,
      config.activeRequest != null
          ? QuickServiceStatusScreen.route(config.activeRequest!.id)
          : QuickServiceFormScreen.route(config),
      result: true,
    );
  }

  void _retry() {
    setState(() => _state = _GateState.loading);
    _load();
  }

  @override
  Widget build(final BuildContext context) => Scaffold(
    backgroundColor: context.colors.backgroundSecondary,
    appBar: AppBar(
      backgroundColor: context.colors.surfacePrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      iconTheme: IconThemeData(color: context.colors.textPrimary),
      titleSpacing: 0,
      title: CustomText(
        qsText(context, 'qsShortTitle'),
        fontSize: 17,
        fontWeight: FontWeight.w800,
      ),
    ),
    body: Center(
      child: _state == _GateState.loading
          ? const CircularProgressIndicator()
          : _message(notInArea: _state == _GateState.notInArea),
    ),
  );

  Widget _message({required final bool notInArea}) => SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        Icon(
          notInArea ? Icons.location_off_rounded : Icons.wifi_off_rounded,
          size: 56,
          color: context.colors.backgroundBrand,
        ),
        const SizedBox(height: 14),
        CustomText(
          qsText(context, notInArea ? 'qsNotInAreaTitle' : 'qsLoadFailedTitle'),
          fontSize: 17,
          fontWeight: FontWeight.w800,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        CustomText(
          qsText(context, notInArea ? 'qsNotInAreaBody' : 'qsLoadFailedBody'),
          fontSize: 13.5,
          color: context.colors.textSecondary,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        QsPrimaryButton(
          label: qsText(context, notInArea ? 'qsBackHome' : 'qsTryAgain'),
          onTap: notInArea
              ? () => Navigator.popUntil(context, (final r) => r.isFirst)
              : _retry,
        ),
      ],
    ),
  );
}
