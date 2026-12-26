-- Bronze keeps every version it has read. After the second load, expense 4 appears twice.
SELECT expense_id, emp_id, category, amount, last_modified, _ingested_at
FROM employee_expenses
ORDER BY expense_id, last_modified;
