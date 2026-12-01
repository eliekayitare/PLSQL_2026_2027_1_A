# PL/SQL Report — ASSIGNMENT2

## 1. Overview

This exercise demonstrates how employees can be retrieved and displayed according to their departments using a parameterized explicit cursor in Oracle PL/SQL. The program processes three departments: Computer Science, Business, and Engineering.

## 2. Objective

The objective is to display the employees belonging to each selected department and demonstrate that one parameterized cursor can be reused with different department names.

## 3. Execution and Results

The PL/SQL block executed successfully. It displayed three separate sections, one for each department:

- **Computer Science:** 15 employees were displayed.
- **Business:** 9 employees were displayed.
- **Engineering:** 6 employees were displayed.

In total, the program displayed **30 employees** across the three departments.

The output shows each employee's first name followed by their last name. Both values appear on separate lines because they are printed as separate messages. The employees are grouped under the department supplied to the cursor.


## 4. Verification

The execution result confirms that:

1. The Computer Science section displayed 15 employees.
2. The Business section displayed 9 employees.
3. The Engineering section displayed 6 employees.
4. All three department sections were displayed in the same execution.
5. Oracle reported that the PL/SQL block completed successfully.

No execution error was reported in the supplied result.

## 5. Conclusion

The exercise successfully demonstrated the use of a parameterized explicit cursor to retrieve employees from different departments.