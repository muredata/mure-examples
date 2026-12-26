-- Silver keeps one row per expense: the latest version.
SELECT expense_id, emp_id, category, amount, last_modified
FROM employee_expenses
ORDER BY expense_id;
