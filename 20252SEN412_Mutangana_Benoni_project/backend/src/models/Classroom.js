import { callJson, callVoid, jsonClob } from '../config/database.js';

// Data access for classrooms (pkg_classrooms, database/08_pkg_teaching.sql).

export const list = (teacherId) => callJson('pkg_classrooms.list_classrooms', { p_teacher_id: teacherId });

export const create = (teacherId, { name, subject, students }) =>
  callJson('pkg_classrooms.create_classroom', {
    p_teacher_id: teacherId,
    p_name: name,
    p_subject: subject,
    p_students: Array.isArray(students) ? jsonClob(students.map(String)) : null
  });

export const update = (id, teacherId, { name, subject, students }) =>
  callJson('pkg_classrooms.update_classroom', {
    p_id: id,
    p_teacher_id: teacherId,
    p_name: name,
    p_subject: subject,
    p_students: Array.isArray(students) ? jsonClob(students.map(String)) : null
  });

export const remove = (id, teacherId) => callVoid('pkg_classrooms.delete_classroom', { p_id: id, p_teacher_id: teacherId });

export default { list, create, update, remove };
