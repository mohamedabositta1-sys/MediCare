-- ============================================================
-- MediCare | M5 - Statistics & Reports
-- Run after the users, medicines and reminders tables exist.
-- Import in phpMyAdmin:  medicare -> Import -> statistics.sql
-- (or: mysql -u root medicare < statistics.sql)
-- ============================================================
-- Why this table exists: the team schema stores only
-- medicines.last_taken_date, which cannot answer "how many doses
-- did the patient miss last week?". M5 owns the dose history.
-- M2 (Home Dashboard) writes into it through the API action
-- dose_log_mark; M5 only reads it.
-- ============================================================

CREATE TABLE IF NOT EXISTS dose_logs (
  id          INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id     INT UNSIGNED NOT NULL,
  medicine_id INT UNSIGNED NOT NULL,
  dose_date   DATE NOT NULL,
  dose_time   TIME NOT NULL,
  status      ENUM('pending','taken','missed','skipped') NOT NULL DEFAULT 'pending',
  taken_at    DATETIME NULL,
  source      VARCHAR(20) NOT NULL DEFAULT 'manual',
  created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_dose_logs_slot (user_id, medicine_id, dose_date, dose_time),
  KEY idx_dose_logs_user_date (user_id, dose_date),
  KEY idx_dose_logs_medicine (medicine_id, dose_date),
  KEY idx_dose_logs_status (status),
  CONSTRAINT fk_dose_logs_user
    FOREIGN KEY (user_id) REFERENCES users (id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_dose_logs_medicine
    FOREIGN KEY (medicine_id) REFERENCES medicines (id)
    ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS report_snapshots (
  id             INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id        INT UNSIGNED NOT NULL,
  period_start   DATE NOT NULL,
  period_end     DATE NOT NULL,
  adherence_pct  DECIMAL(5,1) NOT NULL DEFAULT 0.0,
  total_doses    INT UNSIGNED NOT NULL DEFAULT 0,
  taken_doses    INT UNSIGNED NOT NULL DEFAULT 0,
  missed_doses   INT UNSIGNED NOT NULL DEFAULT 0,
  skipped_doses  INT UNSIGNED NOT NULL DEFAULT 0,
  payload_json   JSON NULL,
  generated_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_report_snapshots_period (user_id, period_start, period_end),
  KEY idx_report_snapshots_user (user_id, generated_at),
  CONSTRAINT fk_report_snapshots_user
    FOREIGN KEY (user_id) REFERENCES users (id)
    ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ------------------------------------------------------------
-- Views: the same numbers the API returns, available to SQL
-- (useful in phpMyAdmin to show the markers the numbers are real)
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW v_dose_daily AS
SELECT
  user_id,
  dose_date,
  COUNT(*)                                        AS total_doses,
  SUM(status = 'taken')                           AS taken_doses,
  SUM(status = 'missed')                          AS missed_doses,
  SUM(status = 'skipped')                         AS skipped_doses,
  SUM(status = 'pending')                         AS pending_doses,
  ROUND(100 * SUM(status = 'taken')
        / NULLIF(SUM(status <> 'pending'), 0), 1) AS adherence_pct
FROM dose_logs
GROUP BY user_id, dose_date;

CREATE OR REPLACE VIEW v_medicine_adherence AS
SELECT
  user_id,
  medicine_id,
  COUNT(*)                                        AS total_doses,
  SUM(status = 'taken')                           AS taken_doses,
  SUM(status = 'missed')                          AS missed_doses,
  SUM(status = 'skipped')                         AS skipped_doses,
  ROUND(100 * SUM(status = 'taken')
        / NULLIF(SUM(status <> 'pending'), 0), 1) AS adherence_pct
FROM dose_logs
GROUP BY user_id, medicine_id;

CREATE OR REPLACE VIEW v_week_adherence AS
SELECT
  user_id,
  DATE_SUB(dose_date, INTERVAL WEEKDAY(dose_date) DAY) AS week_start,
  COUNT(*)                                        AS total_doses,
  SUM(status = 'taken')                           AS taken_doses,
  SUM(status = 'missed')                          AS missed_doses,
  SUM(status = 'skipped')                         AS skipped_doses,
  ROUND(100 * SUM(status = 'taken')
        / NULLIF(SUM(status <> 'pending'), 0), 1) AS adherence_pct
FROM dose_logs
GROUP BY user_id, week_start;
