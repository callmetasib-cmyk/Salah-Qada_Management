import 'package:flutter/material.dart';

import '../prayer/location_service.dart';
import '../prayer/prayer_schedule.dart';

class CitySelector extends StatefulWidget {
  const CitySelector({
    super.key,
    required this.selectedCity,
    required this.onCityChanged,
  });

  final PrayerCity selectedCity;
  final ValueChanged<PrayerCity> onCityChanged;

  @override
  State<CitySelector> createState() => _CitySelectorState();
}

class _CitySelectorState extends State<CitySelector> {
  bool _isDetecting = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedCity = widget.selectedCity;

    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Icon(
          selectedCity.isGps
              ? Icons.my_location_rounded
              : Icons.location_city_outlined,
          color: selectedCity.isGps ? theme.colorScheme.primary : null,
        ),
        title: const Text(
          'City / Location',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          selectedCity.isGps ? '${selectedCity.name} (GPS)' : selectedCity.name,
        ),
        children: [
          ListTile(
            dense: true,
            leading: Icon(
              Icons.my_location_rounded,
              color: theme.colorScheme.primary,
              size: 20,
            ),
            title: Text(
              selectedCity.isGps
                  ? 'Refresh current GPS location'
                  : 'Use current location (GPS)',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.primary,
              ),
            ),
            subtitle: Text(
              selectedCity.isGps
                  ? 'Active: ${selectedCity.name} (${selectedCity.coordinates.latitude.toStringAsFixed(2)}, ${selectedCity.coordinates.longitude.toStringAsFixed(2)})'
                  : 'Automatically detect an approximate location',
              style: const TextStyle(fontSize: 11),
            ),
            trailing: _isDetecting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    selectedCity.isGps
                        ? Icons.refresh_rounded
                        : Icons.gps_fixed_rounded,
                    color: theme.colorScheme.primary,
                    size: 20,
                  ),
            onTap: _isDetecting ? null : () => _detectAndApplyGps(context),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: starterCities.length,
            separatorBuilder: (context, index) =>
                const Divider(height: 1, indent: 16, endIndent: 16),
            itemBuilder: (context, index) {
              final city = starterCities[index];
              final isSelected =
                  !selectedCity.isGps && city.name == selectedCity.name;
              return ListTile(
                dense: true,
                title: Text(
                  city.name,
                  style: TextStyle(
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: isSelected ? theme.colorScheme.primary : null,
                  ),
                ),
                subtitle: Text(
                  city.timeZone,
                  style: const TextStyle(fontSize: 11),
                ),
                trailing: isSelected
                    ? Icon(
                        Icons.check_circle,
                        color: theme.colorScheme.primary,
                        size: 20,
                      )
                    : null,
                onTap: isSelected
                    ? null
                    : () => _confirmCitySwitch(context, city),
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _detectAndApplyGps(BuildContext context) async {
    setState(() => _isDetecting = true);
    final result = await LocationService.detectCurrentCity();
    if (!mounted || !context.mounted) return;
    setState(() => _isDetecting = false);

    final detected = result.city;
    if (detected != null) {
      final confirmationAccuracy = result.confirmationAccuracyMeters;
      if (confirmationAccuracy != null) {
        final confirmed = await confirmApproximateGpsLocation(
          context,
          detected,
          confirmationAccuracy,
        );
        if (!mounted || !context.mounted || !confirmed) return;
      }

      widget.onCityChanged(detected);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Location updated to ${detected.name} (GPS)'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    if (!context.mounted) return;
    final failure = result.failure;
    final needsSettings =
        failure == LocationFailureReason.servicesDisabled ||
        failure == LocationFailureReason.permissionDeniedForever;

    if (needsSettings) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Location Access Needed'),
          content: Text(locationErrorMessage(failure)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                if (failure == LocationFailureReason.servicesDisabled) {
                  await LocationService.openLocationSettings();
                } else {
                  await LocationService.openAppSettings();
                }
              },
              child: const Text('Open Settings'),
            ),
          ],
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(locationErrorMessage(failure)),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmCitySwitch(
    BuildContext context,
    PrayerCity newCity,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Switch city to ${newCity.name}?'),
        content: Text(
          'Changing your location will recalculate today\'s schedule for '
          '${newCity.name} (${newCity.timeZone}).\n\n'
          'Any earlier prayers that have already passed today in ${newCity.name} '
          'will be tracked based on your new local time.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Switch city'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      widget.onCityChanged(newCity);
    }
  }
}

String locationErrorMessage(LocationFailureReason? reason) => switch (reason) {
  LocationFailureReason.servicesDisabled => 'Location services are turned off. Please enable GPS in your device settings.',
  LocationFailureReason.permissionDenied => 'Location permission was denied. You can choose a city manually or try again.',
  LocationFailureReason.permissionDeniedForever => 'Location permission is permanently denied. Please enable it in app settings.',
  LocationFailureReason.timeZoneUnavailable => 'Could not determine the time zone for this location. Please choose a city manually.',
  LocationFailureReason.unavailable || null => 'Could not determine your GPS location right now. Please try again or pick a city.',
};

Future<bool> confirmApproximateGpsLocation(
  BuildContext context,
  PrayerCity city,
  double accuracyMeters,
) async {
  return await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Confirm approximate location'),
          content: Text(
            'Android reports this location is accurate to about '
            '${accuracyMeters.round()} m. The detected area is '
            '${city.name} (${city.countryCode}), time zone ${city.timeZone}. '
            'Prayer times will use these coordinates and time zone. '
            'Use this only if the area and time zone look right; otherwise '
            'choose a city manually.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Choose manually'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Use this location'),
            ),
          ],
        ),
      ) ??
      false;
}
