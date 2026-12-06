<?php
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') { http_response_code(204); exit; }
/**
 * ============================================================
 * MediCare API - Module M6 (Family Tracking)
 * One file, no framework, no composer.
 * ============================================================
 * Save this file as:  C:\xampp\htdocs\MediCare\api.php
 * Then open:          http://localhost/MediCare/api.php?action=ping
 *
 * This file is only her module. It reads the other tables
 * (users, medicines, reminders) but never changes them: they are
 * here so the foreign keys of family_requests and family_links
 * resolve.
 *
 * Every answer is JSON in this shape:
 *   {"success": true|false, "message": "...", "data": ...}
 *
 * Methods: GET = read, POST = add, PUT = edit, DELETE = remove.
 * PUT and DELETE read a JSON body (that is what Flutter sends), and
 * they also accept the same values in the query string, so you can
 * test everything from the browser address bar by adding
 * &_method=PUT or &_method=DELETE to the URL.
 *
 * ------------------------------------------------------------
 * ACTIONS - one example URL each
 * ------------------------------------------------------------
 * ping                     GET    proves PHP can reach the database
 *   api.php?action=ping
 *
 * family_request_send      POST   a family member asks a patient to follow
 *   body: {"family_member_id":2,"patient_email":"nada@example.com"}
 *   api.php?action=family_request_send&family_member_id=2&patient_email=nada@example.com&_method=POST
 *
 * family_requests_incoming GET    requests for a patient (type=incoming)
 *                                 or sent by a family member (type=outgoing)
 *   api.php?action=family_requests_incoming&user_id=1&type=incoming
 *   api.php?action=family_requests_incoming&user_id=2&type=outgoing
 *
 * family_request_respond   PUT    the patient accepts or rejects
 *   body: {"request_id":1,"user_id":1,"action":"accept"}
 *   api.php?action=family_request_respond&request_id=1&user_id=1&action=accept&_method=PUT
 *
 * family_patients_list     GET    role=patient: who follows me
 *                                 role=family:  who I follow
 *   api.php?action=family_patients_list&user_id=1&role=patient
 *   api.php?action=family_patients_list&user_id=2&role=family
 *
 * patient_medicines        GET    the patient's medicines and doses,
 *                                 only while an active link exists
 *   api.php?action=patient_medicines&family_member_id=2&patient_id=1
 *
 * family_revoke            DELETE the patient cancels a family member's access
 *   api.php?action=family_revoke&link_id=1&user_id=1&_method=DELETE
 * ============================================================
 */

// ------------------------------------------------------------
// SETTINGS - edit these four lines only if your XAMPP is different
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

/**
 * Send one answer and stop.
 * $data is always present: null when there is nothing to return.
 */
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

/** The JSON body that Flutter sends with POST, PUT and DELETE. */
function json_body()
{
    $raw = file_get_contents('php://input');
    if ($raw === false || trim($raw) === '') {
        return array();
    }
    $data = json_decode($raw, true);
    return is_array($data) ? $data : array();
}

/**
 * Read one value from the JSON body first, then from the query string.
 * Returns null when it is missing.
 */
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

/** null = missing, false = not a positive whole number, otherwise the int. */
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
        $number = (int) trim($value);
        return $number > 0 ? $number : false;
    }
    return false;
}

