<?php
/**
 * ============================================================
 * MediCare API - Module M5 (Statistics & Reports)
 * One file, no framework, no composer.
 * ============================================================
 * Save this file as:  C:\xampp\htdocs\MediCare\statistics_api.php
 * Then open:          http://localhost/MediCare/statistics_api.php?action=ping
 *
 * It is written in exactly the same style as the M6 api.php:
 * one action= router, PDO, and every answer is
 *   {"success": true|false, "message": "...", "data": ...}
 *
 * M5 READS the team tables (users, medicines, reminders) and
 * WRITES only its own two tables (dose_logs, report_snapshots),
 * plus medicines.last_taken_date so the M2 dashboard stays right.
 *
 * ------------------------------------------------------------
 * ACTIONS - one example URL each
 * ------------------------------------------------------------
 * ping                 GET    proves PHP can reach the database
 *   statistics_api.php?action=ping
 *
 * dose_log_sync        POST   fill dose_logs from medicines + reminders
 *                             for a date range (called by the app before
 *                             any statistics read, and by the seed script)
 *   statistics_api.php?action=dose_log_sync&user_id=1&from=2026-11-11&to=2026-12-11&_method=POST
 *
 * dose_log_mark        POST   M2 marks one dose taken / missed / skipped
 *   body: {"user_id":1,"medicine_id":3,"date":"2026-12-11","time":"08:00","status":"taken"}
 *
 * stats_overview       GET    the Statistics screen: adherence %, counts,
 *                             daily series, per-medicine breakdown
 *   statistics_api.php?action=stats_overview&user_id=1&from=2026-12-05&to=2026-12-11
 *   family member: add &viewer_id=2  (needs an active family_links row)
 *
 * stats_weekly         GET    the last N weeks, one row per week
 *   statistics_api.php?action=stats_weekly&user_id=1&weeks=4
 *
 * medicine_stats       GET    one medicine, its adherence and dose history
 *   statistics_api.php?action=medicine_stats&user_id=1&medicine_id=3&from=2026-11-11&to=2026-12-11
 *
 * report_monthly       GET    a full month report + ready-to-send text
 *   statistics_api.php?action=report_monthly&user_id=1&month=2026-12
 *
 * report_save          POST   store that report in report_snapshots
 *   statistics_api.php?action=report_save&user_id=1&month=2026-12&_method=POST
 *
 * reports_list         GET    saved reports of one user
 *   statistics_api.php?action=reports_list&user_id=1
 *
 * report_get           GET    one saved report, full payload
 *   statistics_api.php?action=report_get&user_id=1&report_id=4
 *
 * report_delete        DELETE delete a saved report
 *   statistics_api.php?action=report_delete&user_id=1&report_id=4&_method=DELETE
 *
 * HOW A DOSE GETS ITS STATUS
 *   1. dose_log_sync creates one row per scheduled dose (date x time in
 *      medicines.times_json) with status 'pending'.
 *   2. M2 (or the user) records the real answer through dose_log_mark:
 *      'taken', 'missed' or 'skipped'.
 *   3. Any 'pending' row whose date+time is already in the past is
 *      counted as 'missed'. A row that is still in the future stays
 *      'pending' and is left out of the percentage, so today never
 *      drags the number down before the dose is due.
 *
 * ADHERENCE % = taken / (taken + missed + skipped) * 100
 * ============================================================
 */

// ------------------------------------------------------------
// SETTINGS - same four lines as api.php
// ------------------------------------------------------------
define('DB_HOST', '127.0.0.1');
define('DB_NAME', 'medicare');
define('DB_USER', 'root');
define('DB_PASS', '');

// ------------------------------------------------------------
// Nothing below this line needs editing
// ------------------------------------------------------------

date_default_timezone_set('Africa/Cairo');

header('Content-Type: application/json; charset=utf-8');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(204);
    exit;
}

/** Send one answer and stop. */
function reply($success, $message, $data = null, $code = null)
{
    if ($code === null) {
        $code = $success ? 200 : 400;
    }
    http_response_code($code);
    echo json_encode(array(
        'success' => $success ? true : false,
        'message' => (string) $message,
        'data'    => $data,
    ), JSON_UNESCAPED_UNICODE);
    exit;
}

function json_body()
{
    $raw = file_get_contents('php://input');
    if ($raw === false || trim($raw) === '') {
        return array();
    }
    $data = json_decode($raw, true);
    return is_array($data) ? $data : array();
}

function raw_param($name, $body)
{
    if (isset($body[$name]) && $body[$name] !== '') {
        return $body[$name];
    }
    if (isset($_GET[$name]) && $_GET[$name] !== '') {
        return $_GET[$name];
    }
    return null;
}

function int_param($name, $body)
{
    $value = raw_param($name, $body);
    if ($value === null) {
        return null;
    }
    if (is_int($value)) {
        return $value > 0 ? $value : false;
    }
    if (is_string($value) && ctype_digit(trim($value))) {
        $value = (int) trim($value);
        return $value > 0 ? $value : false;
    }
    return false;
}

function str_param($name, $body)
{
    $value = raw_param($name, $body);
    if ($value === null) {
        return null;
    }
    if (!is_string($value)) {
        return false;
    }
    return trim($value);
}

/** yyyy-mm-dd, or null when missing, false when malformed. */
function date_param($name, $body)
{
    $value = str_param($name, $body);
    if ($value === null || $value === false) {
        return $value;
    }
    if (!preg_match('/^(\d{4})-(\d{2})-(\d{2})$/', $value, $m)) {
        return false;
    }
    if (!checkdate((int) $m[2], (int) $m[3], (int) $m[1])) {
        return false;
    }
    return $value;
}

/** One of the four dose statuses, or null when missing, false when wrong. */
function status_param($name, $body)
{
    $value = str_param($name, $body);
    if ($value === null || $value === false) {
        return $value;
    }
    $value = strtolower($value);
    return in_array($value, array('taken', 'missed', 'skipped', 'pending'), true) ? $value : false;
}

