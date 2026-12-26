-- Current employees with their department.
SELECT e.emp_id, e.first_name, e.last_name, d.dept_name, d.location
FROM employees e
JOIN departments d ON d.dept_id = e.dept_id
ORDER BY e.emp_id;