/** null = missing, false = not text, otherwise the trimmed string. */
function str_param($name, $body)
{
    $value = raw_param($name, $body);
    if ($value === null) {
        return null;
    }
    if (!is_string($value) && !is_numeric($value)) {
        return false;
    }
    return trim((string) $value);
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

// The router reads the FIRST action= in the URL, so a call that also passes
// its own action= value (family_request_respond takes action=accept) still
// reaches the right handler from the browser.
$action = '';
$query_string = isset($_SERVER['QUERY_STRING']) ? $_SERVER['QUERY_STRING'] : '';
if (preg_match('/(?:^|&)action=([^&]*)/', $query_string, $match)) {
    $action = trim(urldecode($match[1]));
}

$body = json_body();

$allowed_methods = array(
    'ping'                     => 'GET',
    'family_request_send'      => 'POST',
    'family_requests_incoming' => 'GET',
    'family_request_respond'   => 'PUT',
    'family_patients_list'     => 'GET',
    'patient_medicines'        => 'GET',
    'family_revoke'            => 'DELETE',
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
            // Proves PHP can reach MySQL and her two tables are there.
            $info = $pdo->query('SELECT DATABASE() AS db_name, VERSION() AS server_version')->fetch();

            $tables = array();
            foreach (array('users', 'family_requests', 'family_links') as $table) {
                $tables[$table] = (int) $pdo->query('SELECT COUNT(*) FROM ' . $table)->fetchColumn();
            }

            reply(true, 'Connected to the database', array(
                'database'       => $info['db_name'],
                'server_version' => $info['server_version'],
                'php_version'    => PHP_VERSION,
                'tables'         => $tables,
            ));
            break;

        // ========================================================
        case 'family_request_send':
            // A family member asks a patient to follow them.
            $family_member_id = int_param('family_member_id', $body);
            if ($family_member_id === null) {
                reply(false, 'family_member_id is required');
            }
            if ($family_member_id === false) {
                reply(false, 'family_member_id must be a positive number');
            }

            $patient_email = str_param('patient_email', $body);
            if ($patient_email === false) {
                reply(false, 'patient_email must be text');
            }

            $patient_id = int_param('patient_id', $body);
            if ($patient_id === false) {
                reply(false, 'patient_id must be a positive number');
            }

            if ($patient_id === null && ($patient_email === null || $patient_email === '')) {
                reply(false, 'patient_email is required');
            }

            // 1. the family member must exist
            $stmt = $pdo->prepare('SELECT id, full_name FROM users WHERE id = :id LIMIT 1');
            $stmt->execute(array(':id' => $family_member_id));
            $member = $stmt->fetch();
            if (!$member) {
                reply(false, 'No user with this family_member_id', null, 404);
            }

            // 2. find the patient by email, or use the given id
            if ($patient_email !== null && $patient_email !== '') {
                $stmt = $pdo->prepare('SELECT id, full_name FROM users WHERE email = :email LIMIT 1');
                $stmt->execute(array(':email' => $patient_email));
                $patient = $stmt->fetch();
                if (!$patient) {
                    reply(false, 'No account with this email', null, 404);
                }
            } else {
                $stmt = $pdo->prepare('SELECT id, full_name FROM users WHERE id = :id LIMIT 1');
                $stmt->execute(array(':id' => $patient_id));
                $patient = $stmt->fetch();
                if (!$patient) {
                    reply(false, 'No user with this patient_id', null, 404);
                }
            }
            $patient_id = (int) $patient['id'];

            if ($patient_id === $family_member_id) {
                reply(false, 'You cannot follow your own account');
            }

            // 3. already linked?
            $stmt = $pdo->prepare(
                "SELECT id FROM family_links
                 WHERE patient_id = :patient_id
                   AND family_member_id = :family_member_id
                   AND status = 'active'
                 LIMIT 1"
            );
            $stmt->execute(array(
                ':patient_id'       => $patient_id,
                ':family_member_id' => $family_member_id,
            ));
            if ($stmt->fetch()) {
                reply(false, 'You already follow this patient');
            }

            // 4. a request already waiting?
            $stmt = $pdo->prepare(
                'SELECT id, status FROM family_requests
                 WHERE patient_id = :patient_id AND family_member_id = :family_member_id
                 LIMIT 1'
            );
            $stmt->execute(array(
                ':patient_id'       => $patient_id,
                ':family_member_id' => $family_member_id,
            ));
            $existing = $stmt->fetch();

            if ($existing && $existing['status'] === 'pending') {
                reply(false, 'A request is already waiting for an answer');
            }

            // 5. new request, or an old one sent again after reject or cancel
            if ($existing) {
                $stmt = $pdo->prepare("UPDATE family_requests SET status = 'pending' WHERE id = :id");
                $stmt->execute(array(':id' => $existing['id']));
                $request_id = (int) $existing['id'];
            } else {
                $stmt = $pdo->prepare(
                    "INSERT INTO family_requests (patient_id, family_member_id, status)
                     VALUES (:patient_id, :family_member_id, 'pending')"
                );
                $stmt->execute(array(
                    ':patient_id'       => $patient_id,
                    ':family_member_id' => $family_member_id,
                ));
                $request_id = (int) $pdo->lastInsertId();
            }

            reply(true, 'Request sent', array(
                'request_id'   => $request_id,
                'status'       => 'pending',
                'patient_id'   => $patient_id,
                'patient_name' => $patient['full_name'],
            ));
            break;

        // ========================================================
        case 'family_requests_incoming':
            $user_id = int_param('user_id', $body);
            if ($user_id === null) {
                reply(false, 'user_id is required');
            }
            if ($user_id === false) {
                reply(false, 'user_id must be a positive number');
            }

            $type = str_param('type', $body);
            if ($type === false) {
                reply(false, 'type must be text');
            }
            if ($type === null || $type === '') {
                $type = 'incoming';
            }
            if ($type !== 'incoming' && $type !== 'outgoing') {
                reply(false, "type must be 'incoming' or 'outgoing'");
            }

            if ($type === 'outgoing') {
                $sql = "SELECT fr.id, fr.status, fr.created_at,
                               u.id AS patient_id,
                               u.full_name AS patient_name,
                               u.email AS patient_email
                        FROM family_requests fr
                        INNER JOIN users u ON u.id = fr.patient_id
                        WHERE fr.family_member_id = :user_id
                        ORDER BY fr.created_at DESC";
            } else {
                $sql = "SELECT fr.id, fr.status, fr.created_at,
                               u.id AS family_member_id,
                               u.full_name AS family_member_name,
                               u.email AS family_member_email
                        FROM family_requests fr
                        INNER JOIN users u ON u.id = fr.family_member_id
                        WHERE fr.patient_id = :user_id
                        ORDER BY fr.created_at DESC";
            }

            $stmt = $pdo->prepare($sql);
            $stmt->execute(array(':user_id' => $user_id));
            $rows = $stmt->fetchAll();

            foreach ($rows as $index => $row) {
                $rows[$index]['id'] = (int) $row['id'];
                if (isset($row['patient_id'])) {
                    $rows[$index]['patient_id'] = (int) $row['patient_id'];
                }
                if (isset($row['family_member_id'])) {
                    $rows[$index]['family_member_id'] = (int) $row['family_member_id'];
                }
            }

            reply(true, 'Requests loaded', array(
                'requests' => $rows,
                'count'    => count($rows),
                'type'     => $type,
            ));
            break;

        // ========================================================
        case 'family_request_respond':
            // Only the patient of the request can answer it.
            $request_id = int_param('request_id', $body);
            if ($request_id === null) {
                reply(false, 'request_id is required');
            }
            if ($request_id === false) {
                reply(false, 'request_id must be a positive number');
            }

            $user_id = int_param('user_id', $body);
            if ($user_id === null) {
                reply(false, 'user_id is required');
            }
            if ($user_id === false) {
                reply(false, 'user_id must be a positive number');
            }

            $answer = str_param('action', $body);
            if ($answer === false) {
                reply(false, 'action must be text');
            }
            if ($answer !== 'accept' && $answer !== 'reject') {
                reply(false, "action must be 'accept' or 'reject'");
            }

            $stmt = $pdo->prepare(
                'SELECT id, patient_id, family_member_id, status
                 FROM family_requests
                 WHERE id = :id AND patient_id = :patient_id
                 LIMIT 1'
            );
            $stmt->execute(array(':id' => $request_id, ':patient_id' => $user_id));
            $request = $stmt->fetch();

            if (!$request) {
                reply(false, 'Request not found', null, 404);
            }
            if ($request['status'] !== 'pending') {
                reply(false, 'This request was already answered');
            }

            $pdo->beginTransaction();

            $new_status = ($answer === 'accept') ? 'accepted' : 'rejected';

            $stmt = $pdo->prepare('UPDATE family_requests SET status = :status WHERE id = :id');
            $stmt->execute(array(':status' => $new_status, ':id' => $request_id));

            if ($answer === 'accept') {
                $stmt = $pdo->prepare(
                    "INSERT INTO family_links (patient_id, family_member_id, status)
                     VALUES (:patient_id, :family_member_id, 'active')
                     ON DUPLICATE KEY UPDATE status = 'active'"
                );
                $stmt->execute(array(
                    ':patient_id'       => $request['patient_id'],
                    ':family_member_id' => $request['family_member_id'],
                ));
            }

            $pdo->commit();

            reply(true, 'Request ' . $new_status, array(
                'request_id' => (int) $request_id,
                'status'     => $new_status,
            ));
            break;

        // ========================================================
        case 'family_patients_list':
            // role=patient: the family members who follow me
            // role=family:  the patients I follow
            $user_id = int_param('user_id', $body);
            if ($user_id === null) {
                reply(false, 'user_id is required');
            }
            if ($user_id === false) {
                reply(false, 'user_id must be a positive number');
            }

            $role = str_param('role', $body);
            if ($role === false) {
                reply(false, 'role must be text');
            }
            if ($role === null || $role === '') {
                $role = 'patient';
            }
            if ($role !== 'patient' && $role !== 'family') {
                reply(false, "role must be 'patient' or 'family'");
            }

            if ($role === 'family') {
                $sql = "SELECT fl.id, fl.created_at,
                               u.id AS patient_id,
                               u.full_name AS patient_name,
                               u.email AS patient_email
                        FROM family_links fl
                        INNER JOIN users u ON u.id = fl.patient_id
                        WHERE fl.family_member_id = :user_id
                          AND fl.status = 'active'
                        ORDER BY u.full_name";
            } else {
                $sql = "SELECT fl.id, fl.created_at,
                               u.id AS family_member_id,
                               u.full_name AS family_member_name,
                               u.email AS family_member_email
                        FROM family_links fl
                        INNER JOIN users u ON u.id = fl.family_member_id
                        WHERE fl.patient_id = :user_id
                          AND fl.status = 'active'
                        ORDER BY u.full_name";
            }

            $stmt = $pdo->prepare($sql);
            $stmt->execute(array(':user_id' => $user_id));
            $rows = $stmt->fetchAll();

            foreach ($rows as $index => $row) {
                $rows[$index]['id'] = (int) $row['id'];
                if (isset($row['patient_id'])) {
                    $rows[$index]['patient_id'] = (int) $row['patient_id'];
                }
                if (isset($row['family_member_id'])) {
                    $rows[$index]['family_member_id'] = (int) $row['family_member_id'];
                }
            }

            reply(true, 'Links loaded', array(
                'links' => $rows,
                'count' => count($rows),
                'role'  => $role,
            ));
            break;

        // ========================================================
        case 'patient_medicines':
            // A linked family member reads the patient's medicines and doses.
            $family_member_id = int_param('family_member_id', $body);
            if ($family_member_id === null) {
                reply(false, 'family_member_id is required');
            }
            if ($family_member_id === false) {
                reply(false, 'family_member_id must be a positive number');
            }

            $patient_id = int_param('patient_id', $body);
            if ($patient_id === null) {
                reply(false, 'patient_id is required');
            }
            if ($patient_id === false) {
                reply(false, 'patient_id must be a positive number');
            }

            // the permission check: no active link, no data
            $stmt = $pdo->prepare(
                "SELECT id FROM family_links
                 WHERE patient_id = :patient_id
                   AND family_member_id = :family_member_id
                   AND status = 'active'
                 LIMIT 1"
            );
            $stmt->execute(array(
                ':patient_id'       => $patient_id,
                ':family_member_id' => $family_member_id,
            ));
            if (!$stmt->fetch()) {
                reply(false, 'You are not allowed to see this patient', null, 403);
            }

            $stmt = $pdo->prepare('SELECT id, full_name FROM users WHERE id = :id LIMIT 1');
            $stmt->execute(array(':id' => $patient_id));
            $patient = $stmt->fetch();
            if (!$patient) {
                reply(false, 'Patient not found', null, 404);
            }

            // medicines has no user_id: the patient's medicines are reached
            // through reminders (reminders.user_id -> reminders.medicine_id).
            $stmt = $pdo->prepare(
                'SELECT DISTINCT m.id, m.name, m.dosage, m.notes,
                        m.start_date, m.end_date, m.times_json, m.last_taken_date
                 FROM medicines m
                 INNER JOIN reminders r ON r.medicine_id = m.id
                 WHERE r.user_id = :patient_id
                 ORDER BY m.name'
            );
            $stmt->execute(array(':patient_id' => $patient_id));
            $rows = $stmt->fetchAll();

            $today     = date('Y-m-d');
            $medicines = array();
            $taken     = 0;

            foreach ($rows as $row) {
                $times = json_decode($row['times_json'], true);
                if (!is_array($times)) {
                    $times = array();
                }

                // the team's schema has no dose log: last_taken_date is the only value
                $taken_today = ($row['last_taken_date'] === $today);
                if ($taken_today) {
                    $taken++;
                }

                $medicines[] = array(
                    'id'              => (int) $row['id'],
                    'name'            => $row['name'],
                    'dosage'          => $row['dosage'],
                    'notes'           => $row['notes'],
                    'start_date'      => $row['start_date'],
                    'end_date'        => $row['end_date'],
                    'times'           => array_values($times),
                    'taken_today'     => $taken_today,
                    'last_taken_date' => $row['last_taken_date'],
                );
            }

            reply(true, 'Patient medicines loaded', array(
                'patient' => array(
                    'id'        => (int) $patient['id'],
                    'full_name' => $patient['full_name'],
                ),
                'medicines'   => $medicines,
                'taken_count' => $taken,
                'total_count' => count($medicines),
                'today'       => $today,
            ));
            break;

        // ========================================================
        case 'family_revoke':
            // The patient cancels a family member's access.
            $link_id = int_param('link_id', $body);
            if ($link_id === null) {
                reply(false, 'link_id is required');
            }
            if ($link_id === false) {
                reply(false, 'link_id must be a positive number');
            }

            $user_id = int_param('user_id', $body);
            if ($user_id === null) {
                reply(false, 'user_id is required');
            }
            if ($user_id === false) {
                reply(false, 'user_id must be a positive number');
            }

            $revoke = $pdo->prepare(
                "UPDATE family_links
                 SET status = 'cancelled'
                 WHERE id = :id
                   AND patient_id = :patient_id
                   AND status = 'active'"
            );
            $revoke->execute(array(':id' => $link_id, ':patient_id' => $user_id));

            if ($revoke->rowCount() === 0) {
                reply(false, 'Link not found, or it is already cancelled', null, 404);
            }

            reply(true, 'Follow-up cancelled', array(
                'link_id' => (int) $link_id,
                'status'  => 'cancelled',
            ));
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