// ------------------------------------------------------------
// Small helpers shared by the actions
// ------------------------------------------------------------

/** "08:00", "8:00", "08:00:00" -> "08:00:00" ; anything else -> null */
function normalize_time($value)
{
    if (!is_string($value)) {
        return null;
    }
    if (!preg_match('/(\d{1,2}):(\d{2})/', $value, $m)) {
        return null;
    }
    $hour   = (int) $m[1];
    $minute = (int) $m[2];
    if ($hour > 23 || $minute > 59) {
        return null;
    }
    return sprintf('%02d:%02d:00', $hour, $minute);
}

/**
 * medicines.times_json may be ["08:00","20:00"], or
 * [{"time":"08:00"},{"time":"20:00"}], or {"08:00":true}.
 * All three shapes are accepted and returned sorted.
 */
function medicine_times($times_json)
{
    $times = json_decode((string) $times_json, true);
    if (!is_array($times)) {
        return array();
    }
    $clean = array();
    foreach ($times as $key => $value) {
        $candidate = null;
        if (is_string($value)) {
            $candidate = $value;
        } elseif (is_array($value)) {
            foreach (array('time', 'hour', 'at') as $field) {
                if (isset($value[$field]) && is_string($value[$field])) {
                    $candidate = $value[$field];
                    break;
                }
            }
        } elseif (is_string($key)) {
            $candidate = $key;
        }
        $time = normalize_time($candidate);
        if ($time !== null) {
            $clean[$time] = true;
        }
    }
    ksort($clean);
    return array_keys($clean);
}

/** Every yyyy-mm-dd between two dates, inclusive. */
function date_span($from, $to)
{
    $days = array();
    $start = new DateTime($from);
    $end   = new DateTime($to);
    while ($start <= $end) {
        $days[] = $start->format('Y-m-d');
        $start->modify('+1 day');
    }
    return $days;
}

/** Arabic weekday for a yyyy-mm-dd date. */
function arabic_weekday($date)
{
    $names = array(
        1 => 'الاثنين', 2 => 'الثلاثاء', 3 => 'الأربعاء', 4 => 'الخميس',
        5 => 'الجمعة', 6 => 'السبت', 7 => 'الأحد',
    );
    $number = (int) (new DateTime($date))->format('N');
    return $names[$number];
}

function arabic_month_label($from, $to)
{
    $months = array(
        1 => 'يناير', 2 => 'فبراير', 3 => 'مارس', 4 => 'أبريل', 5 => 'مايو', 6 => 'يونيو',
        7 => 'يوليو', 8 => 'أغسطس', 9 => 'سبتمبر', 10 => 'أكتوبر', 11 => 'نوفمبر', 12 => 'ديسمبر',
    );
    $start = new DateTime($from);
    $end   = new DateTime($to);
    $label = $months[(int) $start->format('n')] . ' ' . $start->format('Y');
    if ($start->format('Y-m') !== $end->format('Y-m')) {
        $label .= ' - ' . $months[(int) $end->format('n')] . ' ' . $end->format('Y');
    }
    return $label;
}

function percent($part, $whole)
{
    if ($whole <= 0) {
        return 0.0;
    }
    return round(100 * $part / $whole, 1);
}

/** The patient's medicines, reached through reminders (team schema). */
function patient_medicines($pdo, $user_id)
{
    $stmt = $pdo->prepare(
        'SELECT DISTINCT m.id, m.name, m.dosage, m.notes,
                m.start_date, m.end_date, m.times_json, m.last_taken_date
         FROM medicines m
         INNER JOIN reminders r ON r.medicine_id = m.id
         WHERE r.user_id = :user_id
         ORDER BY m.name'
    );
    $stmt->execute(array(':user_id' => $user_id));
    return $stmt->fetchAll();
}

function user_row($pdo, $user_id)
{
    $stmt = $pdo->prepare('SELECT id, full_name, email FROM users WHERE id = :id LIMIT 1');
    $stmt->execute(array(':id' => $user_id));
    return $stmt->fetch();
}

/**
 * A family member may read a patient's statistics only while an
 * active family_links row exists - the same rule as M6.
 */
function assert_can_view($pdo, $patient_id, $viewer_id)
{
    if ($viewer_id === null || $viewer_id === $patient_id) {
        return;
    }
    $stmt = $pdo->prepare(
        "SELECT id FROM family_links
         WHERE patient_id = :patient_id
           AND family_member_id = :viewer_id
           AND status = 'active'
         LIMIT 1"
    );
    $stmt->execute(array(':patient_id' => $patient_id, ':viewer_id' => $viewer_id));
    if (!$stmt->fetch()) {
        reply(false, 'You are not allowed to see this patient', null, 403);
    }
}

/**
 * Create the dose rows for a range, then age the unanswered ones.
 * Returns how many rows were created and how many were marked missed.
 */
function sync_doses($pdo, $user_id, $from, $to)
{
    $medicines = patient_medicines($pdo, $user_id);
    $days      = date_span($from, $to);
    $insert    = $pdo->prepare(
        "INSERT IGNORE INTO dose_logs
            (user_id, medicine_id, dose_date, dose_time, status, source)
         VALUES (:user_id, :medicine_id, :dose_date, :dose_time, 'pending', 'sync')"
    );

    $created = 0;
    foreach ($medicines as $medicine) {
        $times = medicine_times($medicine['times_json']);
        if (!$times) {
            continue;
        }
        foreach ($days as $day) {
            if (!empty($medicine['start_date']) && $day < $medicine['start_date']) {
                continue;
            }
            if (!empty($medicine['end_date']) && $day > $medicine['end_date']) {
                continue;
            }
            foreach ($times as $time) {
                $insert->execute(array(
                    ':user_id'     => $user_id,
                    ':medicine_id' => $medicine['id'],
                    ':dose_date'   => $day,
                    ':dose_time'   => $time,
                ));
                $created += $insert->rowCount();
            }
        }
    }

    // A scheduled dose that is in the past and still unanswered is missed.
    $age = $pdo->prepare(
        "UPDATE dose_logs
         SET status = 'missed'
         WHERE user_id = :user_id
           AND status = 'pending'
           AND dose_date BETWEEN :from_date AND :to_date
           AND TIMESTAMP(dose_date, dose_time) < NOW()"
    );
    $age->execute(array(
        ':user_id'   => $user_id,
        ':from_date' => $from,
        ':to_date'   => $to,
    ));

    return array('created' => $created, 'aged_to_missed' => $age->rowCount());
}

