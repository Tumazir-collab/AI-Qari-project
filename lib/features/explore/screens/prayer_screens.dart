import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/qibla_heading.dart';
import 'package:timezone/timezone.dart' as tz;
import '../../../shared/index.dart';
import '../services/prayer_service.dart';
import 'explore_widgets.dart';
import 'explore_visuals.dart';

String prayerClock(BuildContext context, DateTime time) =>
    TimeOfDay.fromDateTime(time).format(context);

class PrayerScreen extends StatefulWidget {
  const PrayerScreen({super.key});
  @override
  State<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends State<PrayerScreen>
    with WidgetsBindingObserver {
  PrayerSettings? _settings;
  String? _error;
  bool _month = false, _approximate = false;
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load();
      _startTimer();
    } else {
      _timer?.cancel();
    }
  }

  Future<void> _load() async {
    try {
      PrayerService.initializeZones();
      final value = await PrayerService.load();
      if (mounted) {
        setState(() {
          _settings = value;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Prayer settings could not be loaded.');
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _edit() async {
    if (_settings == null) return;
    final changed = await Navigator.of(context).push<PrayerSettings>(
      MaterialPageRoute(
        builder: (_) => PrayerSettingsScreen(
          settings: PrayerSettings.fromJson(_settings!.toJson()),
        ),
      ),
    );
    if (changed == null || !mounted) return;
    await exploreAction(context, () async {
      if (mounted) setState(() => _settings = changed);
      await PrayerService.activate();
      final exact = await PrayerService.schedule(changed);
      if (mounted) {
        setState(() => _approximate = !exact && changed.alerts.isNotEmpty);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    if (settings == null) {
      return ExplorePage(
        title: 'Prayer Times',
        child: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!),
                      TextButton(
                        onPressed: _load,
                        child: const Text('Try again'),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() => _settings = PrayerSettings());
                          _edit();
                        },
                        child: const Text(
                          'Review location and calculation settings',
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      );
    }
    if (!settings.configured) {
      return ExplorePage(
        title: 'Prayer Times',
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 56,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  'Choose your location',
                  style: AppTextStyles.headlineSmall(context),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Use a city or your current location for local prayer times.',
                ),
                const SizedBox(height: 24),
                AppButton(label: 'Set location', onPressed: _edit),
              ],
            ),
          ),
        ),
      );
    }
    late tz.TZDateTime now;
    List<PrayerEntry> today;
    List<PrayerEntry> tomorrow;
    List<PrayerEntry> yesterday;
    final month = <List<PrayerEntry>>[];
    try {
      now = tz.TZDateTime.now(tz.getLocation(settings.zone));
      today = PrayerService.times(settings, now);
      yesterday = PrayerService.times(
        settings,
        DateTime.utc(now.year, now.month, now.day - 1),
      );
      tomorrow = PrayerService.times(
        settings,
        DateTime.utc(now.year, now.month, now.day + 1),
      );
      if (_month) {
        for (
          var day = 1;
          day <= DateTime.utc(now.year, now.month + 1, 0).day;
          day++
        ) {
          month.add(
            PrayerService.times(
              settings,
              DateTime.utc(now.year, now.month, day),
            ),
          );
        }
      }
    } catch (_) {
      return ExplorePage(
        title: 'Prayer Times',
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Times cannot be calculated for this date and location.',
                ),
                TextButton(
                  onPressed: _edit,
                  child: const Text('Review location and calculation settings'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final upcoming = [
      ...today,
      ...tomorrow,
    ].where((e) => e.name != 'Sunrise' && e.time.isAfter(now)).firstOrNull;
    final previous = [
      ...yesterday,
      ...today,
    ].where((e) => e.name != 'Sunrise' && !e.time.isAfter(now)).lastOrNull;
    final period = upcoming == null || previous == null
        ? null
        : upcoming.time.difference(previous.time).inSeconds;
    final progress = period == null || period <= 0
        ? null
        : (now.difference(previous!.time).inSeconds / period).clamp(0.0, 1.0);
    return ExplorePage(
      title: 'Prayer Times',
      actions: [
        IconButton(
          tooltip: 'Prayer settings',
          onPressed: _edit,
          icon: const Icon(Icons.tune),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (!_month && upcoming != null)
            ExploreHero(
              title:
                  '${DateUtils.isSameDay(upcoming.time, now) ? '' : 'Tomorrow · '}${upcoming.name} at ${prayerClock(context, upcoming.time)}',
              subtitle:
                  'Next prayer in ${upcoming.time.difference(now).inHours}h ${upcoming.time.difference(now).inMinutes.remainder(60)}m',
              icon: Icons.schedule_rounded,
              asset: 'assets/explore/explore-mosque.png',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 20),
                  if (progress != null)
                    SizedBox(
                      width: MediaQuery.textScalerOf(context).scale(84),
                      height: MediaQuery.textScalerOf(context).scale(84),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CircularProgressIndicator(
                            value: progress,
                            strokeWidth: 4,
                            color: AppColors.secondaryLight,
                            backgroundColor: Colors.white24,
                            semanticsLabel:
                                'Time elapsed since the previous prayer',
                          ),
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: FittedBox(
                                child: Text(
                                  prayerClock(context, now),
                                  style: const TextStyle(
                                    color: AppColors.secondaryLight,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: AppColors.secondaryLight,
                        size: 18,
                      ),
                      Text(
                        settings.city,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              if (!_month)
                Text(
                  MaterialLocalizations.of(context).formatMediumDate(now),
                  style: AppTextStyles.titleLarge(context),
                ),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Today')),
                  ButtonSegment(value: true, label: Text('This month')),
                ],
                selected: {_month},
                onSelectionChanged: (v) => setState(() => _month = v.first),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            '${PrayerService.methods[settings.method] ?? "Karachi"} · ${settings.hanafi ? "Hanafi" : "Standard"} Asr',
            style: AppTextStyles.bodySmall(context),
          ),
          const SizedBox(height: 16),
          if (!_month)
            for (var i = 0; i < today.length; i++)
              _PrayerTimelineRow(
                prayer: today[i],
                next: today[i].time == upcoming?.time,
                reminder: settings.alerts.contains(today[i].name),
                last: i == today.length - 1,
              ),
          if (_month)
            PrayerMonthView(
              month: now,
              today: now,
              location: settings.city,
              schedules: month,
            ),
          if (_approximate)
            const Text(
              'Exact-alarm access is off. Android may deliver reminders later than the displayed prayer time.',
            ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _edit,
            icon: const Icon(Icons.notifications_outlined),
            label: Text(
              settings.alerts.isEmpty
                  ? 'Set prayer reminders'
                  : '${settings.alerts.length} prayer reminders enabled',
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Calculated times can differ from your mosque timetable. Adjust the calculation settings or minute offsets when needed.',
          ),
        ],
      ),
    );
  }
}

class PrayerMonthView extends StatefulWidget {
  const PrayerMonthView({
    required this.month,
    required this.today,
    required this.location,
    required this.schedules,
    super.key,
  });

  final DateTime month;
  final DateTime today;
  final String location;
  final List<List<PrayerEntry>> schedules;

  @override
  State<PrayerMonthView> createState() => _PrayerMonthViewState();
}

class _PrayerMonthViewState extends State<PrayerMonthView> {
  final _todayKey = GlobalKey();

  bool get _showJumpToToday =>
      widget.month.year == widget.today.year &&
      widget.month.month == widget.today.month;

  Future<void> _jumpToToday() async {
    final target = _todayKey.currentContext;
    if (target == null) return;
    await Scrollable.ensureVisible(
      target,
      alignment: 0.08,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final dayCount = DateTime.utc(
      widget.month.year,
      widget.month.month + 1,
      0,
    ).day;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      MaterialLocalizations.of(
                        context,
                      ).formatMonthYear(widget.month),
                      key: const ValueKey('prayer-month-title'),
                      style: AppTextStyles.titleLarge(context),
                    ),
                  ),
                  if (_showJumpToToday)
                    IconButton(
                      tooltip: 'Jump to today',
                      onPressed: _jumpToToday,
                      icon: const Icon(Icons.today_outlined),
                    ),
                ],
              ),
              Text(widget.location, style: AppTextStyles.bodySmall(context)),
            ],
          ),
        ),
        for (var day = 1; day <= dayCount; day++)
          _PrayerMonthDay(
            date: DateTime(widget.month.year, widget.month.month, day),
            today: widget.today,
            entries: widget.schedules[day - 1],
            anchorKey: day == widget.today.day && _showJumpToToday
                ? _todayKey
                : null,
          ),
      ],
    );
  }
}

