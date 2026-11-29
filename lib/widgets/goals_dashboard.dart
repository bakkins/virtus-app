import 'package:flutter/material.dart';
import 'package:virtus_app/models/weekly_goals.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';
import 'package:virtus_app/widgets/common/progress_row.dart';

class GoalsDashboard extends StatefulWidget {
  const GoalsDashboard({
    super.key,
    required this.repository,
    required this.settingsRepository,
    this.revision = 0,
  });

  final StatisticsRepository repository;
  final SettingsRepository settingsRepository;
  final int revision;

  @override
  State<GoalsDashboard> createState() => _GoalsDashboardState();
}

class _GoalsDashboardState extends State<GoalsDashboard> {
  WeeklyGoals _goals = WeeklyGoals.defaultGoals;
  int _workouts = 0;
  double _volume = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(GoalsDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision ||
        oldWidget.repository != widget.repository ||
        oldWidget.settingsRepository != widget.settingsRepository) {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final goals = await widget.settingsRepository.loadGoals();
      final workouts = await widget.repository.workoutsThisWeek();
      final volume = await widget.repository.volumeThisWeek();
      if (!mounted) return;
      setState(() {
        _goals = goals;
        _workouts = workouts;
        _volume = volume;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  double _progress(double current, double goal) {
    if (goal <= 0) return 0;
    return (current / goal).clamp(0.0, 1.0).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final tokens = context.appTokens;
    final volumeGoal = _goals.volume;

    return AppCard(
      margin: EdgeInsets.symmetric(horizontal: tokens.spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.flag, size: tokens.iconSize.medium),
              SizedBox(width: tokens.spacing.sm),
              Text('Weekly goals', style: textTheme.titleMedium),
            ],
          ),
          SizedBox(height: tokens.spacing.md),
          ProgressRow(
            icon: Icons.fitness_center,
            label: 'Completed workouts',
            display: '$_workouts / ${_goals.workouts}',
            progress: _loading
                ? 0
                : _progress(_workouts.toDouble(), _goals.workouts.toDouble()),
          ),
          if (volumeGoal != null) ...[
            SizedBox(height: tokens.spacing.md),
            ProgressRow(
              icon: Icons.monitor_weight,
              label: 'Volume',
              display:
                  '${_volume.toStringAsFixed(0)} / '
                  '${volumeGoal.toStringAsFixed(0)} kg',
              progress: _loading ? 0 : _progress(_volume, volumeGoal),
            ),
          ],
        ],
      ),
    );
  }
}
