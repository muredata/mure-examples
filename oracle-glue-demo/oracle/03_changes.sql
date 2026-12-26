-- Changes for the second load. Run it with: ./demo.sh changes

-- A new expense.
INSERT INTO employee_expenses (expense_id, emp_id, category, amount, expense_date)
SELECT 9, 1004, 'Travel', 310.00, DATE '2024-03-20' FROM dual
WHERE NOT EXISTS (SELECT 1 FROM employee_expenses WHERE expense_id = 9);

-- A corrected expense: 430.75 becomes 530.75. The trigger updates last_modified.
UPDATE employee_expenses SET amount = 530.75 WHERE expense_id = 4;

-- Margaret Hamilton moves from Engineering to Sales.
UPDATE employees SET dept_id = 20 WHERE emp_id = 1005;

COMMIT;
