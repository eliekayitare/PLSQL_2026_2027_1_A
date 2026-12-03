Names: Ntwari Bukombe Fiston

Student\_id: 29703

course Database Development PL/SQL



&nbsp;     **Assignment 5**



&nbsp;   1) **Package dependencies**



* &nbsp;reg\_constants\_pkg(specification only) depends on nothing

* &nbsp;reg\_util\_pkg depends on reg\_constants\_pkg
* &nbsp;registrar\_pkg depends on reg\_constants\_pkg and reg\_util\_pkg.
* &nbsp;report\_pkg depends on reg\_constants\_pkg and reg\_util\_pkg, not on registrar\_pkg.



&nbsp;    2) **Public and private elements**





|**package** |**public**|**private**|
|-|-|-|
|reg\_constants\_pkg|all c\_constants|none|
|reg\_util\_pkg|letter\_grade,round\_score, student\_names, seats\_left(2), format\_rwx|none|
|registrar\_pkg|enroll\_student, record\_score, recalculate\_gpa, print\_session\_summary, reset\_session|can\_enroll, log\_action, g\_enrolled, g\_rejected, g\_scores\_saved, g\_scores\_rejected, g\_gpa\_updates, g\_session\_start, g\_semester|
| report\_pkg |tuition\_for\_credits, tuition\_for\_student, student\_transcript, course\_report   |none|





  **why each private element is private**



can\_enroll: it is internal rule logic. If it were public, a caller could test a rule without the logging and counters, or build its own enrollment path around it. Only enroll\_student should decide enrollment.

log\_action: log rows must describe real events. A public logger would let anyone write fake rows into REGISTRAR\_LOG (rule R8).

The five counters: they must change only inside the public procedures. Public variables could be edited from outside and the summary would be wrong.

g\_session\_start and g\_semester: they are set once by the initialization section; callers only need to see them through the summary and the enrollment message.

reg\_util\_pkg and report\_pkg have no private elements because every function is meant to be called from SQL or by other packages.



&nbsp;    **4 Lessons learned**



**A package separates what callers may use (specification) from how it works (body), so the body can change without breaking callers.**

Constants in one specification remove repeated numbers such as 25 and 150,000; a rule change is made in one place.

Overloading lets one name serve several inputs, but the parameter list must differ in number, order or datatype family.

Public functions that do not change data can be used directly in SELECT statements.



&nbsp; **5) challenges**



**T**he challenges i faced, while i was doing this assignment:

Making every rule message and counter update happen in exactly one place 

getting the order of the checks in can\_enroll exactly as required.





    **6) Answers to questions in the assignment**



&nbsp;1) Why does reg\_constants\_pkg have no body? What must be recompiled if the tuition rate changes?

&nbsp;        **answer**

A body holds executable code (procedures, functions, initialization). This package only declares constants, which need no code, so a specification is enough. If the tuition rate changes, the specification is edited and recompiled. Every program that references it becomes INVALID (reg\_util\_pkg, registrar\_pkg, report\_pkg) and must be recompiled, because constant values are compiled into the programs that use them. Oracle does this automatically on next use, or it can be forced with ALTER PACKAGE ... COMPILE.



2\) When does the initialization section run? What happens on a second call and in a new session?

&nbsp;           **answer**

It runs once per session, the first time anything in registrar\_pkg is referenced; it sets the start time, reads the semester and prints registrar\_pkg loaded for \[semester]. On a second call in the same session the message is not printed again, because the package is already loaded in that session's memory and the counters and start time are kept. In a new session the package is instantiated again, the section runs again, the message is printed again and the counters start at zero. (Confirm this with your own runs and paste your observation.)



&nbsp; 3) After the ROLLBACK, why did the counters keep their values?

&nbsp;     **Answer**



**T**he counters are package variables in the session's memory, not rows in a table. ROLLBACK undoes only database changes (inserts, updates, log rows). The summary after ROLLBACK therefore still shows Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1, even though the enrollment itself no longer exists. They return to zero only with reset\_session or in a new session.



4\) Why does changing a package body not force callers to be recompiled, while changing the specification can?

        **Answer**

Callers depend only on the specification, which is the interface (names, parameters, types, constants). A body change keeps that interface the same, so the specification stays VALID and its dependents are not invalidated. A specification change (a signature, a new or removed element, a changed constant) changes the interface, so Oracle marks the dependent objects INVALID and they still match.



