# Assignment 3: Cursors and Advanced Data Processing

Group Members:

- Merveille Kabisuba Sekya | ID: 27849
- Benitha Uwituze Rutagengwa | ID: 20253SEN054

## Overview

This assignment covers SQL queries and PL/SQL blocks involving implicit cursors, explicit cursors, cursor attributes, cursor FOR loops, parameterized cursors, cursor variables (`SYS_REFCURSOR`), and `FOR UPDATE` with `WHERE CURRENT OF`.

In order, to be able to run and test these sql querries, please follow the steps below:

## Prerequisites

- Oracle SQL Developer installed on your computer.
- Access to the Oracle database using the **Lecturer** connection.
- The database schema and tables required for Assignment 3 already set up.

## Steps to Run the SQL File

1. **Locate the SQL file.** Open the `Assignment3` folder in this branch and locate `20253SEN054_27849_assignment3.sql`.
   `cd Assignment3` and `ls 20253SEN054_27849_assignment3.sql`

2. **Open Oracle SQL Developer.** Launch the application and select the **Lecturer** database connection.

3. **Open a SQL Worksheet.** Click the green **SQL** icon in the navbar to open a worksheet connected to the Lecturer database.

4. **Open the SQL file.** Open `20253SEN054_27849_assignment3.sql` and locate the task you want to execute. Each task begins with a comment header identifying its task number and title.

5. **Copy the code for the task.** Copy the complete SQL query or PL/SQL block you want to run, including the code between its task header and the end of the block.

6. **Enable output if necessary.** In the SQL Worksheet, enter the following command if server output is not already enabled:

   ```sql
   SET SERVEROUTPUT ON;
   ```

7. **Execute the code.** Paste the copied code into the worksheet and click **Run Script**, represented by the worksheet and green play icon.

8. **View the results.** Check the **Script Output** panel at the bottom of the SQL Developer window.

**Important:** Run the tasks in order from Section A through Section G, following the task numbering in the SQL file. For tasks that require multiple test cases, execute each case separately as indicated in the code comments. Tasks that modify data include `ROLLBACK` to undo their changes after execution.

## Notes

- Ensure that you are connected to the correct database before executing any code.
- Run each complete SQL query or PL/SQL block, including its terminating semicolon and, for PL/SQL blocks, the `/` on the following line.
- Review the output after each execution to verify the results.