/** Counts for one range, with pending left out of the percentage. */
function range_totals($pdo, $user_id, $from, $to)
{
    $stmt = $pdo->prepare(
        "SELECT
            COUNT(*)                        AS total,
            COALESCE(SUM(status = 'taken'), 0)   AS taken,
            COALESCE(SUM(status = 'missed'), 0)  AS missed,
            COALESCE(SUM(status = 'skipped'), 0) AS skipped,
            COALESCE(SUM(status = 'pending'), 0) AS pending
         FROM dose_logs
         WHERE user_id = :user_id AND dose_date BETWEEN :from_date AND :to_date"
    );
    $stmt->execute(array(':user_id' => $user_id, ':from_date' => $from, ':to_date' => $to));
    $row = $stmt->fetch();

    $total   = (int) $row['total'];
    $taken   = (int) $row['taken'];
    $missed  = (int) $row['missed'];
    $skipped = (int) $row['skipped'];
    $pending = (int) $row['pending'];
    $due     = $taken + $missed + $skipped;

    return array(
        'total'         => $total,
        'taken'         => $taken,
        'missed'        => $missed,
        'skipped'       => $skipped,
        'pending'       => $pending,
        'due'           => $due,
        'adherence_pct' => percent($taken, $due),
    );
}

/** One row per day of the range, zero-filled so the chart has no gaps. */
function daily_series($pdo, $user_id, $from, $to)
{
    $stmt = $pdo->prepare(
        "SELECT
            dose_date,
            COUNT(*)                        AS total,
            COALESCE(SUM(status = 'taken'), 0)   AS taken,
            COALESCE(SUM(status = 'missed'), 0)  AS missed,
            COALESCE(SUM(status = 'skipped'), 0) AS skipped,
            COALESCE(SUM(status = 'pending'), 0) AS pending
         FROM dose_logs
         WHERE user_id = :user_id AND dose_date BETWEEN :from_date AND :to_date
         GROUP BY dose_date"
    );
    $stmt->execute(array(':user_id' => $user_id, ':from_date' => $from, ':to_date' => $to));

    $by_date = array();
    foreach ($stmt->fetchAll() as $row) {
        $by_date[$row['dose_date']] = $row;
    }

    $series = array();
    foreach (date_span($from, $to) as $day) {
        $row     = isset($by_date[$day]) ? $by_date[$day] : null;
        $total   = $row ? (int) $row['total'] : 0;
        $taken   = $row ? (int) $row['taken'] : 0;
        $missed  = $row ? (int) $row['missed'] : 0;
        $skipped = $row ? (int) $row['skipped'] : 0;
        $pending = $row ? (int) $row['pending'] : 0;
        $due     = $taken + $missed + $skipped;
        $series[] = array(
            'date'          => $day,
            'weekday'       => arabic_weekday($day),
            'day'           => (int) substr($day, 8, 2),
            'total'         => $total,
            'taken'         => $taken,
            'missed'        => $missed,
            'skipped'       => $skipped,
            'pending'       => $pending,
            'due'           => $due,
            'pct'           => percent($taken, $due),
        );
    }
    return $series;
}

/** Adherence per medicine for a range, worst first. */
function medicine_breakdown($pdo, $user_id, $from, $to)
{
    $stmt = $pdo->prepare(
        "SELECT
            m.id,
            m.name,
            m.dosage,
            COUNT(dl.id)                         AS total,
            COALESCE(SUM(dl.status = 'taken'), 0)   AS taken,
            COALESCE(SUM(dl.status = 'missed'), 0)  AS missed,
            COALESCE(SUM(dl.status = 'skipped'), 0) AS skipped,
            COALESCE(SUM(dl.status = 'pending'), 0) AS pending
         FROM dose_logs dl
         INNER JOIN medicines m ON m.id = dl.medicine_id
         WHERE dl.user_id = :user_id AND dl.dose_date BETWEEN :from_date AND :to_date
         GROUP BY m.id, m.name, m.dosage
         ORDER BY m.name"
    );
    $stmt->execute(array(':user_id' => $user_id, ':from_date' => $from, ':to_date' => $to));

    $list = array();
    foreach ($stmt->fetchAll() as $row) {
        $taken   = (int) $row['taken'];
        $missed  = (int) $row['missed'];
        $skipped = (int) $row['skipped'];
        $due     = $taken + $missed + $skipped;
        $list[] = array(
            'medicine_id'   => (int) $row['id'],
            'name'          => $row['name'],
            'dosage'        => $row['dosage'],
            'total'         => (int) $row['total'],
            'taken'         => $taken,
            'missed'        => $missed,
            'skipped'       => $skipped,
            'pending'       => (int) $row['pending'],
            'due'           => $due,
            'adherence_pct' => percent($taken, $due),
        );
    }
    return $list;
}

/** Consecutive days (ending today or yesterday) where every dose was taken. */
function streak_days($pdo, $user_id)
{
    $stmt = $pdo->prepare(
        "SELECT dose_date,
                SUM(status = 'taken')  AS taken,
                SUM(status <> 'pending') AS due
         FROM dose_logs
         WHERE user_id = :user_id
           AND dose_date >= DATE_SUB(CURDATE(), INTERVAL 120 DAY)
         GROUP BY dose_date
         ORDER BY dose_date DESC"
    );
    $stmt->execute(array(':user_id' => $user_id));

    $streak = 0;
    $today  = date('Y-m-d');
    $cursor = $today;
    $rows   = array();
    foreach ($stmt->fetchAll() as $row) {
        $rows[$row['dose_date']] = $row;
    }
    // today only counts when at least one dose was already taken
    if (!isset($rows[$today]) || (int) $rows[$today]['taken'] === 0) {
        $cursor = date('Y-m-d', strtotime('-1 day'));
    }
    while (isset($rows[$cursor])) {
        $row = $rows[$cursor];
        if ((int) $row['due'] === 0 || (int) $row['taken'] !== (int) $row['due']) {
            break;
        }
        $streak++;
        $cursor = date('Y-m-d', strtotime($cursor . ' -1 day'));
    }
    return $streak;
}

