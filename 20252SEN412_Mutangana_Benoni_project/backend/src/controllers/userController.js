import * as User from '../models/User.js';
import { sendError } from '../utils/respond.js';

// @desc    Get all users (admin/manager only)
// @route   GET /api/users
// @access  Private (Admin/Manager)
export const getUsers = async (req, res) => {
  try {
    const { page = 1, limit = 10, search, role, isActive, sortBy = 'createdAt', sortOrder = 'desc' } = req.query;

    const users = await User.list({ search, role, isActive, sortBy, sortOrder, page, limit });

    res.status(200).json({ success: true, data: users });
  } catch (error) {
    sendError(res, error, 500, 'Server error fetching users', 'Get users');
  }
};

// @desc    Get user profile
// @route   GET /api/users/:id
// @access  Private (Self/Admin/Manager)
export const getUserProfile = async (req, res) => {
  try {
    // Includes the user's progress document
    const user = await User.getProfile(req.params.id);
    res.status(200).json({ success: true, data: user });
  } catch (error) {
    sendError(res, error, 500, 'Server error fetching user profile', 'Get user profile');
  }
};

// @desc    Update user profile
// @route   PUT /api/users/:id
// @access  Private (Self/Admin)
export const updateUserProfile = async (req, res) => {
  try {
    // Only whitelisted columns change (name, phone, bio, avatar, academic info and profile JSON keys);
    // email, role, permissions, isActive, isVerified and the password are never touched here.
    const user = await User.updateProfile(req.params.id, req.body);
    res.status(200).json({ success: true, message: 'Profile updated successfully', data: user });
  } catch (error) {
    sendError(res, error, 500, 'Server error updating profile', 'Update user profile');
  }
};

// @desc    Update user learning preferences
// @route   PUT /api/users/:id/preferences
// @access  Private (Self)
export const updateLearningPreferences = async (req, res) => {
  try {
    const user = await User.updatePreferences(req.params.id, req.body);
    res.status(200).json({ success: true, message: 'Learning preferences updated successfully', data: user });
  } catch (error) {
    sendError(res, error, 500, 'Server error updating learning preferences', 'Update learning preferences');
  }
};

// @desc    Get user statistics
// @route   GET /api/users/:id/stats
// @access  Private (Self/Admin/Manager)
export const getUserStatistics = async (req, res) => {
  try {
    const stats = await User.getStatistics(req.params.id);
    res.status(200).json({ success: true, data: stats });
  } catch (error) {
    sendError(res, error, 500, 'Server error fetching user statistics', 'Get user statistics');
  }
};

// @desc    Update user role (admin only)
// @route   PUT /api/users/:id/role
// @access  Private (Admin only)
export const updateUserRole = async (req, res) => {
  try {
    const { role, permissions } = req.body;

    if (!['student', 'teacher', 'manager', 'admin'].includes(role)) {
      return res.status(400).json({ success: false, message: 'Invalid role' });
    }

    const user = await User.setRole(req.params.id, role, permissions);
    res.status(200).json({ success: true, message: 'User role updated successfully', data: user });
  } catch (error) {
    sendError(res, error, 500, 'Server error updating user role', 'Update user role');
  }
};

// @desc    Deactivate/Activate user account (admin only)
// @route   PUT /api/users/:id/status
// @access  Private (Admin only)
export const updateUserStatus = async (req, res) => {
  try {
    const { isActive } = req.body;

    if (typeof isActive !== 'boolean') {
      return res.status(400).json({ success: false, message: 'isActive must be true or false' });
    }

    const user = await User.setStatus(req.params.id, isActive);
    res.status(200).json({
      success: true,
      message: `User account ${isActive ? 'activated' : 'deactivated'} successfully`,
      data: user
    });
  } catch (error) {
    sendError(res, error, 500, 'Server error updating user status', 'Update user status');
  }
};

// @desc    Search users
// @route   GET /api/users/search
// @access  Private
export const searchUsers = async (req, res) => {
  try {
    const { q, role, limit = 10 } = req.query;

    if (!q || q.length < 2) {
      return res.status(400).json({ success: false, message: 'Search query must be at least 2 characters' });
    }

    const users = await User.search(q, role, limit);
    res.status(200).json({ success: true, data: users });
  } catch (error) {
    sendError(res, error, 500, 'Server error searching users', 'Search users');
  }
};

// @desc    Add friend/connection
// @route   POST /api/users/:id/friends
// @access  Private
export const addFriend = async (req, res) => {
  try {
    const { id } = req.params; // Friend's ID

    if (id === String(req.user._id)) {
      return res.status(400).json({ success: false, message: 'Cannot add yourself as a friend' });
    }

    // Raises 404 for an unknown user and 400 for "Already friends" / "Friend request already sent"
    await User.addFriend(req.user._id, id);

    res.status(200).json({ success: true, message: 'Friend request sent successfully' });
  } catch (error) {
    sendError(res, error, 500, 'Server error sending friend request', 'Add friend');
  }
};

export default {
  getUsers,
  getUserProfile,
  updateUserProfile,
  updateLearningPreferences,
  getUserStatistics,
  updateUserRole,
  updateUserStatus,
  searchUsers,
  addFriend
};
