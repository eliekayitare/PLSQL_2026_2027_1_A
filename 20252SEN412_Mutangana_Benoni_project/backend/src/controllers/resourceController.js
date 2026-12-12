import * as Resource from '../models/Resource.js';
import { sendError } from '../utils/respond.js';

// @desc    Get all resources with filters and search
// @route   GET /api/resources
// @access  Private
export const getResources = async (req, res) => {
  try {
    const { search, subject, type, level, category, page = 1, limit = 20, sort = '-createdAt' } = req.query;
    const data = await Resource.list({ search, subject, type, level, category, page, limit, sort });
    res.json({ success: true, data });
  } catch (error) {
    sendError(res, error, 500, 'Failed to fetch resources', 'Get resources');
  }
};

// @desc    Get single resource (counts a view)
// @route   GET /api/resources/:id
// @access  Private
export const getResource = async (req, res) => {
  try {
    const resource = await Resource.get(req.params.id);
    res.json({ success: true, data: resource });
  } catch (error) {
    sendError(res, error, 500, 'Failed to fetch resource', 'Get resource');
  }
};

// @desc    Create new resource
// @route   POST /api/resources
// @access  Private
export const createResource = async (req, res) => {
  try {
    const resource = await Resource.create(req.user._id, req.body);
    res.status(201).json({ success: true, message: 'Resource created successfully', data: resource });
  } catch (error) {
    sendError(res, error, 400, error.message || 'Failed to create resource', 'Create resource');
  }
};

// @desc    Update resource (owner only)
// @route   PUT /api/resources/:id
// @access  Private
export const updateResource = async (req, res) => {
  try {
    const resource = await Resource.update(req.params.id, req.user._id, req.body);
    res.json({ success: true, message: 'Resource updated successfully', data: resource });
  } catch (error) {
    sendError(res, error, 400, 'Failed to update resource', 'Update resource');
  }
};

// @desc    Delete resource (owner only)
// @route   DELETE /api/resources/:id
// @access  Private
export const deleteResource = async (req, res) => {
  try {
    await Resource.remove(req.params.id, req.user._id);
    res.json({ success: true, message: 'Resource deleted successfully' });
  } catch (error) {
    sendError(res, error, 500, 'Failed to delete resource', 'Delete resource');
  }
};

// @desc    Add rating to resource
// @route   POST /api/resources/:id/ratings
// @access  Private
export const addRating = async (req, res) => {
  try {
    const { rating, review } = req.body;

    if (!rating || rating < 1 || rating > 5) {
      return res.status(400).json({ success: false, message: 'Rating must be between 1 and 5' });
    }

    const resource = await Resource.addRating(req.params.id, req.user._id, rating, review);
    res.json({ success: true, message: 'Rating added successfully', data: resource });
  } catch (error) {
    sendError(res, error, 400, 'Failed to add rating', 'Add rating');
  }
};

// @desc    Toggle bookmark
// @route   POST /api/resources/:id/bookmark
// @access  Private
export const toggleBookmark = async (req, res) => {
  try {
    const result = await Resource.toggleBookmark(req.params.id, req.user._id);
    res.json({
      success: true,
      message: result.isBookmarked ? 'Bookmark added' : 'Bookmark removed',
      data: { isBookmarked: result.isBookmarked }
    });
  } catch (error) {
    sendError(res, error, 500, 'Failed to toggle bookmark', 'Toggle bookmark');
  }
};

// @desc    Increment download count
// @route   POST /api/resources/:id/download
// @access  Private
export const recordDownload = async (req, res) => {
  try {
    await Resource.recordDownload(req.params.id);
    res.json({ success: true, message: 'Download recorded' });
  } catch (error) {
    sendError(res, error, 500, 'Failed to record download', 'Record download');
  }
};
