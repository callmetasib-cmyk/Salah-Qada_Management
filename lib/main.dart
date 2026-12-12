import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

import 'app.dart';
export 'app.dart';

void main() {
  tzdata.initializeTimeZones();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      ['Time zone boundary data'],
      'Time zone boundary data © OpenStreetMap contributors, available under the Open Database License (ODbL). '
      'Boundaries built by Timezone Boundary Builder '
      '(https://github.com/evansiroky/timezone-boundary-builder).\n'
      'Data license: https://opendatacommons.org/licenses/odbl/1-0/',
    );
  });
  runApp(const SalahQadaApp());
}
