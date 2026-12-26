-- One full copy of the employees per weekly load.
SELECT _ingested_at, COUNT(*) AS employees
FROM employees
GROUP BY _ingested_at
ORDER BY _ingested_at;