/** Everything the monthly report needs, plus the shareable Arabic text. */
function build_monthly_report($pdo, $user_id, $from, $to)
{
    $patient  = user_row($pdo, $user_id);
    if (!$patient) {
        reply(false, 'User not found', null, 404);
    }
    sync_doses($pdo, $user_id, $from, $to);

    $totals   = range_totals($pdo, $user_id, $from, $to);
    $series   = daily_series($pdo, $user_id, $from, $to);
    $by_med   = medicine_breakdown($pdo, $user_id, $from, $to);
    $label    = arabic_month_label($from, $to);

    $best = null;
    $worst = null;
    foreach ($by_med as $medicine) {
        if ($medicine['due'] === 0) {
            continue;
        }
        if ($best === null || $medicine['adherence_pct'] > $best['adherence_pct']) {
            $best = $medicine;
        }
        if ($worst === null || $medicine['adherence_pct'] < $worst['adherence_pct']) {
            $worst = $medicine;
        }
    }

    $summary = array_merge($totals, array(
        'best_medicine'  => $best,
        'worst_medicine' => $worst,
        'streak_days'    => streak_days($pdo, $user_id),
    ));

    $lines = array();
    $lines[] = 'تقرير الالتزام بالأدوية - MediCare';
    $lines[] = 'المريض: ' . $patient['full_name'];
    $lines[] = 'الفترة: ' . $label . ' (' . $from . ' إلى ' . $to . ')';
    $lines[] = '';
    $lines[] = 'نسبة الالتزام: ' . $totals['adherence_pct'] . '%';
    $lines[] = 'عدد الجرعات المسجلة: ' . $totals['total'];
    $lines[] = 'تم أخذها: ' . $totals['taken'];
    $lines[] = 'فائتة: ' . $totals['missed'];
    $lines[] = 'تم تخطيها: ' . $totals['skipped'];
    if ($totals['pending'] > 0) {
        $lines[] = 'لم يحن موعدها بعد: ' . $totals['pending'];
    }
    if ($best !== null) {
        $lines[] = '';
        $lines[] = 'أفضل دواء التزامًا: ' . $best['name'] . ' (' . $best['adherence_pct'] . '%)';
    }
    if ($worst !== null && $worst !== $best) {
        $lines[] = 'أقل دواء التزامًا: ' . $worst['name'] . ' (' . $worst['adherence_pct'] . '%)';
    }
    if ($by_med) {
        $lines[] = '';
        $lines[] = 'تفصيل كل دواء:';
        foreach ($by_med as $medicine) {
            $lines[] = '- ' . $medicine['name'] . ': '
                . $medicine['taken'] . ' من ' . $medicine['due']
                . ' (' . $medicine['adherence_pct'] . '%)';
        }
    }
    $lines[] = '';
    $lines[] = 'تم إنشاء التقرير من تطبيق MediCare في ' . date('Y-m-d H:i');

    return array(
        'patient' => array(
            'id'        => (int) $patient['id'],
            'full_name' => $patient['full_name'],
        ),
        'period' => array(
            'from'  => $from,
            'to'    => $to,
            'label' => $label,
        ),
        'summary'      => $summary,
        'series'       => $series,
        'by_medicine'  => $by_med,
        'generated_at' => date('Y-m-d H:i:s'),
        'text'         => implode("\n", $lines),
    );
}

// ------------------------------------------------------------
// Database connection
// ------------------------------------------------------------
try {
    $pdo = new PDO(
        'mysql:host=' . DB_HOST . ';dbname=' . DB_NAME . ';charset=utf8mb4',
        DB_USER,
        DB_PASS,
        array(
            PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES   => false,
        )
    );
} catch (PDOException $e) {
    reply(false, 'Database error: ' . $e->getMessage() . ' (is MySQL started in XAMPP, and is the database medicare imported?)', null, 500);
}

// ------------------------------------------------------------
// Which action, which method
// ------------------------------------------------------------
$method = strtoupper($_SERVER['REQUEST_METHOD']);
if (isset($_GET['_method'])) {
    $override = strtoupper(trim($_GET['_method']));
    if (in_array($override, array('GET', 'POST', 'PUT', 'DELETE'), true)) {
        $method = $override;
    }
}

$action = '';
$query_string = isset($_SERVER['QUERY_STRING']) ? $_SERVER['QUERY_STRING'] : '';
if (preg_match('/(?:^|&)action=([^&]*)/', $query_string, $match)) {
    $action = trim(urldecode($match[1]));
}

$body = json_body();

$allowed_methods = array(
    'ping'           => 'GET',
    'dose_log_sync'  => 'POST',
    'dose_log_mark'  => 'POST',
    'stats_overview' => 'GET',
    'stats_weekly'   => 'GET',
    'medicine_stats' => 'GET',
    'report_monthly' => 'GET',
    'report_save'    => 'POST',
    'reports_list'   => 'GET',
    'report_get'     => 'GET',
    'report_delete'  => 'DELETE',
);

if ($action === '') {
    reply(false, 'No action given. Add ?action=ping to the URL.', array('actions' => array_keys($allowed_methods)));
}
if (!isset($allowed_methods[$action])) {
    reply(false, 'Unknown action: ' . $action, array('actions' => array_keys($allowed_methods)), 404);
}
if ($allowed_methods[$action] !== $method) {
    reply(
        false,
        $action . ' must be called with ' . $allowed_methods[$action] . ', not ' . $method
            . '. From the browser add &_method=' . $allowed_methods[$action] . ' to the URL.',
        null,
        405
    );
}

