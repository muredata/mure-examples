-- Sample data. Runs as DEMO right after 01_schema.sql.

INSERT INTO departments VALUES (10, 'Engineering', 'Seattle');
INSERT INTO departments VALUES (20, 'Sales',       'New York');
INSERT INTO departments VALUES (30, 'Finance',     'Chicago');

INSERT INTO employees VALUES (1001, 'Ada',       'Lovelace', 'ada@example.com',   DATE '2021-02-15', 145000, 10);
INSERT INTO employees VALUES (1002, 'Alan',      'Turing',   'alan@example.com',  DATE '2020-06-01', 152000, 10);
INSERT INTO employees VALUES (1003, 'Grace',     'Hopper',   'grace@example.com', DATE '2019-09-23', 138000, 10);
INSERT INTO employees VALUES (1004, 'Katherine', 'Johnson',  'kj@example.com',    DATE '2022-01-10', 121000, 30);
INSERT INTO employees VALUES (1005, 'Margaret',  'Hamilton', 'mh@example.com',    DATE '2023-03-05', 133000, 10);
INSERT INTO employees VALUES (1006, 'Dorothy',   'Vaughan',  'dv@example.com',    DATE '2021-11-30', 118000, 20);

INSERT INTO employee_expenses (expense_id, emp_id, category, amount, expense_date) VALUES (1, 1001, 'Travel',     1240.50, DATE '2024-01-12');
INSERT INTO employee_expenses (expense_id, emp_id, category, amount, expense_date) VALUES (2, 1001, 'Software',    199.00, DATE '2024-02-03');
INSERT INTO employee_expenses (expense_id, emp_id, category, amount, expense_date) VALUES (3, 1002, 'Conference',  850.00, DATE '2024-01-20');
INSERT INTO employee_expenses (expense_id, emp_id, category, amount, expense_date) VALUES (4, 1003, 'Travel',      430.75, DATE '2024-03-11');
INSERT INTO employee_expenses (expense_id, emp_id, category, amount, expense_date) VALUES (5, 1004, 'Office',      120.00, DATE '2024-02-18');
INSERT INTO employee_expenses (expense_id, emp_id, category, amount, expense_date) VALUES (6, 1005, 'Travel',      980.20, DATE '2024-03-02');
INSERT INTO employee_expenses (expense_id, emp_id, category, amount, expense_date) VALUES (7, 1006, 'Training',    675.00, DATE '2024-01-29');
INSERT INTO employee_expenses (expense_id, emp_id, category, amount, expense_date) VALUES (8, 1002, 'Office',       89.99, DATE '2024-03-15');

COMMIT;
