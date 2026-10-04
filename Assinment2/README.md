# Assignment 2: PL/SQL Fundamentals

## Approach

I first read through each section to understand what the assignment was asking as a whole. Then, I worked through each question one at a time, writing the code based on what I knew and testing it to check whether the output matched the requirements.

When I ran into errors, I debugged the code and used the course notes or online references when needed. I also looked for better ways to write some of the code, like better practices, sometimes.

## Lessons Learned

I learned that I should start assignments earlier and spread the work throughout the week instead of waiting until Friday. Taking enough time to understand each question makes the work easier.

I also learned to pay closer attention to PL/SQL syntax. Using the correct syntax from the beginning saves time that would otherwise be spent debugging avoidable errors.

## Challenges

One challenge was getting used to PL/SQL syntax. At some points, I found myself writing code in a Python-like way, especially because both languages are direct (human-like).

Time was another challenge. Starting the assignment late made it harder to give each question enough time, so starting earlier would have made the process easier.

## A1: Joining Employees and Courses

Joining EMPLOYEES and COURSES to DEPARTMENTS in the same query can produce incorrect counts because both tables can have multiple rows for the same department. The rows from the two tables can be combined with each other, causing employees and courses to be counted more than once and making totals such as salary incorrect.