// ------------------------------------------------------------
// Actions
// ------------------------------------------------------------
try {
    switch ($action) {

        // ========================================================
        case 'ping':
            $info = $pdo->query('SELECT DATABASE() AS db_name, VERSION() AS server_version')->fetch();

            $tables = array();
            foreach (array('users', 'medicines', 'reminders', 'dose_logs', 'report_snapshots') as $table) {
                try {
                    $tables[$table] = (int) $pdo->query('SELECT COUNT(*) FROM ' . $table)->fetchColumn();
                } catch (PDOException $e) {
                    $tables[$table] = 'missing - import statistics.sql';
                }
            }

            reply(true, 'Connected to the database', array(
                'database'       => $info['db_name'],
                'server_version' => $info['server_version'],
                'php_version'    => PHP_VERSION,
                'tables'         => $tables,
            ));
            break;

        // ========================================================
        case 'dose_log_sync':
            $user_id = int_param('user_id', $body);
            if ($user_id === null) {
                reply(false, 'user_id is required');
            }
            if ($user_id === false) {
                reply(false, 'user_id must be a positive number');
            }

            $from = date_param('from', $body);
            if ($from === null) {
                $from = date('Y-m-d', strtotime('-30 days'));
            }
            if ($from === false) {
                reply(false, 'from must be a date like 2026-12-01');
            }

            $to = date_param('to', $body);
            if ($to === null) {
                $to = date('Y-m-d');
            }
            if ($to === false) {
                reply(false, 'to must be a date like 2026-12-11');
            }
            if ($to < $from) {
                reply(false, 'to must be after from');
            }
            if (count(date_span($from, $to)) > 400) {
                reply(false, 'the range is too long, 400 days at most');
            }

            $result = sync_doses($pdo, $user_id, $from, $to);
            reply(true, 'Dose log synced', array(
                'from'            => $from,
                'to'              => $to,
                'created'         => $result['created'],
                'aged_to_missed'  => $result['aged_to_missed'],
            ));
            break;

        // ========================================================
        case 'dose_log_mark':
            // M2 uses this to record the real answer for one dose.
            $user_id = int_param('user_id', $body);
            if ($user_id === null) {
                reply(false, 'user_id is required');
            }
            if ($user_id === false) {
                reply(false, 'user_id must be a positive number');
            }

            $medicine_id = int_param('medicine_id', $body);
            if ($medicine_id === null) {
                reply(false, 'medicine_id is required');
            }
            if ($medicine_id === false) {
                reply(false, 'medicine_id must be a positive number');
            }

            $date = date_param('date', $body);
            if ($date === null) {
                $date = date('Y-m-d');
            }
            if ($date === false) {
                reply(false, 'date must be a date like 2026-12-11');
            }

            $time = normalize_time((string) raw_param('time', $body));
            if ($time === null) {
                reply(false, 'time is required, like 08:00');
            }

            $status = status_param('status', $body);
            if ($status === null) {
                reply(false, 'status is required: taken, missed or skipped');
            }
            if ($status === false) {
                reply(false, 'status must be taken, missed or skipped');
            }

            // the medicine has to belong to this user
            $stmt = $pdo->prepare(
                'SELECT m.id, m.name FROM medicines m
                 INNER JOIN reminders r ON r.medicine_id = m.id
                 WHERE m.id = :medicine_id AND r.user_id = :user_id LIMIT 1'
            );
            $stmt->execute(array(':medicine_id' => $medicine_id, ':user_id' => $user_id));
            $medicine = $stmt->fetch();
            if (!$medicine) {
                reply(false, 'This medicine does not belong to this user', null, 403);
            }

            $taken_at = $status === 'taken' ? date('Y-m-d H:i:s') : null;

            $save = $pdo->prepare(
                "INSERT INTO dose_logs
                    (user_id, medicine_id, dose_date, dose_time, status, taken_at, source)
                 VALUES (:user_id, :medicine_id, :dose_date, :dose_time, :status, :taken_at, 'app')
                 ON DUPLICATE KEY UPDATE
                    status = VALUES(status),
                    taken_at = VALUES(taken_at),
                    source = 'app'"
            );
            $save->execute(array(
                ':user_id'     => $user_id,
                ':medicine_id' => $medicine_id,
                ':dose_date'   => $date,
                ':dose_time'   => $time,
                ':status'      => $status,
                ':taken_at'    => $taken_at,
            ));

            // keep the old column M2 reads in step
            if ($status === 'taken') {
                $update = $pdo->prepare(
                    'UPDATE medicines SET last_taken_date = :dose_date WHERE id = :medicine_id'
                );
                $update->execute(array(':dose_date' => $date, ':medicine_id' => $medicine_id));
            }

            $today = range_totals($pdo, $user_id, date('Y-m-d'), date('Y-m-d'));
            reply(true, 'Dose recorded', array(
                'log' => array(
                    'medicine_id' => $medicine_id,
                    'medicine'    => $medicine['name'],
                    'date'        => $date,
                    'time'        => $time,
                    'status'      => $status,
                    'taken_at'    => $taken_at,
                ),
                'today' => $today,
            ));
            break;

        // ========================================================
        case 'stats_overview':
            $user_id = int_param('user_id', $body);
            if ($user_id === null) {
                reply(false, 'user_id is required');
            }
            if ($user_id === false) {
                reply(false, 'user_id must be a positive number');
            }

            $viewer_id = int_param('viewer_id', $body);
            if ($viewer_id === false) {
                reply(false, 'viewer_id must be a positive number');
            }
            assert_can_view($pdo, $user_id, $viewer_id);

            $from = date_param('from', $body);
            if ($from === null) {
                $from = date('Y-m-d', strtotime('-6 days'));
            }
            if ($from === false) {
                reply(false, 'from must be a date like 2026-12-01');
            }

            $to = date_param('to', $body);
            if ($to === null) {
                $to = date('Y-m-d');
            }
            if ($to === false) {
                reply(false, 'to must be a date like 2026-12-11');
            }
            if ($to < $from) {
                reply(false, 'to must be after from');
            }
            if (count(date_span($from, $to)) > 400) {
                reply(false, 'the range is too long, 400 days at most');
            }

            $patient = user_row($pdo, $user_id);
            if (!$patient) {
                reply(false, 'User not found', null, 404);
            }

            sync_doses($pdo, $user_id, $from, $to);

            $totals = range_totals($pdo, $user_id, $from, $to);
            $series = daily_series($pdo, $user_id, $from, $to);
            $by_med = medicine_breakdown($pdo, $user_id, $from, $to);

            // same length, immediately before this range
            $days     = count(date_span($from, $to));
            $prev_to  = date('Y-m-d', strtotime($from . ' -1 day'));
            $prev_from = date('Y-m-d', strtotime($prev_to . ' -' . ($days - 1) . ' days'));
            sync_doses($pdo, $user_id, $prev_from, $prev_to);
            $prev = range_totals($pdo, $user_id, $prev_from, $prev_to);

            $best_day  = null;
            $worst_day = null;
            foreach ($series as $day) {
                if ($day['due'] === 0) {
                    continue;
                }
                if ($best_day === null || $day['pct'] > $best_day['pct']) {
                    $best_day = $day;
                }
                if ($worst_day === null || $day['pct'] < $worst_day['pct']) {
                    $worst_day = $day;
                }
            }

            reply(true, 'Statistics loaded', array(
                'user'  => array('id' => (int) $patient['id'], 'full_name' => $patient['full_name']),
                'range' => array(
                    'from'  => $from,
                    'to'    => $to,
                    'days'  => $days,
                    'label' => $days === 1
                        ? 'اليوم'
                        : ($days === 7 ? 'آخر 7 أيام' : ($days === 30 ? 'آخر 30 يوم' : $from . ' - ' . $to)),
                ),
                'summary' => array_merge($totals, array(
                    'prev_adherence_pct' => $prev['adherence_pct'],
                    'change_pct'         => round($totals['adherence_pct'] - $prev['adherence_pct'], 1),
                    'streak_days'        => streak_days($pdo, $user_id),
                    'best_day'           => $best_day === null ? null : array(
                        'date' => $best_day['date'], 'weekday' => $best_day['weekday'], 'pct' => $best_day['pct'],
                    ),
                    'worst_day'          => $worst_day === null ? null : array(
                        'date' => $worst_day['date'], 'weekday' => $worst_day['weekday'], 'pct' => $worst_day['pct'],
                    ),
                )),
                'series'      => $series,
                'by_medicine' => $by_med,
            ));
            break;

        // ========================================================
        case 'stats_weekly':
            $user_id = int_param('user_id', $body);
            if ($user_id === null) {
                reply(false, 'user_id is required');
            }
            if ($user_id === false) {
                reply(false, 'user_id must be a positive number');
            }

            $viewer_id = int_param('viewer_id', $body);
            if ($viewer_id === false) {
                reply(false, 'viewer_id must be a positive number');
            }
            assert_can_view($pdo, $user_id, $viewer_id);

            $weeks = int_param('weeks', $body);
            if ($weeks === null) {
                $weeks = 4;
            }
            if ($weeks === false) {
                reply(false, 'weeks must be a positive number');
            }
            if ($weeks > 26) {
                $weeks = 26;
            }

            // weeks are Saturday -> Friday (the Egyptian week)
            $today      = new DateTime(date('Y-m-d'));
            $weekday    = (int) $today->format('N');           // 1 = Monday ... 6 = Saturday, 7 = Sunday
            $toSaturday = $weekday === 6 ? 0 : ($weekday === 7 ? 1 : $weekday + 1);
            $this_start = (clone $today)->modify('-' . $toSaturday . ' days');
            $from       = (clone $this_start)->modify('-' . (7 * ($weeks - 1)) . ' days')->format('Y-m-d');
            $to         = date('Y-m-d');

            sync_doses($pdo, $user_id, $from, $to);

            $list = array();
            $previous_pct = null;
            for ($i = 0; $i < $weeks; $i++) {
                $start = (clone $this_start)->modify('-' . (7 * ($weeks - 1 - $i)) . ' days');
                $end   = (clone $start)->modify('+6 days');
                if ($end->format('Y-m-d') > $to) {
                    $end = new DateTime($to);
                }
                $totals = range_totals($pdo, $user_id, $start->format('Y-m-d'), $end->format('Y-m-d'));
                $list[] = array_merge($totals, array(
                    'week_start' => $start->format('Y-m-d'),
                    'week_end'   => $end->format('Y-m-d'),
                    'label'      => $start->format('d/m') . ' - ' . $end->format('d/m'),
                    'change_pct' => $previous_pct === null
                        ? 0.0
                        : round($totals['adherence_pct'] - $previous_pct, 1),
                ));
                $previous_pct = $totals['adherence_pct'];
            }

            $sum = 0;
            $counted = 0;
            $best = null;
            foreach ($list as $week) {
                if ($week['due'] > 0) {
                    $sum += $week['adherence_pct'];
                    $counted++;
                    if ($best === null || $week['adherence_pct'] > $best['adherence_pct']) {
                        $best = $week;
                    }
                }
            }

            reply(true, 'Weekly adherence loaded', array(
                'weeks'       => $list,
                'average_pct' => $counted > 0 ? round($sum / $counted, 1) : 0.0,
                'best_week'   => $best,
            ));
            break;

        // ========================================================
        case 'medicine_stats':
            $user_id = int_param('user_id', $body);
            if ($user_id === null) {
                reply(false, 'user_id is required');
            }
            if ($user_id === false) {
                reply(false, 'user_id must be a positive number');
            }

            $viewer_id = int_param('viewer_id', $body);
            if ($viewer_id === false) {
                reply(false, 'viewer_id must be a positive number');
            }
            assert_can_view($pdo, $user_id, $viewer_id);

            $medicine_id = int_param('medicine_id', $body);
            if ($medicine_id === null) {
                reply(false, 'medicine_id is required');
            }
            if ($medicine_id === false) {
                reply(false, 'medicine_id must be a positive number');
            }

            $from = date_param('from', $body);
            if ($from === null) {
                $from = date('Y-m-d', strtotime('-29 days'));
            }
            if ($from === false) {
                reply(false, 'from must be a date like 2026-12-01');
            }

            $to = date_param('to', $body);
            if ($to === null) {
                $to = date('Y-m-d');
            }
            if ($to === false) {
                reply(false, 'to must be a date like 2026-12-11');
            }

            $stmt = $pdo->prepare(
                'SELECT m.id, m.name, m.dosage, m.notes, m.start_date, m.end_date, m.times_json
                 FROM medicines m
                 INNER JOIN reminders r ON r.medicine_id = m.id
                 WHERE m.id = :medicine_id AND r.user_id = :user_id LIMIT 1'
            );
            $stmt->execute(array(':medicine_id' => $medicine_id, ':user_id' => $user_id));
            $medicine = $stmt->fetch();
            if (!$medicine) {
                reply(false, 'This medicine does not belong to this user', null, 403);
            }

            sync_doses($pdo, $user_id, $from, $to);

            $totals = range_totals($pdo, $user_id, $from, $to);
            $stmt = $pdo->prepare(
                "SELECT
                    COUNT(*)                        AS total,
                    COALESCE(SUM(status = 'taken'), 0)   AS taken,
                    COALESCE(SUM(status = 'missed'), 0)  AS missed,
                    COALESCE(SUM(status = 'skipped'), 0) AS skipped,
                    COALESCE(SUM(status = 'pending'), 0) AS pending
                 FROM dose_logs
                 WHERE user_id = :user_id AND medicine_id = :medicine_id
                   AND dose_date BETWEEN :from_date AND :to_date"
            );
            $stmt->execute(array(
                ':user_id'     => $user_id,
                ':medicine_id' => $medicine_id,
                ':from_date'   => $from,
                ':to_date'     => $to,
            ));
            $row     = $stmt->fetch();
            $taken   = (int) $row['taken'];
            $missed  = (int) $row['missed'];
            $skipped = (int) $row['skipped'];
            $due     = $taken + $missed + $skipped;

            $stmt = $pdo->prepare(
                "SELECT dose_date, dose_time, status, taken_at
                 FROM dose_logs
                 WHERE user_id = :user_id AND medicine_id = :medicine_id
                   AND dose_date BETWEEN :from_date AND :to_date
                 ORDER BY dose_date DESC, dose_time DESC
                 LIMIT 60"
            );
            $stmt->execute(array(
                ':user_id'     => $user_id,
                ':medicine_id' => $medicine_id,
                ':from_date'   => $from,
                ':to_date'     => $to,
            ));
            $history = array();
            foreach ($stmt->fetchAll() as $log) {
                $history[] = array(
                    'date'     => $log['dose_date'],
                    'time'     => substr($log['dose_time'], 0, 5),
                    'weekday'  => arabic_weekday($log['dose_date']),
                    'status'   => $log['status'],
                    'taken_at' => $log['taken_at'],
                );
            }

            reply(true, 'Medicine statistics loaded', array(
                'medicine' => array(
                    'id'     => (int) $medicine['id'],
                    'name'   => $medicine['name'],
                    'dosage' => $medicine['dosage'],
                    'notes'  => $medicine['notes'],
                    'times'  => medicine_times($medicine['times_json']),
                ),
                'range'   => array('from' => $from, 'to' => $to, 'days' => count(date_span($from, $to))),
                'summary' => array(
                    'total'         => (int) $row['total'],
                    'taken'         => $taken,
                    'missed'        => $missed,
                    'skipped'       => $skipped,
                    'pending'       => (int) $row['pending'],
                    'due'           => $due,
                    'adherence_pct' => percent($taken, $due),
                ),
                'series'  => daily_series($pdo, $user_id, $from, $to),
                'history' => $history,
            ));
            break;

        // ========================================================
        case 'report_monthly':
            $user_id = int_param('user_id', $body);
            if ($user_id === null) {
                reply(false, 'user_id is required');
            }
            if ($user_id === false) {
                reply(false, 'user_id must be a positive number');
            }

            $viewer_id = int_param('viewer_id', $body);
            if ($viewer_id === false) {
                reply(false, 'viewer_id must be a positive number');
            }
            assert_can_view($pdo, $user_id, $viewer_id);

            $month = str_param('month', $body);
            if ($month === null) {
                $month = date('Y-m');
            }
            if ($month === false || !preg_match('/^(\d{4})-(\d{2})$/', $month, $m)) {
                reply(false, 'month must look like 2026-12');
            }
            if ((int) $m[2] < 1 || (int) $m[2] > 12) {
                reply(false, 'month must look like 2026-12');
            }

            $from = $month . '-01';
            $to   = date('Y-m-t', strtotime($from));
            if ($to > date('Y-m-d')) {
                $to = date('Y-m-d');
            }

            $report = build_monthly_report($pdo, $user_id, $from, $to);
            reply(true, 'Report generated', array('report' => $report));
            break;

        // ========================================================
        case 'report_save':
            $user_id = int_param('user_id', $body);
            if ($user_id === null) {
                reply(false, 'user_id is required');
            }
            if ($user_id === false) {
                reply(false, 'user_id must be a positive number');
            }

            $month = str_param('month', $body);
            if ($month === null) {
                $month = date('Y-m');
            }
            if ($month === false || !preg_match('/^(\d{4})-(\d{2})$/', $month, $m)) {
                reply(false, 'month must look like 2026-12');
            }

            $from = $month . '-01';
            $to   = date('Y-m-t', strtotime($from));
            if ($to > date('Y-m-d')) {
                $to = date('Y-m-d');
            }

            $report = build_monthly_report($pdo, $user_id, $from, $to);
            $summary = $report['summary'];

            $save = $pdo->prepare(
                'INSERT INTO report_snapshots
                    (user_id, period_start, period_end, adherence_pct,
                     total_doses, taken_doses, missed_doses, skipped_doses, payload_json)
                 VALUES
                    (:user_id, :period_start, :period_end, :adherence_pct,
                     :total, :taken, :missed, :skipped, :payload)
                 ON DUPLICATE KEY UPDATE
                    adherence_pct = VALUES(adherence_pct),
                    total_doses   = VALUES(total_doses),
                    taken_doses   = VALUES(taken_doses),
                    missed_doses  = VALUES(missed_doses),
                    skipped_doses = VALUES(skipped_doses),
                    payload_json  = VALUES(payload_json),
                    generated_at  = CURRENT_TIMESTAMP'
            );
            $save->execute(array(
                ':user_id'      => $user_id,
                ':period_start' => $from,
                ':period_end'   => $to,
                ':adherence_pct' => $summary['adherence_pct'],
                ':total'        => $summary['total'],
                ':taken'        => $summary['taken'],
                ':missed'       => $summary['missed'],
                ':skipped'      => $summary['skipped'],
                ':payload'      => json_encode($report, JSON_UNESCAPED_UNICODE),
            ));

            $stmt = $pdo->prepare(
                'SELECT id, generated_at FROM report_snapshots
                 WHERE user_id = :user_id AND period_start = :period_start AND period_end = :period_end
                 LIMIT 1'
            );
            $stmt->execute(array(':user_id' => $user_id, ':period_start' => $from, ':period_end' => $to));
            $saved = $stmt->fetch();

            reply(true, 'Report saved', array(
                'report_id'    => (int) $saved['id'],
                'generated_at' => $saved['generated_at'],
                'adherence_pct' => $summary['adherence_pct'],
                'period'       => $report['period'],
            ));
            break;

        // ========================================================
        case 'reports_list':
            $user_id = int_param('user_id', $body);
            if ($user_id === null) {
                reply(false, 'user_id is required');
            }
            if ($user_id === false) {
                reply(false, 'user_id must be a positive number');
            }

            $viewer_id = int_param('viewer_id', $body);
            if ($viewer_id === false) {
                reply(false, 'viewer_id must be a positive number');
            }
            assert_can_view($pdo, $user_id, $viewer_id);

            $stmt = $pdo->prepare(
                'SELECT id, period_start, period_end, adherence_pct, total_doses,
                        taken_doses, missed_doses, skipped_doses, generated_at
                 FROM report_snapshots
                 WHERE user_id = :user_id
                 ORDER BY generated_at DESC
                 LIMIT 50'
            );
            $stmt->execute(array(':user_id' => $user_id));

            $list = array();
            foreach ($stmt->fetchAll() as $row) {
                $list[] = array(
                    'id'            => (int) $row['id'],
                    'period_start'  => $row['period_start'],
                    'period_end'    => $row['period_end'],
                    'label'         => arabic_month_label($row['period_start'], $row['period_end']),
                    'adherence_pct' => (float) $row['adherence_pct'],
                    'total'         => (int) $row['total_doses'],
                    'taken'         => (int) $row['taken_doses'],
                    'missed'        => (int) $row['missed_doses'],
                    'skipped'       => (int) $row['skipped_doses'],
                    'generated_at'  => $row['generated_at'],
                );
            }

            reply(true, 'Saved reports loaded', array('count' => count($list), 'reports' => $list));
            break;

        // ========================================================
        case 'report_get':
            $user_id = int_param('user_id', $body);
            if ($user_id === null) {
                reply(false, 'user_id is required');
            }
            if ($user_id === false) {
                reply(false, 'user_id must be a positive number');
            }

            $viewer_id = int_param('viewer_id', $body);
            if ($viewer_id === false) {
                reply(false, 'viewer_id must be a positive number');
            }
            assert_can_view($pdo, $user_id, $viewer_id);

            $report_id = int_param('report_id', $body);
            if ($report_id === null) {
                reply(false, 'report_id is required');
            }
            if ($report_id === false) {
                reply(false, 'report_id must be a positive number');
            }

            $stmt = $pdo->prepare(
                'SELECT id, payload_json, generated_at FROM report_snapshots
                 WHERE id = :id AND user_id = :user_id LIMIT 1'
            );
            $stmt->execute(array(':id' => $report_id, ':user_id' => $user_id));
            $row = $stmt->fetch();
            if (!$row) {
                reply(false, 'Report not found', null, 404);
            }

            $payload = json_decode((string) $row['payload_json'], true);
            reply(true, 'Report loaded', array(
                'report_id'    => (int) $row['id'],
                'generated_at' => $row['generated_at'],
                'report'       => is_array($payload) ? $payload : null,
            ));
            break;

        // ========================================================
        case 'report_delete':
            $user_id = int_param('user_id', $body);
            if ($user_id === null) {
                reply(false, 'user_id is required');
            }
            if ($user_id === false) {
                reply(false, 'user_id must be a positive number');
            }

            $report_id = int_param('report_id', $body);
            if ($report_id === null) {
                reply(false, 'report_id is required');
            }
            if ($report_id === false) {
                reply(false, 'report_id must be a positive number');
            }

            $delete = $pdo->prepare('DELETE FROM report_snapshots WHERE id = :id AND user_id = :user_id');
            $delete->execute(array(':id' => $report_id, ':user_id' => $user_id));
            if ($delete->rowCount() === 0) {
                reply(false, 'Report not found', null, 404);
            }

            reply(true, 'Report deleted', array('report_id' => $report_id));
            break;
    }
} catch (PDOException $e) {
    if (isset($pdo) && $pdo->inTransaction()) {
        $pdo->rollBack();
    }
    reply(false, 'Database error: ' . $e->getMessage(), null, 500);
} catch (Throwable $e) {
    if (isset($pdo) && $pdo->inTransaction()) {
        $pdo->rollBack();
    }
    reply(false, 'Server error: ' . $e->getMessage(), null, 500);
}
