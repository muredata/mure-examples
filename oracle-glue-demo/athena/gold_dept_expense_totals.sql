-- Gold: expenses per department, ready for a report.
-- Expected totals   first load   after ./demo.sh changes
--   Engineering        3790.44                   2910.24
--   Sales               675.00                   1655.20
--   Finance             120.00                    430.00
SELECT dept_name, location, expense_count, total_expenses, avg_expense
FROM dept_expense_totals
ORDER BY total_expenses DESC;
