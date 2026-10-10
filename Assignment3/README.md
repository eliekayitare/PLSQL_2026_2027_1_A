
## Section A:Recap of Previous Chapters
# Task A1

`28 rows returned`

# Task A2

This `approach` runs a query per course to check if the `course_id` on current `ROW` equals to current one from the `LOOP`.
And the `EXPLICIT CURSOR` would do the work more efficiently .

## Section B:Implicit Cursors
# Task B1

in this task I used an `UPDATE` statement with a subquery to change the status of enrollments for Mathematics courses to `Completed`. I used `SQL%FOUND` to check if any rows were affected, `SQL%ROWCOUNT` to display the number of affected rows, and `ROLLBACK` to undo the changes.

# Task B2
here in this task I declared `v_student_id` and `v_course_id` variables and used a DELETE statement to remove an enrollment matching both IDs. I used `SQL%NOTFOUND` to check whether any enrollment was deleted and display the appropriate message. I ran the block with course IDs 999 and 105, then used `ROLLBACK` to undo the changes. `SQL%ISOPEN` always returns FALSE for an implicit cursor because Oracle automatically closes it after the SQL statement finishes.

