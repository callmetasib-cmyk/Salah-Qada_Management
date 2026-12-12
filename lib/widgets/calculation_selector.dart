import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/material.dart';

import '../prayer/prayer_schedule.dart';

class CalculationSelector extends StatelessWidget {
  const CalculationSelector({
    super.key,
    required this.selectedCity,
    required this.settingsMode,
    required this.selectedCalculationMethod,
    required this.selectedMadhab,
    required this.automaticProfile,
    required this.onSettingsModeChanged,
    required this.onCalculationMethodChanged,
    required this.onMadhabChanged,
  });

  final PrayerCity selectedCity;
  final PrayerSettingsMode settingsMode;
  final PrayerCalculationMethod selectedCalculationMethod;
  final Madhab selectedMadhab;
  final PrayerCalculationProfile automaticProfile;
  final ValueChanged<PrayerSettingsMode> onSettingsModeChanged;
  final ValueChanged<PrayerCalculationMethod> onCalculationMethodChanged;
  final ValueChanged<Madhab> onMadhabChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Card(
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            leading: const Icon(Icons.tune_outlined),
            title: const Text(
              'Calculation mode',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              settingsMode == PrayerSettingsMode.automatic
                  ? 'Automatic for ${selectedCity.name}'
                  : 'Manual override',
            ),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<PrayerSettingsMode>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  segments: const [
                    ButtonSegment(
                      value: PrayerSettingsMode.automatic,
                      label: Text('Automatic', style: TextStyle(fontSize: 12)),
                    ),
                    ButtonSegment(
                      value: PrayerSettingsMode.manual,
                      label: Text('Manual', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                  selected: {settingsMode},
                  onSelectionChanged: (selection) =>
                      onSettingsModeChanged(selection.first),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  settingsMode == PrayerSettingsMode.automatic
                      ? 'Suggested for ${selectedCity.name}: '
                            '${automaticProfile.method.name}, '
                            '${_madhabLabel(automaticProfile.madhab)} Asr.'
                      : 'Select a calculation method and Asr juristic school below.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            leading: const Icon(Icons.calculate_outlined),
            title: const Text(
              'Calculation method',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(selectedCalculationMethod.name),
            children: [
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: calculationMethods.length,
                separatorBuilder: (context, index) =>
                    const Divider(height: 1, indent: 16, endIndent: 16),
                itemBuilder: (context, index) {
                  final method = calculationMethods[index];
                  final isSelected =
                      method.name == selectedCalculationMethod.name;
                  return ListTile(
                    dense: true,
                    title: Text(
                      method.name,
                      style: TextStyle(
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: isSelected
                            ? Theme.of(context).colorScheme.primary
                            : null,
                      ),
                    ),
                    trailing: isSelected
                        ? Icon(
                            Icons.check_circle,
                            color: Theme.of(context).colorScheme.primary,
                            size: 20,
                          )
                        : null,
                    onTap: () => onCalculationMethodChanged(method),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            leading: const Icon(Icons.auto_stories_outlined),
            title: const Text(
              'Asr juristic method',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(_madhabLabel(selectedMadhab)),
            children: [
              ListTile(
                dense: true,
                title: Text(
                  'Standard (Shafi, Maliki, Hanbali)',
                  style: TextStyle(
                    fontWeight: selectedMadhab == Madhab.shafi
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: selectedMadhab == Madhab.shafi
                        ? Theme.of(context).colorScheme.primary
                        : null,
                  ),
                ),
                trailing: selectedMadhab == Madhab.shafi
                    ? Icon(
                        Icons.check_circle,
                        color: Theme.of(context).colorScheme.primary,
                        size: 20,
                      )
                    : null,
                onTap: () => onMadhabChanged(Madhab.shafi),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                dense: true,
                title: Text(
                  'Hanafi',
                  style: TextStyle(
                    fontWeight: selectedMadhab == Madhab.hanafi
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: selectedMadhab == Madhab.hanafi
                        ? Theme.of(context).colorScheme.primary
                        : null,
                  ),
                ),
                trailing: selectedMadhab == Madhab.hanafi
                    ? Icon(
                        Icons.check_circle,
                        color: Theme.of(context).colorScheme.primary,
                        size: 20,
                      )
                    : null,
                onTap: () => onMadhabChanged(Madhab.hanafi),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String _madhabLabel(Madhab madhab) =>
    madhab == Madhab.hanafi ? 'Hanafi' : 'Standard';
