import express from 'express';
import { body, query } from 'express-validator';
import { protect, authorize } from '../middleware/authMiddleware.js';
import { validate } from '../middleware/validateMiddleware.js';
import * as Admin from '../models/Admin.js';
import { sendError } from '../utils/respond.js';

const router = express.Router();
router.use(protect, authorize('admin')); // pkg_admin checks the role again in the database

const handle = (fn, fallback, label, status = 200, message = 'OK') => async (req, res) => {
  try {
    const data = await fn(req);
    res.status(status).json({ success: true, message, data });
  } catch (e) {
    sendError(res, e, 500, fallback, label);
  }
};

const kindOk = (v) => ['pathway', 'programme'].includes(v);

router.get('/overview', handle((req) => Admin.overview(req.user._id), 'Failed to load overview', 'Admin overview'));
router.get('/users', handle((req) => Admin.listUsers(req.user._id, req.query), 'Failed to load users', 'Admin users'));

router.put(
  '/users/:id/role',
  [body('role').isIn(['student', 'teacher', 'manager', 'admin'])],
  validate,
  handle((req) => Admin.setRole(req.user._id, req.params.id, req.body.role), 'Failed to change role', 'Set role', 200, 'Role updated')
);
router.put(
  '/users/:id/active',
  [body('active').isBoolean()],
  validate,
  handle((req) => Admin.setActive(req.user._id, req.params.id, req.body.active === true || req.body.active === 'true'), 'Failed to change account status', 'Set active', 200, 'Account updated')
);

router.get('/audit', handle((req) => Admin.listAudit(req.user._id, req.query.table), 'Failed to load activity log', 'Admin audit'));

router.get('/criteria/:kind', handle((req) => {
  if (!kindOk(req.params.kind)) throw Object.assign(new Error('kind must be pathway or programme'), { status: 400 });
  return Admin.listCriteria(req.user._id, req.params.kind);
}, 'Failed to load criteria', 'Admin criteria'));

router.put(
  '/criteria/:kind/:id/requirements',
  [body('subject').isLength({ min: 2, max: 100 }), body('minMark').isFloat({ min: 0, max: 100 }), body('weight').optional({ values: 'falsy' }).isFloat({ min: 0.1, max: 9.9 })],
  validate,
  handle((req) => Admin.saveRequirement(req.user._id, req.params.kind, req.params.id, req.body), 'Failed to save requirement', 'Save requirement', 200, 'Requirement saved')
);
router.delete(
  '/criteria/:kind/:id/requirements',
  [query('subject').isLength({ min: 2, max: 100 })],
  validate,
  handle((req) => Admin.deleteRequirement(req.user._id, req.params.kind, req.params.id, req.query.subject), 'Failed to delete requirement', 'Delete requirement', 200, 'Requirement removed')
);
router.put(
  '/criteria/:kind/:id',
  [body('minAverage').optional({ values: 'null' }).isFloat({ min: 0, max: 100 }), body('sourceNote').optional().isLength({ max: 300 })],
  validate,
  handle((req) => Admin.updateTarget(req.user._id, req.params.kind, req.params.id, req.body), 'Failed to update entry', 'Update criteria', 200, 'Saved')
);

export default router;
