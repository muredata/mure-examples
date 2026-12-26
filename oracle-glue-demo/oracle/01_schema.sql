-- Source schema. Runs as DEMO when the Oracle machine is created.

CREATE TABLE departments (
  dept_id    NUMBER(4)     PRIMARY KEY,
  dept_name  VARCHAR2(60)  NOT NULL,
  location   VARCHAR2(60)
);

CREATE TABLE employees (
  emp_id      NUMBER(6)     PRIMARY KEY,
  first_name  VARCHAR2(40),
  last_name   VARCHAR2(40)  NOT NULL,
  email       VARCHAR2(120),
  hire_date   DATE,
  salary      NUMBER(10,2),
  dept_id     NUMBER(4)     REFERENCES departments (dept_id)
);

-- last_modified drives the incremental load.
CREATE TABLE employee_expenses (
  expense_id     NUMBER(10)    PRIMARY KEY,
  emp_id         NUMBER(6)     NOT NULL REFERENCES employees (emp_id),
  category       VARCHAR2(40)  NOT NULL,
  amount         NUMBER(10,2)  NOT NULL,
  expense_date   DATE          NOT NULL,
  last_modified  TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL
);

CREATE OR REPLACE TRIGGER trg_expenses_last_modified
BEFORE UPDATE ON employee_expenses
FOR EACH ROW
BEGIN
  :NEW.last_modified := SYSTIMESTAMP;
END;
/

-- Glue signs in as GLUE_READER, which can only read these views, never the tables.
CREATE OR REPLACE VIEW v_departments AS SELECT * FROM departments;
CREATE OR REPLACE VIEW v_employees AS SELECT * FROM employees;
CREATE OR REPLACE VIEW v_employee_expenses AS SELECT * FROM employee_expenses;

GRANT SELECT ON v_departments TO glue_reader;
GRANT SELECT ON v_employees TO glue_reader;
GRANT SELECT ON v_employee_expenses TO glue_reader;
