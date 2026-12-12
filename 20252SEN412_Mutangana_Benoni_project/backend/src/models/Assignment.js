import { callJson } from '../config/database.js';

// Data access for assignments (pkg_classrooms, database/08_pkg_teaching.sql).
// Both calls require the classroom to belong to the calling teacher.

export const listForClassroom = (classroomId, teacherId) =>
  callJson('pkg_classrooms.list_assignments', { p_classroom_id: classroomId, p_teacher_id: teacherId });

export const create = (classroomId, teacherId, { title, description, dueDate, rubric }) =>
  callJson('pkg_classrooms.create_assignment', {
    p_classroom_id: classroomId,
    p_teacher_id: teacherId,
    p_title: title,
    p_description: description,
    p_due_date: dueDate ? new Date(dueDate) : null,
    p_rubric_id: rubric
  });

export default { listForClassroom, create };
