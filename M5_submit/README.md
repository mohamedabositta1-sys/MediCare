MediCare - M5: Statistics & Reports

Flutter client + PHP API + SQL for the statistics and reports module.

Folders:
  db/   - statistics.sql (dose_logs, report_snapshots)
  api/  - statistics_api.php (adherence, monthly reports, per-medicine stats)
  lib/  - Flutter screens, models, API client, charts

Run: copy api/statistics_api.php into htdocs, import db/statistics.sql into the medicare database,
then flutter run -d chrome from this folder.