class _PrayerMonthDay extends StatelessWidget {
  const _PrayerMonthDay({
    required this.date,
    required this.today,
    required this.entries,
    this.anchorKey,
  });

  final DateTime date;
  final DateTime today;
  final List<PrayerEntry> entries;
  final Key? anchorKey;

  @override
  Widget build(BuildContext context) {
    final isToday =
        date.year == today.year &&
        date.month == today.month &&
        date.day == today.day;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return Padding(
      key: anchorKey,
      padding: EdgeInsets.zero,
      child: AppCard(
        key: ValueKey('prayer-month-day-${date.day}'),
        padding: const EdgeInsets.all(12),
        margin: const EdgeInsets.only(bottom: 10),
        elevation: isToday ? 0 : 1,
        backgroundColor: isToday
            ? AppColors.primaryContainer
            : AppColors.surfaceLight,
        borderColor: isToday ? AppColors.primary : AppColors.borderLight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    MaterialLocalizations.of(context).formatMediumDate(date),
                    style: AppTextStyles.titleMedium(context),
                  ),
                ),
                if (isToday)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryLight,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Today',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth < 360 || scale > 1.35
                    ? 2
                    : 3;
                final gap = 8.0;
                final width =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: 8,
                  children: [
                    for (final entry in entries)
                      SizedBox(
                        width: width,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.name,
                              style: AppTextStyles.labelSmall(context),
                            ),
                            Text(
                              prayerClock(context, entry.time),
                              style: AppTextStyles.bodyMedium(context).copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class PrayerSettingsScreen extends StatefulWidget {
  const PrayerSettingsScreen({required this.settings, super.key});
  final PrayerSettings settings;
  @override
  State<PrayerSettingsScreen> createState() => _PrayerSettingsState();
}

class _PrayerSettingsState extends State<PrayerSettingsScreen> {
  bool _locating = false, _saving = false;
  late final _lat = TextEditingController(text: '${widget.settings.latitude}'),
      _lon = TextEditingController(text: '${widget.settings.longitude}'),
      _city = TextEditingController(text: widget.settings.city),
      _zone = TextEditingController(text: widget.settings.zone);
  @override
  void initState() {
    super.initState();
    PrayerService.initializeZones();
  }

  @override
  void dispose() {
    _lat.dispose();
    _lon.dispose();
    _city.dispose();
    _zone.dispose();
    super.dispose();
  }

  void _setFields() {
    _lat.text = '${widget.settings.latitude}';
    _lon.text = '${widget.settings.longitude}';
    _city.text = widget.settings.city;
    _zone.text = widget.settings.zone;
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;
    return ExplorePage(
      title: 'Prayer settings',
      child: IgnorePointer(
        ignoring: _saving,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const ExploreHero(
              title: 'Make prayer times yours',
              subtitle: 'Choose your location, calculation and reminders.',
              icon: Icons.tune_rounded,
            ),
            const SizedBox(height: 26),
            Text('Location', style: AppTextStyles.titleLarge(context)),
            const SizedBox(height: 8),
            const Text(
              'Choose a city, use your device location or enter coordinates.',
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: PrayerService.cities.containsKey(settings.city)
                  ? settings.city
                  : null,
              decoration: const InputDecoration(labelText: 'City'),
              items: [
                for (final name in PrayerService.cities.keys)
                  DropdownMenuItem(
                    value: name,
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (name) {
                if (name == null) return;
                final city = PrayerService.cities[name]!;
                setState(() {
                  settings.city = name;
                  settings.latitude = city.$1;
                  settings.longitude = city.$2;
                  settings.zone = city.$3;
                  settings.configured = true;
                  _setFields();
                });
              },
            ),
            OutlinedButton.icon(
              onPressed: _locating
                  ? null
                  : () async {
                      setState(() => _locating = true);
                      await exploreAction(context, () async {
                        await PrayerService.locate(settings);
                        if (mounted) setState(_setFields);
                      });
                      if (mounted) setState(() => _locating = false);
                    },
              icon: const Icon(Icons.my_location),
              label: Text(
                _locating ? 'Finding location…' : 'Use current location',
              ),
            ),
            ExpansionTile(
              title: const Text('Other city / coordinates'),
              children: [
                TextField(
                  controller: _city,
                  decoration: const InputDecoration(labelText: 'Location name'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _lat,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Latitude'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _lon,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Longitude'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _zone,
                  decoration: const InputDecoration(
                    labelText: 'Timezone, e.g. Asia/Karachi',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(height: 32),
            Text('Calculation', style: AppTextStyles.titleLarge(context)),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: PrayerService.methods.containsKey(settings.method)
                  ? settings.method
                  : 'karachi',
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Calculation method',
              ),
              items: [
                for (final e in PrayerService.methods.entries)
                  DropdownMenuItem(
                    value: e.key,
                    child: Text(
                      e.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => settings.method = v);
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Hanafi Asr'),
              subtitle: const Text(
                'Off uses the standard earlier Asr calculation.',
              ),
              value: settings.hanafi,
              onChanged: (v) => setState(() => settings.hanafi = v),
            ),
            const SizedBox(height: 16),
            Text(
              'Short prayer notifications',
              style: AppTextStyles.titleLarge(context),
            ),
            for (final name in PrayerService.names.where((n) => n != 'Sunrise'))
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(name),
                value: settings.alerts.contains(name),
                onChanged: (v) => exploreAction(context, () async {
                  if (v) {
                    final granted = await PrayerService.requestAlerts();
                    if (!context.mounted) return;
                    if (!granted) {
                      showAppMessage(
                        context,
                        'Notifications are not enabled. Allow them in Android settings.',
                      );
                      return;
                    }
                  }
                  setState(
                    () => v
                        ? settings.alerts.add(name)
                        : settings.alerts.remove(name),
                  );
                }),
              ),
            ExpansionTile(
              key: const ValueKey('prayer-minute-adjustments'),
              leading: MediaQuery.textScalerOf(context).scale(1) > 1.3
                  ? null
                  : const Icon(Icons.tune_rounded, color: AppColors.primary),
              title: const Text('Minute adjustments'),
              subtitle: const Text('±30 min'),
              backgroundColor: Colors.white,
              collapsedBackgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              collapsedShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              children: [
                for (final name in PrayerService.names)
                  _PrayerOffsetControl(
                    name: name,
                    minutes: settings.offsets[name] ?? 0,
                    onChanged: (value) =>
                        setState(() => settings.offsets[name] = value),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            AppButton(
              label: _saving ? 'Saving…' : 'Save prayer settings',
              fullWidth: true,
              onPressed: _locating || _saving
                  ? null
                  : () async {
                      setState(() => _saving = true);
                      await exploreAction(context, () async {
                        final lat = double.tryParse(_lat.text),
                            lon = double.tryParse(_lon.text);
                        if (lat == null ||
                            lon == null ||
                            !lat.isFinite ||
                            !lon.isFinite ||
                            lat.abs() > 90 ||
                            lon.abs() > 180 ||
                            _city.text.trim().isEmpty) {
                          throw StateError(
                            'Enter a valid location and coordinates.',
                          );
                        }
                        try {
                          tz.getLocation(_zone.text.trim());
                        } catch (_) {
                          throw StateError(
                            'Enter a valid IANA timezone, such as Asia/Karachi.',
                          );
                        }
                        settings.latitude = lat;
                        settings.longitude = lon;
                        settings.city = _city.text.trim();
                        settings.zone = _zone.text.trim();
                        settings.configured = true;
                        PrayerService.times(settings, DateTime.now());
                        await PrayerService.save(settings);
                        if (context.mounted) Navigator.pop(context, settings);
                      });
                      if (mounted) setState(() => _saving = false);
                    },
            ),
          ],
        ),
      ),
    );
  }
}

class _PrayerTimelineRow extends StatelessWidget {
  const _PrayerTimelineRow({
    required this.prayer,
    required this.next,
    required this.reminder,
    required this.last,
  });
  final PrayerEntry prayer;
  final bool next, reminder, last;
  @override
  Widget build(BuildContext context) {
    final icon = switch (prayer.name) {
      'Fajr' => Icons.wb_twilight,
      'Sunrise' => Icons.wb_sunny_outlined,
      'Dhuhr' => Icons.light_mode_outlined,
      'Asr' => Icons.wb_sunny_outlined,
      'Maghrib' => Icons.wb_twilight,
      _ => Icons.nights_stay_outlined,
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 44,
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: next ? AppColors.primaryDark : AppColors.surfaceDark,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 21,
                    color: next ? AppColors.secondaryLight : AppColors.primary,
                  ),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 5),
                      color: AppColors.borderLight,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: next ? AppColors.primaryDark : Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        prayer.name,
                        style: AppTextStyles.titleMedium(context).copyWith(
                          color: next ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        next
                            ? 'Up next'
                            : prayer.name == 'Sunrise'
                            ? 'Sunrise · not a salah'
                            : reminder
                            ? 'Reminder on'
                            : 'Reminder off',
                        style: AppTextStyles.bodySmall(context).copyWith(
                          color: next
                              ? AppColors.secondaryLight
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        prayerClock(context, prayer.time),
                        style: AppTextStyles.titleLarge(context).copyWith(
                          color: next ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                      if (reminder) ...[
                        const SizedBox(width: 10),
                        Icon(
                          Icons.notifications_active_outlined,
                          size: 18,
                          color: next
                              ? AppColors.secondaryLight
                              : AppColors.primary,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});
  @override
  State<QiblaScreen> createState() => _QiblaState();
}

class _QiblaState extends State<QiblaScreen> with WidgetsBindingObserver {
  static const _compass = EventChannel('ai_qari/qibla_compass');
  final _reading = ValueNotifier<QiblaReading?>(null);
  final _filter = QiblaHeadingFilter();
  PrayerSettings? _settings;
  ModalRoute<dynamic>? _route;
  double? _declination;
  String? _error;
  StreamSubscription<dynamic>? _subscription;
  Future<void>? _cancellation;
  Timer? _sensorTimeout;
  int _generation = 0, _loadGeneration = 0;
  bool _foreground = true, _aligned = false;

  Future<void> _chooseLocation() async {
    _stop();
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const PrayerScreen()),
    );
    if (mounted) await _load();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    if (_route?.isCurrent == false) {
      _stop();
    } else if (_settings?.configured == true && _subscription == null) {
      _listen();
    }
  }

  Future<void> _load() async {
    final generation = ++_loadGeneration;
    _stop();
    PrayerSettings? settings;
    try {
      settings = await PrayerService.load();
      double? correction;
      if (!kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android &&
          settings.configured) {
        correction = await const MethodChannel('ai_qari/explore')
            .invokeMethod<double>('declination', {
              'latitude': settings.latitude,
              'longitude': settings.longitude,
            });
      }
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _settings = settings;
        _declination = correction?.isFinite == true ? correction : null;
        _error =
            correction == null &&
                !kIsWeb &&
                defaultTargetPlatform == TargetPlatform.android &&
                settings!.configured
            ? 'True-north correction is unavailable. Use the bearing below with a known north direction.'
            : null;
      });
      _listen();
    } catch (_) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _settings = settings ?? _settings;
        _declination = null;
        _error =
            'The compass could not start. Try again, or use the bearing with a known north direction.';
      });
    }
  }

  void _stop() {
    ++_generation;
    _sensorTimeout?.cancel();
    if (_subscription != null) _cancellation = _subscription!.cancel();
    _subscription = null;
    _aligned = false;
    _reading.value = null;
  }

  void _watchSensor(int generation) {
    _sensorTimeout?.cancel();
    _sensorTimeout = Timer(const Duration(seconds: 4), () {
      if (!mounted || generation != _generation) return;
      _reading.value = null;
      if (_error == null) {
        setState(
          () => _error =
              'No recent compass reading. Try again and keep your phone flat.',
        );
      }
    });
  }

  Future<void> _listen() async {
    _stop();
    final generation = _generation;
    await _cancellation;
    if (!mounted ||
        generation != _generation ||
        !_foreground ||
        _route?.isCurrent == false ||
        _settings?.configured != true ||
        _declination == null ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _filter.reset();
    _watchSensor(generation);
    _subscription = _compass.receiveBroadcastStream().listen(
      (dynamic value) {
        if (!mounted || generation != _generation) return;
        final reading = QiblaReading.fromPlatform(value);
        if (reading == null) return;
        _watchSensor(generation);
        if (_error != null) setState(() => _error = null);
        final corrected = _filter.update(
          normalizeHeading(reading.heading + _declination!),
          reading.timestamp,
        );
        final next = QiblaReading(
          heading: corrected,
          tilt: reading.tilt,
          accuracy: reading.accuracy,
          timestamp: reading.timestamp,
          headingError: reading.headingError,
        );
        final turn = qiblaTurn(
          PrayerService.bearing(_settings!),
          corrected,
        ).abs();
        final trustworthy =
            next.accuracy >= 2 &&
            next.tilt <= 25 &&
            (next.headingError == null || next.headingError! <= 15);
        if (!_aligned && turn <= 3 && trustworthy) {
          _aligned = true;
          final media = MediaQuery.of(context);
          if (!media.disableAnimations && !media.accessibleNavigation) {
            HapticFeedback.selectionClick();
          }
        } else if (turn > 7 || !trustworthy) {
          _aligned = false;
        }
        _reading.value = next;
      },
      onError: (Object _) {
        if (!mounted || generation != _generation) return;
        _sensorTimeout?.cancel();
        _reading.value = null;
        setState(
          () => _error =
              'Live compass unavailable on this device. Use the bearing below with a known north direction.',
        );
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      _listen();
    } else {
      _stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ++_loadGeneration;
    _stop();
    _reading.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    if (settings == null) {
      return ExplorePage(
        title: 'Qibla',
        child: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!),
                      TextButton(
                        onPressed: _load,
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
        ),
      );
    }
    if (!settings.configured) {
      return ExplorePage(
        title: 'Qibla',
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 36),
            const Icon(
              Icons.explore_outlined,
              size: 72,
              color: AppColors.primary,
            ),
            const SizedBox(height: 24),
            Text(
              'Your direction to Makkah',
              textAlign: TextAlign.center,
              style: AppTextStyles.headlineSmall(context),
            ),
            const SizedBox(height: 12),
            const Text(
              'Choose a location in Prayer Times to find your Qibla direction.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Center(
              child: FilledButton.icon(
                onPressed: _chooseLocation,
                icon: const Icon(Icons.location_on_outlined),
                label: const Text('Set location'),
              ),
            ),
          ],
        ),
      );
    }
    final bearing = PrayerService.bearing(settings);
    final supported =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return ExplorePage(
      title: 'Qibla',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
        children: [
          Text(
            'A moment of direction.',
            textAlign: TextAlign.center,
            style: AppTextStyles.headlineSmall(context).copyWith(
              fontSize: 29,
              fontWeight: FontWeight.w800,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton.icon(
              onPressed: _chooseLocation,
              icon: const Icon(Icons.location_on_outlined, size: 18),
              label: Text(
                settings.city,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Point the top of your phone towards the Kaaba.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),
          ValueListenableBuilder<QiblaReading?>(
            valueListenable: _reading,
            builder: (context, reading, _) => _QiblaGuidance(
              reading: reading,
              bearing: bearing,
              supported: supported && _declination != null,
              error: _error,
              onRetry: _load,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Phone top',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final size = math.min(constraints.maxWidth, 370.0);
              return Center(
                child: ValueListenableBuilder<QiblaReading?>(
                  valueListenable: _reading,
                  child: RepaintBoundary(
                    child: SizedBox(
                      width: size,
                      height: size,
                      child: CustomPaint(
                        painter: _QiblaDialPainter(
                          reading: _reading,
                          bearing: bearing,
                        ),
                      ),
                    ),
                  ),
                  builder: (context, reading, dial) => Opacity(
                    key: const ValueKey('qibla-dial-readiness'),
                    opacity:
                        reading != null &&
                            reading.tilt <= 25 &&
                            reading.accuracy >= 2 &&
                            (reading.headingError == null ||
                                reading.headingError! <= 15)
                        ? 1
                        : .45,
                    child: dial,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 24),
          DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              child: Row(
                children: [
                  const Icon(
                    Icons.near_me_outlined,
                    color: AppColors.primary,
                    size: 25,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${bearing.toStringAsFixed(1)}° from true north',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 3),
                        const Text(
                          'Qibla bearing at your selected location',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QiblaGuidance extends StatelessWidget {
  const _QiblaGuidance({
    required this.reading,
    required this.bearing,
    required this.supported,
    required this.error,
    required this.onRetry,
  });
  final QiblaReading? reading;
  final double bearing;
  final bool supported;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final value = reading;
    final turn = value == null ? null : qiblaTurn(bearing, value.heading);
    final flat = value != null && value.tilt <= 25;
    final calibrated =
        value != null &&
        value.accuracy >= 2 &&
        (value.headingError == null || value.headingError! <= 15);
    final aligned = turn != null && turn.abs() <= 3 && flat && calibrated;
    final title = value == null
        ? (error != null || !supported
              ? 'Use a known north direction'
              : 'Finding your direction…')
        : !flat
        ? 'Keep your phone flat'
        : aligned
        ? 'You’re facing Qibla'
        : turn!.abs() <= 3
        ? 'Direction found · check calibration'
        : 'Turn ${turn.abs().round()}° ${turn > 0 ? 'right' : 'left'}';
    final status = value == null
        ? null
        : switch (value.accuracy) {
            3 => 'Sensor confidence: high',
            2 => 'Sensor confidence: medium',
            1 => 'Sensor confidence: low · calibrate',
            _ => 'Sensor confidence: unreliable · calibrate',
          };
    return Semantics(
      label: title,
      child: Column(
        children: [
          Icon(
            aligned
                ? Icons.check_circle_rounded
                : value != null && !flat
                ? Icons.screen_rotation_rounded
                : turn != null && turn < 0
                ? Icons.rotate_left_rounded
                : Icons.rotate_right_rounded,
            size: 28,
            color: aligned ? AppColors.primary : AppColors.secondaryDark,
          ),
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.titleLarge(context).copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.primaryDark,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value == null
                ? error ??
                      (supported
                          ? 'Hold still for a moment, away from metal and electronics.'
                          : 'The dial shows a fixed bearing from north. It does not track this device’s direction.')
                : !flat
                ? 'Lay the phone face up. Tilt: ${value.tilt.round()}°.'
                : aligned
                ? 'Keep your phone steady. May your prayer bring you peace.'
                : 'Follow the gold Kaaba marker to the top of the dial.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
          if (status != null)
            ExpansionTile(
              title: const Text('Sensor details'),
              children: [
                Text(status),
                if (value!.headingError != null)
                  Text(
                    'Sensor-estimated heading error: ±${value.headingError!.toStringAsFixed(0)}°',
                  ),
                const SizedBox(height: 8),
              ],
            ),
          if (error != null)
            TextButton(
              onPressed: onRetry,
              child: const Text('Try compass again'),
            ),
        ],
      ),
    );
  }
}

class _QiblaDialPainter extends CustomPainter {
  _QiblaDialPainter({required this.reading, required this.bearing})
    : super(repaint: reading);
  final ValueListenable<QiblaReading?> reading;
  final double bearing;
  static const _gold = Color(0xFFC99734);
  static const _deep = Color(0xFF0B5144);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * .435;
    final heading = reading.value?.heading ?? 0;
    final target = qiblaTurn(bearing, heading) * math.pi / 180;
    final aligned =
        reading.value != null &&
        qiblaTurn(bearing, heading).abs() <= 3 &&
        reading.value!.accuracy >= 2 &&
        reading.value!.tilt <= 25 &&
        (reading.value!.headingError == null ||
            reading.value!.headingError! <= 15);
    final outer = Rect.fromCircle(center: center, radius: radius);
    canvas.drawShadow(
      Path()..addOval(outer),
      _deep.withValues(alpha: .2),
      12,
      true,
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6AB39B), _deep, Color(0xFF20866C)],
        ).createShader(outer),
    );
    canvas.drawCircle(
      center,
      radius - 6,
      Paint()..color = const Color(0xFFEDF6EC),
    );
    canvas.drawCircle(
      center,
      radius - 9,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _gold.withValues(alpha: .8),
    );
    canvas.drawCircle(
      center,
      radius - 14,
      Paint()
        ..shader = const RadialGradient(
          colors: [Colors.white, Color(0xFFF4F7E9), Color(0xFFE4EFDE)],
        ).createShader(outer),
    );
    final face = radius - 23;
    final tickPaint = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < 120; i++) {
      final radians = i * math.pi / 60 - heading * math.pi / 180;
      final major = i % 10 == 0;
      final middle = i % 5 == 0;
      tickPaint
        ..color = major ? _deep : _deep.withValues(alpha: middle ? .65 : .3)
        ..strokeWidth = major ? 2 : 1;
      final length = major
          ? 12.0
          : middle
          ? 8.0
          : 4.0;
      canvas.drawLine(
        _point(center, face, radians),
        _point(center, face - length, radians),
        tickPaint,
      );
    }
    for (var i = 0; i < 4; i++) {
      final angle = (i * 90 - heading) * math.pi / 180;
      _text(
        canvas,
        ['N', 'E', 'S', 'W'][i],
        _point(center, face - 31, angle),
        size.width * .045,
        i == 0 ? _gold : _deep,
        weight: FontWeight.w800,
      );
    }
    canvas.drawCircle(
      center,
      radius * .58,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8
        ..color = _deep.withValues(alpha: .12),
    );
    canvas.drawCircle(
      center,
      radius * .36,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8
        ..color = _deep.withValues(alpha: .1),
    );
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-heading * math.pi / 180);
    for (var i = 0; i < 8; i++) {
      canvas.save();
      canvas.rotate(i * math.pi / 4);
      final length = radius * (i.isEven ? .46 : .29);
      canvas.drawPath(
        Path()
          ..moveTo(0, -length)
          ..lineTo(9, 0)
          ..lineTo(0, 13)
          ..close(),
        Paint()..color = _deep.withValues(alpha: i.isEven ? .14 : .06),
      );
      canvas.drawPath(
        Path()
          ..moveTo(0, -length)
          ..lineTo(-9, 0)
          ..lineTo(0, 13)
          ..close(),
        Paint()..color = _gold.withValues(alpha: i.isEven ? .18 : .1),
      );
      canvas.restore();
    }
    canvas.restore();
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(target);
    final needleLength = radius * .67;
    canvas.drawPath(
      Path()
        ..moveTo(0, -needleLength)
        ..lineTo(12, 12)
        ..lineTo(0, 4)
        ..lineTo(-12, 12)
        ..close(),
      Paint()
        ..shader =
            const LinearGradient(
              colors: [_gold, Color(0xFFE6C778)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ).createShader(
              Rect.fromLTWH(-12, -needleLength, 24, needleLength + 12),
            ),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, radius * .27)
        ..lineTo(7, 0)
        ..lineTo(-7, 0)
        ..close(),
      Paint()..color = _deep.withValues(alpha: .45),
    );
    canvas.restore();
    final marker = _point(center, radius * .81, target);
    canvas.drawCircle(marker, 18, Paint()..color = _deep);
    canvas.drawCircle(
      marker,
      18,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = _gold,
    );
    _kaaba(canvas, marker, 18);
    canvas.drawCircle(center, 13, Paint()..color = _deep);
    canvas.drawCircle(center, 7, Paint()..color = _gold);
    canvas.drawCircle(center, 2.5, Paint()..color = const Color(0xFFFDF2C9));
    final pointer = Offset(center.dx, center.dy - radius - 8);
    canvas.drawPath(
      Path()
        ..moveTo(pointer.dx - 6, pointer.dy - 5)
        ..lineTo(pointer.dx + 6, pointer.dy - 5)
        ..lineTo(pointer.dx, pointer.dy + 5)
        ..close(),
      Paint()..color = aligned ? AppColors.primary : _gold,
    );
  }

  Offset _point(Offset center, double radius, double angle) =>
      center + Offset(math.sin(angle) * radius, -math.cos(angle) * radius);

  void _text(
    Canvas canvas,
    String text,
    Offset at,
    double size,
    Color color, {
    FontWeight weight = FontWeight.w600,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Roboto',
          fontSize: size,
          color: color,
          fontWeight: weight,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, at - Offset(painter.width / 2, painter.height / 2));
  }

  void _kaaba(Canvas canvas, Offset center, double size) {
    final rect = Rect.fromCenter(
      center: center,
      width: size,
      height: size * .84,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(2)),
      Paint()..color = const Color(0xFF162E28),
    );
    canvas.drawRect(
      Rect.fromLTWH(rect.left, rect.top + 4, rect.width, 3),
      Paint()..color = const Color(0xFFE3BE64),
    );
    canvas.drawRect(
      Rect.fromLTWH(rect.right - 6, rect.bottom - 7, 3, 6),
      Paint()..color = const Color(0xFFE3BE64),
    );
    canvas.drawLine(
      rect.topLeft,
      rect.topRight,
      Paint()
        ..color = const Color(0xFFF5E2AC)
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _QiblaDialPainter oldDelegate) =>
      oldDelegate.bearing != bearing || oldDelegate.reading != reading;
}

class _PrayerOffsetControl extends StatelessWidget {
  const _PrayerOffsetControl({
    required this.name,
    required this.minutes,
    required this.onChanged,
  });
  final String name;
  final int minutes;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) {
    final label = Wrap(
      spacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(
          switch (name) {
            'Fajr' => Icons.wb_twilight_rounded,
            'Sunrise' => Icons.wb_sunny_outlined,
            'Dhuhr' => Icons.wb_sunny_rounded,
            'Asr' => Icons.wb_cloudy_outlined,
            'Maghrib' => Icons.wb_twilight_rounded,
            _ => Icons.nightlight_round,
          },
          color: AppColors.secondaryDark,
          size: 22,
        ),
        Text(name, style: AppTextStyles.titleMedium(context)),
      ],
    );
    final stepper = Container(
      decoration: BoxDecoration(
        color: AppColors.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton.filledTonal(
            tooltip: 'Earlier $name',
            onPressed: minutes <= -30 ? null : () => onChanged(minutes - 1),
            icon: const Icon(Icons.remove_rounded),
          ),
          Semantics(
            liveRegion: true,
            label: '$name adjustment',
            value: minutes == 0
                ? 'No adjustment'
                : '${minutes.abs()} minutes ${minutes < 0 ? 'earlier' : 'later'}',
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      minutes > 0 ? '+$minutes' : '$minutes',
                      style: AppTextStyles.titleLarge(context).copyWith(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text('min', style: AppTextStyles.bodySmall(context)),
                  ],
                ),
              ),
            ),
          ),
          IconButton.filledTonal(
            tooltip: 'Later $name',
            onPressed: minutes >= 30 ? null : () => onChanged(minutes + 1),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: LayoutBuilder(
        builder: (context, bounds) =>
            bounds.maxWidth < 300 * MediaQuery.textScalerOf(context).scale(1)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  label,
                  const SizedBox(height: 8),
                  Align(alignment: Alignment.centerRight, child: stepper),
                ],
              )
            : Row(
                children: [
                  Expanded(child: label),
                  stepper,
                ],
              ),
      ),
    );
  }
}
