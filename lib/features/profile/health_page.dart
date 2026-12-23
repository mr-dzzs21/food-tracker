import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:health/health.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/format.dart';
import '../../l10n/app_localizations.dart';

typedef HealthSummary = ({double? kg, int? steps, double? activeKcal});
typedef HealthReader = Future<HealthSummary> Function(DateTime now);
final healthReaderProvider = Provider<HealthReader>((_) => readHealthSummary);

String healthName() => defaultTargetPlatform == TargetPlatform.iOS
    ? 'Apple Health'
    : 'Health Connect';

/// User-initiated read only. Never persist or send these values, and never
/// add device energy estimates to a goal that already includes activity.
Future<HealthSummary> readHealthSummary(DateTime now) async {
  final health = Health();
  await health.configure();
  const types = [
    HealthDataType.WEIGHT,
    HealthDataType.STEPS,
    HealthDataType.ACTIVE_ENERGY_BURNED,
  ];
  // Android exposes individual grants. After a partial grant, honour the
  // selected subset on subsequent reads. On iOS read grants are private.
  Future<Set<HealthDataType>> available() async {
    if (defaultTargetPlatform != TargetPlatform.android) return {};
    return {
      for (final type in types)
        if (await health.hasPermissions(
              [type],
              permissions: [HealthDataAccess.READ],
            ) ==
            true)
          type,
    };
  }

  var readable = await available();
  if (readable.isEmpty) {
    final granted = await health.requestAuthorization(
      types,
      permissions: List.filled(types.length, HealthDataAccess.READ),
    );
    if (!granted) return (kg: null, steps: null, activeKcal: null);
    readable = defaultTargetPlatform == TargetPlatform.android
        ? await available()
        : types.toSet();
  }
  final start = DateTime(now.year, now.month, now.day);
  // One permission may be absent even if another was granted.
  Future<T?> optional<T>(HealthDataType type, Future<T?> Function() get) async {
    if (!readable.contains(type)) return null;
    try {
      return await get();
    } on Exception {
      return null;
    }
  }

  final (kg, steps, active) = await (
    optional<double>(HealthDataType.WEIGHT, () async {
      final weights = await health.getHealthDataFromTypes(
        startTime: start,
        endTime: now,
        types: const [HealthDataType.WEIGHT],
      );
      weights.sort((a, b) => b.dateTo.compareTo(a.dateTo));
      for (final point in weights) {
        if (point.value case NumericHealthValue(:final numericValue)) {
          if (numericValue.isFinite && numericValue > 0) {
            return numericValue.toDouble();
          }
        }
      }
      return null;
    }),
    optional<int>(
      HealthDataType.STEPS,
      () => health.getTotalStepsInInterval(start, now),
    ),
    optional<double>(HealthDataType.ACTIVE_ENERGY_BURNED, () async {
      final samples = await health.getHealthIntervalDataFromTypes(
        startDate: start,
        endDate: now,
        types: const [HealthDataType.ACTIVE_ENERGY_BURNED],
        interval: 3600,
      );
      final values = samples
          .map((e) => e.value)
          .whereType<NumericHealthValue>();
      if (values.isEmpty) return null;
      return values.fold<double>(0, (sum, v) => sum + v.numericValue);
    }),
  ).wait;
  return (kg: kg, steps: steps, activeKcal: active);
}

class HealthPage extends ConsumerStatefulWidget {
  const HealthPage({super.key});
  @override
  ConsumerState<HealthPage> createState() => _HealthPageState();
}

class _HealthPageState extends ConsumerState<HealthPage> {
  HealthSummary? summary;
  bool loading = false;
  bool failed = false;
  String? day;
  Future<void> read() async {
    if (loading) return;
    setState(() {
      loading = true;
      summary = null;
      failed = false;
    });
    final now = ref.read(clockProvider).now();
    day = dayKeyOf(now);
    try {
      final result = await ref.read(healthReaderProvider)(now);
      if (!mounted) return;
      summary = result;
      failed =
          result.kg == null &&
          result.steps == null &&
          result.activeKcal == null;
    } on Object {
      failed = true;
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final today = ref.watch(todayProvider);
    return Scaffold(
      appBar: AppBar(title: Text(healthName())),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(l10n.healthExplanation(healthName())),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: loading ? null : read,
            child: Text(l10n.healthRead),
          ),
          if (loading) const LinearProgressIndicator(),
          if (failed) Text(l10n.healthUnavailable),
          if (summary case final result? when !failed && day == today) ...[
            for (final item in [
              (l10n.healthSteps, result.steps?.toString()),
              (
                l10n.healthActive,
                result.activeKcal == null
                    ? null
                    : l10n.unitKcal(formatKcal(result.activeKcal!, locale)),
              ),
              (
                l10n.healthWeight,
                result.kg == null
                    ? null
                    : l10n.weightKg(formatKg(result.kg!, locale)),
              ),
            ])
              ListTile(
                title: Text(item.$1),
                subtitle: Text(item.$2 ?? l10n.healthMissing),
              ),
          ],
        ],
      ),
    );
  }
}
