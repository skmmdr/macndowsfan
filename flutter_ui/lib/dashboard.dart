import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'controller.dart';
import 'history_stats.dart';
import 'models.dart';
import 'theme.dart';
import 'widgets/activity_chart.dart';
import 'widgets/fan_curve.dart';
import 'widgets/fan_gauge.dart';
import 'widgets/glass_card.dart';
import 'widgets/history_dialog.dart';
import 'widgets/sensor_card.dart';
import 'widgets/session_stats_dialog.dart';
import 'widgets/status_pill.dart';

class Dashboard extends StatelessWidget {
  const Dashboard({
    super.key,
    required this.controller,
    required this.version,
    this.onQuit,
    required this.onCompact,
  });

  final MonitorController controller;
  final String version;
  final VoidCallback? onQuit;
  final VoidCallback onCompact;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final snap = controller.snapshot;
        return Stack(
          children: [
            const _Background(),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                child: Column(
                  children: [
                    _Header(
                      controller: controller,
                      onQuit: onQuit,
                      onCompact: onCompact,
                    ),
                    if (controller.actionError != null ||
                        (!snap.ok &&
                            snap.error != null &&
                            snap.fans.isNotEmpty)) ...[
                      const SizedBox(height: 8),
                      _ActionError(text: controller.actionError ?? snap.error!),
                    ],
                    const SizedBox(height: 12),
                    Expanded(
                      child: snap.fans.isEmpty
                          ? _ErrorView(controller: controller, version: version)
                          : LayoutBuilder(
                              builder: (context, constraints) {
                                final wide = constraints.maxWidth >= 820;
                                if (wide) {
                                  return Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        flex: 5,
                                        child: _ScrollColumn(
                                          child: _FanColumn(
                                            controller: controller,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        flex: 6,
                                        child: _ScrollColumn(
                                          child: Column(
                                            children: [
                                              _SensorsPanel(
                                                controller: controller,
                                              ),
                                              const SizedBox(height: 16),
                                              _SessionPanel(
                                                controller: controller,
                                              ),
                                              const SizedBox(height: 16),
                                              _SystemPanel(
                                                controller: controller,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                }
                                return SingleChildScrollView(
                                  child: Column(
                                    children: [
                                      _FanColumn(controller: controller),
                                      const SizedBox(height: 14),
                                      _SensorsPanel(controller: controller),
                                      const SizedBox(height: 16),
                                      _SessionPanel(controller: controller),
                                      const SizedBox(height: 16),
                                      _SystemPanel(controller: controller),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 6),
                    _Footer(controller: controller, version: version),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ScrollColumn extends StatefulWidget {
  const _ScrollColumn({required this.child});

  final Widget child;

  @override
  State<_ScrollColumn> createState() => _ScrollColumnState();
}

class _ScrollColumnState extends State<_ScrollColumn> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      controller: _controller,
      thumbVisibility: false,
      child: SingleChildScrollView(
        controller: _controller,
        child: widget.child,
      ),
    );
  }
}

class _Background extends StatelessWidget {
  const _Background();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: const [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0B100E), Color(0xFF0E1512)],
              ),
            ),
          ),
          Positioned(
            top: -220,
            right: -120,
            child: _Glow(size: 560, color: AppColors.accent, opacity: 0.045),
          ),
          Positioned(
            bottom: -260,
            left: -160,
            child: _Glow(size: 560, color: AppColors.accent2, opacity: 0.03),
          ),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color, required this.opacity});

  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: 0),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.controller,
    required this.onCompact,
    this.onQuit,
  });

  final MonitorController controller;
  final VoidCallback onCompact;
  final VoidCallback? onQuit;

  @override
  Widget build(BuildContext context) {
    final snap = controller.snapshot;
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      radius: 18,
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        children: [
          const SizedBox(
            width: 176,
            child: Row(
              children: [
                _Logo(),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'macndowsfan',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          StatusPill(
            ok: snap.ok,
            hasError: snap.error != null,
            label: snap.error != null && snap.fans.isNotEmpty
                ? 'Control error'
                : null,
          ),
          if (snap.updatedMs > 0) _Updated(updatedMs: snap.updatedMs),
          FilledButton.icon(
            onPressed: controller.restoreAutomatic,
            icon: const Icon(Icons.restore_rounded, size: 15),
            label: const Text('Restore auto'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              visualDensity: VisualDensity.compact,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Session statistics',
                onPressed: () => showSessionStatsDialog(context, controller),
                icon: const Icon(Icons.query_stats_rounded, size: 18),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: 'Compact widget',
                onPressed: onCompact,
                icon: const Icon(
                  Icons.picture_in_picture_alt_outlined,
                  size: 18,
                ),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: 'Reconnect SMC',
                onPressed: controller.reconnect,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                visualDensity: VisualDensity.compact,
              ),
              if (onQuit != null)
                IconButton(
                  tooltip: 'Quit',
                  onPressed: onQuit,
                  icon: const Icon(Icons.power_settings_new_rounded, size: 18),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 42,
      height: 42,
      child: Column(
        children: [
          Expanded(
            child: Row(
              children: const [
                Expanded(
                  child: _LogoTile(
                    color: AppColors.accent,
                    child: Icon(
                      Icons.air_rounded,
                      size: 13,
                      color: Color(0xFF16210F),
                    ),
                  ),
                ),
                SizedBox(width: 3),
                Expanded(child: _LogoTile(color: AppColors.accent2)),
              ],
            ),
          ),
          const SizedBox(height: 3),
          Expanded(
            child: Row(
              children: const [
                Expanded(child: _LogoTile(color: AppColors.card2)),
                SizedBox(width: 3),
                Expanded(child: _LogoTile(color: AppColors.border)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LogoTile extends StatelessWidget {
  const _LogoTile({required this.color, this.child});

  final Color color;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: child,
    );
  }
}

class _Updated extends StatelessWidget {
  const _Updated({required this.updatedMs});

  final int updatedMs;

  @override
  Widget build(BuildContext context) {
    final age = (DateTime.now().millisecondsSinceEpoch - updatedMs).clamp(
      0,
      999999,
    );
    final text = age < 1500
        ? 'live'
        : '${(age / 1000).toStringAsFixed(1)}s ago';
    return Text(
      text,
      style: TextStyle(
        fontSize: 10,
        color: age < 3000
            ? AppColors.green.withValues(alpha: 0.8)
            : AppColors.muted,
      ),
    );
  }
}

class _ActionError extends StatelessWidget {
  const _ActionError({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.red.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.red.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 15,
            color: AppColors.red,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: AppColors.red),
            ),
          ),
        ],
      ),
    );
  }
}

class _FanColumn extends StatelessWidget {
  const _FanColumn({required this.controller});

  final MonitorController controller;

  @override
  Widget build(BuildContext context) {
    final fans = controller.snapshot.fans;
    if (fans.isEmpty) {
      return const GlassCard(
        child: SizedBox(
          height: 160,
          child: Center(
            child: Text(
              'Waiting for fan data…',
              style: TextStyle(color: AppColors.muted),
            ),
          ),
        ),
      );
    }

    final index = controller.selectedFan.clamp(0, fans.length - 1).toInt();
    final fan = fans[index];
    final setting = controller.fanSetting(index) ?? FanSetting();
    final lo = fan.minRpm > 0 ? fan.minRpm : 800.0;
    final hi = fan.maxRpm > lo ? fan.maxRpm : lo + 1;

    double? peak;
    String peakLabel = 'no sensors';
    for (final t in controller.snapshot.temps) {
      final v = t.value;
      if (v == null || !v.isFinite) continue;
      if (peak == null || v > peak) {
        peak = v;
        peakLabel = t.label;
      }
    }

    final rpmHistory = controller.fanRpmHistory[fan.index] ?? const <double>[];
    final unavailableReasons = <String>{
      for (final profile in FanProfile.values)
        ?controller.profileUnavailableReason(index, profile),
    };

    return Column(
      children: [
        if (fans.length > 1) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < fans.length; i++)
                ChoiceChip(
                  label: Text(fans[i].name),
                  selected: i == index,
                  onSelected: (_) => controller.selectFan(i),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        GlassCard(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2E4337), Color(0xFF1B2722)],
          ),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fan.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${fan.minRpm.round()}–${fan.maxRpm.round()} RPM',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _Tag(
                        text: switch (fan.forced) {
                          true => 'FORCED',
                          false => 'AUTO',
                          null => 'MODE UNKNOWN',
                        },
                        color: switch (fan.forced) {
                          true => AppColors.accent,
                          false => AppColors.green,
                          null => AppColors.amber,
                        },
                      ),
                      if (fan.target != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Target ${fan.target!.round()} RPM',
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 2),
              FanGauge(
                rpm: fan.actual,
                minRpm: fan.minRpm,
                maxRpm: fan.maxRpm,
                name: fan.name,
                size: 204,
              ),
              const SizedBox(height: 8),
              Tooltip(
                message: 'Right-click for the full fan history',
                child: GestureDetector(
                  onSecondaryTapUp: (details) => _showFanMenu(
                    context,
                    details.globalPosition,
                    fan,
                    controller,
                  ),
                  child: _RpmTrend(
                    history: rpmHistory,
                    target: fan.target,
                    minRpm: lo,
                    maxRpm: hi,
                    sampleSeconds: controller.sampleSeconds,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                icon: Icons.speed_rounded,
                label: 'TARGET',
                value: fan.target == null
                    ? '—'
                    : fan.target!.round().toString(),
                unit: 'RPM',
                accent: AppColors.accent2,
                caption: setting.mode.label,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(
                icon: Icons.local_fire_department_rounded,
                label: 'HOTTEST NOW',
                value: peak == null ? '—' : peak.toStringAsFixed(0),
                unit: '°C',
                accent: tempColor(peak),
                caption: peakLabel,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        GlassCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const _SectionLabel('PROFILE'),
                  const Spacer(),
                  Text(
                    setting.profile == FanProfile.custom.id
                        ? 'Custom'
                        : FanProfileX.fromId(setting.profile).label,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final profile in FanProfile.values)
                    _ProfileChip(
                      label: profile.label,
                      tooltip:
                          controller.profileUnavailableReason(index, profile) ??
                          profile.hint,
                      selected: setting.profile == profile.id,
                      onTap:
                          controller.profileUnavailableReason(index, profile) ==
                              null
                          ? () => controller.applyProfile(index, profile)
                          : null,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 16,
                child: Text(
                  unavailableReasons.isEmpty ? '' : unavailableReasons.first,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.muted,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        GlassCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SectionLabel('CONTROL'),
              const SizedBox(height: 8),
              SegmentedButton<ControlMode>(
                segments: const [
                  ButtonSegment(
                    value: ControlMode.automatic,
                    icon: Icon(Icons.auto_mode_rounded, size: 15),
                    label: Text('Auto'),
                  ),
                  ButtonSegment(
                    value: ControlMode.constant,
                    icon: Icon(Icons.speed_rounded, size: 15),
                    label: Text('Constant'),
                  ),
                  ButtonSegment(
                    value: ControlMode.sensor,
                    icon: Icon(Icons.thermostat_rounded, size: 15),
                    label: Text('Sensor'),
                  ),
                ],
                selected: {setting.mode},
                showSelectedIcon: false,
                expandedInsets: EdgeInsets.zero,
                onSelectionChanged: (selection) =>
                    controller.setMode(index, selection.first),
              ),
              const SizedBox(height: 12),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  child: switch (setting.mode) {
                    ControlMode.automatic => _AutomaticControls(
                      key: const ValueKey('auto'),
                      fan: fan,
                    ),
                    ControlMode.constant => _ConstantControls(
                      key: const ValueKey('constant'),
                      controller: controller,
                      index: index,
                      setting: setting,
                      minRpm: lo,
                      maxRpm: hi,
                    ),
                    ControlMode.sensor => _SensorControls(
                      key: const ValueKey('sensor'),
                      controller: controller,
                      index: index,
                      setting: setting,
                      fan: fan,
                    ),
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AutomaticControls extends StatelessWidget {
  const _AutomaticControls({super.key, required this.fan});

  final FanReading fan;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.green.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.green.withValues(alpha: 0.14)),
      ),
      child: Row(
        children: [
          const Icon(Icons.shield_outlined, color: AppColors.green, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Firmware controls ${fan.name}.',
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.muted,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConstantControls extends StatelessWidget {
  const _ConstantControls({
    super.key,
    required this.controller,
    required this.index,
    required this.setting,
    required this.minRpm,
    required this.maxRpm,
  });

  final MonitorController controller;
  final int index;
  final FanSetting setting;
  final double minRpm;
  final double maxRpm;

  @override
  Widget build(BuildContext context) {
    final divisions = math.max(1, ((maxRpm - minRpm) / 50).round());
    final mid = (minRpm + maxRpm) / 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Target speed',
              style: TextStyle(fontSize: 11.5, color: AppColors.muted),
            ),
            const Spacer(),
            _ValueChip('${setting.rpm.round()} RPM', AppColors.accent),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(trackHeight: 5),
          child: Slider(
            value: setting.rpm.clamp(minRpm, maxRpm).toDouble(),
            min: minRpm,
            max: maxRpm,
            divisions: divisions,
            label: '${setting.rpm.round()} RPM',
            onChanged: (v) => controller.setRpm(index, v),
          ),
        ),
        Row(
          children: [
            _PresetChip(
              label: 'Min',
              onTap: () => controller.setRpm(index, minRpm),
            ),
            const SizedBox(width: 6),
            _PresetChip(
              label: 'Mid',
              onTap: () => controller.setRpm(index, mid),
            ),
            const SizedBox(width: 6),
            _PresetChip(
              label: 'Max',
              onTap: () => controller.setRpm(index, maxRpm),
            ),
            const Spacer(),
            Text(
              '${minRpm.round()}–${maxRpm.round()}',
              style: const TextStyle(fontSize: 10, color: AppColors.muted),
            ),
          ],
        ),
      ],
    );
  }
}

class _SensorControls extends StatelessWidget {
  const _SensorControls({
    super.key,
    required this.controller,
    required this.index,
    required this.setting,
    required this.fan,
  });

  final MonitorController controller;
  final int index;
  final FanSetting setting;
  final FanReading fan;

  @override
  Widget build(BuildContext context) {
    final temps = controller.snapshot.temps;
    final hasSensor = temps.any((t) => t.key == setting.sensor);
    final current = controller.tempValue(setting.sensor);
    final lo = fan.minRpm > 0 ? fan.minRpm : 800.0;
    final hi = fan.maxRpm > lo ? fan.maxRpm : lo + 1;
    final target = sensorTarget(
      current,
      setting.startTemp,
      setting.maxTemp,
      lo,
      hi,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: hasSensor ? setting.sensor : null,
              hint: const Text(
                'Select sensor',
                style: TextStyle(fontSize: 11.5, color: AppColors.muted),
              ),
              isExpanded: true,
              dropdownColor: AppColors.card2,
              borderRadius: BorderRadius.circular(10),
              icon: const Icon(Icons.expand_more_rounded, size: 18),
              style: const TextStyle(fontSize: 11.5, color: AppColors.text),
              items: [
                for (final t in temps)
                  DropdownMenuItem(
                    value: t.key,
                    child: Text(
                      '${t.label}${t.value == null ? '' : '  ${t.value!.toStringAsFixed(0)}°C'}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null) controller.setSensor(index, value);
              },
            ),
          ),
        ),
        const SizedBox(height: 6),
        _SliderRow(
          label: 'Start',
          value: setting.startTemp,
          min: 30,
          max: math.max(31, setting.maxTemp - 1),
          suffix: ' °C',
          onChanged: (v) => controller.setTemperatures(index, start: v),
        ),
        _SliderRow(
          label: 'Full speed',
          value: setting.maxTemp,
          min: setting.startTemp + 1,
          max: 105,
          suffix: ' °C',
          onChanged: (v) => controller.setTemperatures(index, max: v),
        ),
        const SizedBox(height: 6),
        FanCurve(
          start: setting.startTemp,
          max: setting.maxTemp,
          minRpm: lo,
          maxRpm: hi,
          currentTemp: current,
          currentRpm: fan.actual.isFinite ? fan.actual : null,
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                current == null
                    ? '${setting.sensor} unavailable · max speed requested'
                    : '${setting.sensor} ${current.toStringAsFixed(1)}°C  →  ~${target.round()} RPM',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  color: current == null ? AppColors.amber : AppColors.muted,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.suffix,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final String suffix;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final hi = max > min ? max : min + 1;
    final v = value.clamp(min, hi).toDouble();
    return Column(
      children: [
        Row(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: AppColors.muted),
            ),
            const Spacer(),
            Text(
              '${v.round()}$suffix',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        SizedBox(
          height: 30,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(trackHeight: 4),
            child: Slider(value: v, min: min, max: hi, onChanged: onChanged),
          ),
        ),
      ],
    );
  }
}

class _SensorsPanel extends StatelessWidget {
  const _SensorsPanel({required this.controller});

  final MonitorController controller;

  @override
  Widget build(BuildContext context) {
    final temps = controller.snapshot.temps;
    final setting = controller.fanSetting(controller.selectedFan);

    TempReading? hottest;
    for (final t in temps) {
      final v = t.value;
      if (v == null || !v.isFinite) continue;
      if (hottest == null || v > hottest.value!) hottest = t;
    }

    // Stable order so each sensor keeps a permanent slot and graphs never move.
    final ordered = [...temps]..sort((a, b) => a.key.compareTo(b.key));

    void follow(TempReading t) {
      controller.setSensor(controller.selectedFan, t.key);
      controller.setMode(controller.selectedFan, ControlMode.sensor);
    }

    bool following(TempReading t) =>
        setting?.mode == ControlMode.sensor && setting?.sensor == t.key;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(
              Icons.thermostat_rounded,
              size: 17,
              color: AppColors.muted,
            ),
            const Text(
              'Temperature sensors',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            _Chip('${temps.length}'),
            const Text(
              'click a card to follow it · right-click for history',
              style: TextStyle(fontSize: 10.5, color: AppColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (temps.isEmpty)
          const GlassCard(
            child: SizedBox(
              height: 120,
              child: Center(
                child: Text(
                  'No temperature sensors available.',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth > 780
                  ? 3
                  : constraints.maxWidth > 420
                  ? 2
                  : 1;
              const gap = 12.0;
              final width =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final t in ordered)
                    SizedBox(
                      width: width,
                      height: _sensorSlotHeight,
                      child: Tooltip(
                        message:
                            '${sensorHint(t.key)}\n\nClick to follow ${t.label} · right-click for history',
                        child: GestureDetector(
                          onSecondaryTapUp: (details) => _showSensorMenu(
                            context,
                            details.globalPosition,
                            t,
                            controller,
                            following(t),
                          ),
                          child: SensorCard(
                            reading: t,
                            history: controller.history[t.key] ?? const [],
                            hero: false,
                            badge: t.key == hottest?.key ? 'HOTTEST' : null,
                            selected: following(t),
                            sampleSeconds: controller.sampleSeconds,
                            onTap: () => follow(t),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

/// Fixed height for every sensor slot so sparkline graphs never resize or move.
const double _sensorSlotHeight = 150;

/// Compact session-wide statistics strip above the system monitor.
class _SessionPanel extends StatelessWidget {
  const _SessionPanel({required this.controller});

  final MonitorController controller;

  @override
  Widget build(BuildContext context) {
    final snapshot = controller.snapshot;
    final peak = controller.peakTemperature;
    final fanIndex = controller.selectedFan
        .clamp(0, math.max(0, snapshot.fans.length - 1))
        .toInt();
    final fan = snapshot.fans.isEmpty ? null : snapshot.fans[fanIndex];
    final fanStats = fan == null
        ? null
        : SeriesStats.of(
            controller.fanRpmHistory[fan.index] ?? const [],
            window: 600,
            sampleSeconds: controller.sampleSeconds,
          );
    final cpuStats = SeriesStats.of(
      controller.cpuLoadHistory,
      window: 600,
      sampleSeconds: controller.sampleSeconds,
    );
    final memStats = SeriesStats.of(
      controller.memHistory,
      window: 600,
      sampleSeconds: controller.sampleSeconds,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(
              Icons.insights_rounded,
              size: 17,
              color: AppColors.muted,
            ),
            const Text(
              'Session statistics',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            _Chip('last ${formatSpanSeconds(controller.retainedSeconds)}'),
            TextButton.icon(
              onPressed: () => showSessionStatsDialog(context, controller),
              icon: const Icon(Icons.open_in_new_rounded, size: 13),
              label: const Text('Details'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.accent,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                textStyle: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          radius: 16,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _SessionStat(
                  icon: Icons.local_fire_department_rounded,
                  label: 'PEAK TEMP',
                  value: peak?.value?.toStringAsFixed(1) ?? '—',
                  unit: '°C',
                  caption: peak?.label ?? 'no sensors',
                  color: tempColor(peak?.value),
                ),
              ),
              const _StatDivider(),
              Expanded(
                child: _SessionStat(
                  icon: Icons.air_rounded,
                  label: 'AVG FAN',
                  value: fanStats == null ? '—' : fanStats.avg.round().toString(),
                  unit: 'RPM',
                  caption: fan == null
                      ? 'no fan'
                      : '${fan.name} · ${formatSpanSeconds(fanStats?.spanSeconds ?? 0)}',
                  color: AppColors.accent,
                ),
              ),
              const _StatDivider(),
              Expanded(
                child: _SessionStat(
                  icon: Icons.memory_rounded,
                  label: 'AVG CPU',
                  value: cpuStats == null ? '—' : cpuStats.avg.round().toString(),
                  unit: '%',
                  caption: cpuStats == null
                      ? 'no samples'
                      : 'load · ${formatSpanSeconds(cpuStats.spanSeconds)}',
                  color: AppColors.cyan,
                ),
              ),
              const _StatDivider(),
              Expanded(
                child: _SessionStat(
                  icon: Icons.developer_board_rounded,
                  label: 'MEMORY',
                  value: memStats == null ? '—' : memStats.avg.round().toString(),
                  unit: '%',
                  caption: memStats == null
                      ? 'no samples'
                      : 'used · ${formatSpanSeconds(memStats.spanSeconds)}',
                  color: AppColors.green,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SessionStat extends StatelessWidget {
  const _SessionStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.caption,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final String caption;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 8,
                  letterSpacing: 0.9,
                  fontWeight: FontWeight.w800,
                  color: AppColors.muted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: TextStyle(
                    fontSize: 18,
                    height: 1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: color,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                TextSpan(
                  text: ' $unit',
                  style: const TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          caption,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 8.5, color: AppColors.muted),
        ),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 40,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: AppColors.border.withValues(alpha: 0.7),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.accent,
    required this.caption,
  });

  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final Color accent;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      radius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: accent),
              const SizedBox(width: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 8.5,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w800,
                  color: AppColors.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      fontSize: 21,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: accent,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  TextSpan(
                    text: ' $unit',
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 9.5, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.controller, required this.version});

  final MonitorController controller;
  final String version;

  @override
  Widget build(BuildContext context) {
    final savedAt = controller.savedAt;
    return Row(
      children: [
        const Icon(Icons.memory_rounded, size: 12, color: AppColors.muted),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            'SMC ${controller.snapshot.modeStyle ?? 'connected'} · '
            'up ${formatUptimeShort(controller.uptime)} · '
            '${formatSampleCount(controller.retainedSamples)} samples',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, color: AppColors.muted),
          ),
        ),
        if (controller.applying)
          const Text(
            'Applying…',
            style: TextStyle(fontSize: 10, color: AppColors.muted),
          )
        else if (savedAt != null)
          Text(
            'Saved ${_clock(savedAt)}',
            style: const TextStyle(fontSize: 10, color: AppColors.muted),
          ),
        const SizedBox(width: 10),
        Text(
          'v$version',
          style: const TextStyle(fontSize: 10, color: AppColors.muted),
        ),
      ],
    );
  }

  static String _clock(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}:'
      '${t.second.toString().padLeft(2, '0')}';
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.controller, required this.version});

  final MonitorController controller;
  final String version;

  @override
  Widget build(BuildContext context) {
    final snap = controller.snapshot;
    final error = snap.error ?? 'The SMC device could not be opened.';
    final hint = snap.hint;

    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 660),
          child: GlassCard(
            padding: const EdgeInsets.all(26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.red.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: AppColors.red.withValues(alpha: 0.25),
                        ),
                      ),
                      child: const Icon(
                        Icons.cloud_off_rounded,
                        color: AppColors.red,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Cannot talk to the SMC',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'The fan and temperature hardware is not reachable.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusPill(ok: false, hasError: true, label: 'offline'),
                  ],
                ),
                const SizedBox(height: 18),
                _InfoLine(icon: Icons.error_outline_rounded, text: error),
                if (hint != null && hint.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _InfoLine(
                    icon: Icons.lightbulb_outline_rounded,
                    text: hint,
                    color: AppColors.amber,
                  ),
                ],
                const SizedBox(height: 16),
                const _Bullet(
                  'Quit Macs Fan Control from its tray icon — it opens '
                  '\\\\.\\APPLESMC exclusively.',
                ),
                const _Bullet(
                  'If the AppleSMC driver service is stopped, restart this '
                  'app as administrator.',
                ),
                const _Bullet(
                  'The signed applesmc.sys driver is installed by Macs Fan '
                  'Control and remains after it is closed.',
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    FilledButton.icon(
                      onPressed: controller.reconnect,
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('Retry connection'),
                    ),
                    const SizedBox(width: 10),
                    TextButton.icon(
                      onPressed: _openLogFolder,
                      icon: const Icon(Icons.folder_open_rounded, size: 16),
                      label: const Text('Open log folder'),
                    ),
                    const Spacer(),
                    Text(
                      'v$version',
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openLogFolder() {
    final appData = Platform.environment['APPDATA'];
    if (appData == null) return;
    final dir = Directory('$appData\\MacndowsFan');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    Process.run('explorer.exe', [dir.path]);
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.text,
    this.color = AppColors.red,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: SelectableText(
            text,
            style: TextStyle(
              fontSize: 12,
              color: color == AppColors.red ? AppColors.text : color,
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: CircleAvatar(radius: 2, backgroundColor: AppColors.muted),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.muted,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: const BoxDecoration(
            color: AppColors.accent,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          text,
          style: const TextStyle(
            fontSize: 9.5,
            letterSpacing: 1.8,
            color: AppColors.muted,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 9.5, color: AppColors.muted),
      ),
    );
  }
}

class _RpmTrend extends StatelessWidget {
  const _RpmTrend({
    required this.history,
    required this.target,
    required this.minRpm,
    required this.maxRpm,
    required this.sampleSeconds,
  });

  final List<double> history;
  final double? target;
  final double minRpm;
  final double maxRpm;
  final double sampleSeconds;

  @override
  Widget build(BuildContext context) {
    final stats = SeriesStats.of(
      history,
      window: 600,
      sampleSeconds: sampleSeconds,
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'RPM TREND',
                style: TextStyle(
                  fontSize: 8.5,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w800,
                  color: AppColors.muted,
                ),
              ),
              const Spacer(),
              if (stats != null)
                Text(
                  'avg ${stats.avg.round()} · max ${stats.max.round()}',
                  style: const TextStyle(
                    fontSize: 8.5,
                    color: AppColors.muted,
                  ),
                ),
              if (stats != null && target != null) const SizedBox(width: 6),
              if (target != null)
                Text(
                  'target ${target!.round()}',
                  style: const TextStyle(
                    fontSize: 8.5,
                    color: AppColors.accent2,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 52,
            width: double.infinity,
            child: CustomPaint(
              painter: _RpmTrendPainter(
                history: history,
                target: target,
                minRpm: minRpm,
                maxRpm: maxRpm,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RpmTrendPainter extends CustomPainter {
  _RpmTrendPainter({
    required this.history,
    required this.target,
    required this.minRpm,
    required this.maxRpm,
  });

  final List<double> history;
  final double? target;
  final double minRpm;
  final double maxRpm;

  @override
  void paint(Canvas canvas, Size size) {
    final lo = minRpm > 0 ? minRpm : 0.0;
    var hi = maxRpm > lo ? maxRpm : lo + 1000;
    if (history.isNotEmpty) {
      final hMax = history.reduce(math.max);
      if (hMax > hi) hi = hMax;
    }
    if (target != null && target! > hi) hi = target!;
    hi += (hi - lo) * 0.05;
    if (hi - lo < 1) hi = lo + 1;

    double yFor(double v) =>
        size.height - ((v - lo) / (hi - lo)).clamp(0.0, 1.0) * size.height;

    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = size.height * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    if (target != null && target!.isFinite) {
      final ty = yFor(target!);
      final dash = Paint()
        ..color = AppColors.accent2.withValues(alpha: 0.35)
        ..strokeWidth = 1;
      var x = 0.0;
      while (x < size.width) {
        canvas.drawLine(
          Offset(x, ty),
          Offset(math.min(x + 5, size.width), ty),
          dash,
        );
        x += 9;
      }
    }

    if (history.length < 2) {
      return;
    }

    final points = <Offset>[
      for (var i = 0; i < history.length; i++)
        Offset(
          size.width * i / (history.length - 1),
          yFor(history[i].clamp(lo, hi)),
        ),
    ];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final p = points[i - 1];
      final c = points[i];
      final m = Offset((p.dx + c.dx) / 2, (p.dy + c.dy) / 2);
      path.quadraticBezierTo(p.dx, p.dy, m.dx, m.dy);
    }
    path.lineTo(points.last.dx, points.last.dy);

    final fill = Path.from(path)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.accent.withValues(alpha: 0.22),
            AppColors.accent.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = AppColors.accent.withValues(alpha: 0.95),
    );
    canvas.drawCircle(points.last, 3.2, Paint()..color = Colors.white);
    canvas.drawCircle(points.last, 1.8, Paint()..color = AppColors.accent);
  }

  @override
  bool shouldRepaint(covariant _RpmTrendPainter old) => true;
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9.5,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

/// Host system monitoring (CPU load, CPU clock, memory) with its own graphs.
class _SystemPanel extends StatelessWidget {
  const _SystemPanel({required this.controller});

  final MonitorController controller;

  @override
  Widget build(BuildContext context) {
    final m = controller.sysMetrics;
    final hasCpu = m.cpuCount > 0;
    final hasClock = m.cpuMhz > 0;
    final hasMem = m.memTotalMb > 0;
    final cards = <_MetricCard>[
      _MetricCard(
        label: 'CPU LOAD',
        value: hasCpu ? '${m.cpuLoad.toStringAsFixed(0)}%' : '—',
        caption: hasCpu ? '${m.cpuCount} logical cores' : 'unavailable',
        subtitle: 'Host CPU load across all logical cores',
        history: controller.cpuLoadHistory,
        color: AppColors.cyan,
        unit: '%',
        title: 'CPU load',
        sampleSeconds: controller.sampleSeconds,
        controller: controller,
      ),
      _MetricCard(
        label: 'CPU CLOCK',
        value: hasClock ? m.cpuMhz.toStringAsFixed(0) : '—',
        caption: hasClock ? 'MHz current' : 'unavailable',
        subtitle: 'Current CPU frequency measured through PDH',
        history: controller.cpuMhzHistory,
        color: AppColors.accent2,
        unit: 'MHz',
        title: 'CPU clock speed',
        sampleSeconds: controller.sampleSeconds,
        controller: controller,
      ),
      _MetricCard(
        label: 'MEMORY',
        value: hasMem ? m.memUsedMb.toStringAsFixed(0) : '—',
        caption: hasMem
            ? 'of ${(m.memTotalMb / 1024).toStringAsFixed(1)} GB (${m.memPercent.toStringAsFixed(0)}%)'
            : 'unavailable',
        subtitle: 'Physical memory currently in use',
        history: controller.memHistory,
        color: AppColors.green,
        unit: '%',
        title: 'Memory usage',
        sampleSeconds: controller.sampleSeconds,
        controller: controller,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(Icons.memory_rounded, size: 17, color: AppColors.muted),
            const Text(
              'System monitor',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            _Chip(hasCpu ? 'live' : 'n/a'),
            const Text(
              'right-click a graph for full history',
              style: TextStyle(fontSize: 10.5, color: AppColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth > 780
                ? 3
                : constraints.maxWidth > 420
                ? 2
                : 1;
            const gap = 12.0;
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final card in cards)
                  SizedBox(
                    width: width,
                    height: _metricSlotHeight,
                    child: card,
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

const double _metricSlotHeight = 150;

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.caption,
    required this.subtitle,
    required this.history,
    required this.color,
    required this.unit,
    required this.title,
    required this.sampleSeconds,
    required this.controller,
  });

  final String label;
  final String value;
  final String caption;
  final String subtitle;
  final List<double> history;
  final Color color;
  final String unit;
  final String title;
  final double sampleSeconds;
  final MonitorController controller;

  @override
  Widget build(BuildContext context) {
    final stats = SeriesStats.of(
      history,
      window: 600,
      sampleSeconds: sampleSeconds,
    );
    return Tooltip(
      message: 'Right-click for full history and session statistics',
      child: GestureDetector(
        onSecondaryTapUp: (details) => _showMetricMenu(
          context,
          details.globalPosition,
          this,
          controller,
        ),
        child: GlassCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          radius: 16,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(AppColors.card2, color, 0.10)!, AppColors.card],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 9.5,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w700,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: color,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 9.5, color: AppColors.muted),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ActivitySparkline(
                  history: history,
                  color: color,
                  height: 44,
                  showRange: true,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      stats == null
                          ? 'collecting samples…'
                          : 'min ${stats.min.toStringAsFixed(0)} · '
                                'avg ${stats.avg.toStringAsFixed(0)} · '
                                'max ${stats.max.toStringAsFixed(0)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 8.2,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                  if (stats != null)
                    Text(
                      formatSpanSeconds(stats.spanSeconds),
                      style: const TextStyle(
                        fontSize: 8,
                        color: AppColors.muted,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _showSensorMenu(
  BuildContext context,
  Offset position,
  TempReading reading,
  MonitorController controller,
  bool following,
) async {
  final selected = await showMenu<String>(
    context: context,
    position: RelativeRect.fromLTRB(
      position.dx,
      position.dy,
      position.dx,
      position.dy,
    ),
    items: [
      const PopupMenuItem(
        value: 'history',
        child: Text('View full temperature history'),
      ),
      if (!following)
        const PopupMenuItem(value: 'follow', child: Text('Follow this sensor')),
    ],
  );
  if (selected == 'history') {
    if (!context.mounted) return;
    await showHistoryDialog(
      context,
      title: '${reading.label} temperature',
      subtitle: '${reading.key} · SMC sensor',
      series: [
        HistorySeries(
          label: reading.label,
          data: controller.history[reading.key] ?? const [],
          color: tempColor(reading.value),
        ),
      ],
      unit: '°C',
      sampleSeconds: controller.sampleSeconds,
    );
  } else if (selected == 'follow') {
    controller.setSensor(controller.selectedFan, reading.key);
    controller.setMode(controller.selectedFan, ControlMode.sensor);
  }
}

Future<void> _showMetricMenu(
  BuildContext context,
  Offset position,
  _MetricCard card,
  MonitorController controller,
) async {
  final selected = await showMenu<String>(
    context: context,
    position: RelativeRect.fromLTRB(
      position.dx,
      position.dy,
      position.dx,
      position.dy,
    ),
    items: [
      PopupMenuItem(
        value: 'history',
        child: Text('View full ${card.title} history'),
      ),
      const PopupMenuItem(
        value: 'stats',
        child: Text('Open session statistics'),
      ),
    ],
  );
  if (selected == 'history') {
    if (!context.mounted) return;
    await showHistoryDialog(
      context,
      title: card.title,
      subtitle: card.subtitle,
      series: [
        HistorySeries(
          label: card.title,
          data: card.history,
          color: card.color,
        ),
      ],
      unit: card.unit,
      sampleSeconds: controller.sampleSeconds,
    );
  } else if (selected == 'stats') {
    if (!context.mounted) return;
    await showSessionStatsDialog(context, controller);
  }
}

Future<void> _showFanMenu(
  BuildContext context,
  Offset position,
  FanReading fan,
  MonitorController controller,
) async {
  final selected = await showMenu<String>(
    context: context,
    position: RelativeRect.fromLTRB(
      position.dx,
      position.dy,
      position.dx,
      position.dy,
    ),
    items: [
      const PopupMenuItem(
        value: 'history',
        child: Text('View full fan history'),
      ),
      const PopupMenuItem(
        value: 'stats',
        child: Text('Open session statistics'),
      ),
    ],
  );
  if (selected == 'history') {
    if (!context.mounted) return;
    await showHistoryDialog(
      context,
      title: '${fan.name} fan speed',
      subtitle: 'Actual RPM compared with the commanded target',
      series: [
        HistorySeries(
          label: 'Target',
          data: controller.fanTargetHistory[fan.index] ?? const [],
          color: AppColors.accent2,
          dashed: true,
          fill: false,
        ),
        HistorySeries(
          label: 'Actual',
          data: controller.fanRpmHistory[fan.index] ?? const [],
          color: AppColors.accent,
        ),
      ],
      unit: 'RPM',
      sampleSeconds: controller.sampleSeconds,
    );
  } else if (selected == 'stats') {
    if (!context.mounted) return;
    await showSessionStatsDialog(context, controller);
  }
}

class _ValueChip extends StatelessWidget {
  const _ValueChip(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Text(
            label,
            style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
          ),
        ),
      ),
    );
  }
}

class _ProfileChip extends StatelessWidget {
  const _ProfileChip({
    required this.label,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String tooltip;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final available = onTap != null;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.accent.withValues(alpha: 0.14)
                  : Colors.white.withValues(alpha: 0.035),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: selected
                    ? AppColors.accent.withValues(alpha: 0.55)
                    : AppColors.border,
              ),
            ),
            child: Text(
              available ? label : '$label (unavailable)',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? AppColors.accent : AppColors.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
