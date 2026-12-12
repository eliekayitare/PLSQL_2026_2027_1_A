import * as User from '../models/User.js';
import {
  createTokenResponse,
  generatePasswordResetToken,
  generateEmailVerificationToken,
  hashToken,
  validatePasswordStrength,
  verifyRefreshToken
} from '../utils/auth.js';
import { sendEmail } from '../utils/email.js';
import { sendError } from '../utils/respond.js';

const isEmailEnabled = () => String(process.env.EMAIL_ENABLED).toLowerCase() === 'true';

// @desc    Register new user
// @route   POST /api/auth/register
// @access  Public
export const register = async (req, res) => {
  try {
    const {
      firstName,
      lastName,
      email,
      password,
      role = 'student',
      academicLevel,
      institution
    } = req.body;

    const passwordValidation = validatePasswordStrength(password);
    if (!passwordValidation.isValid) {
      return res.status(400).json({ success: false, message: 'Password does not meet requirements', errors: passwordValidation.errors });
    }
    if (!firstName || !lastName || !email) {
      return res.status(400).json({ success: false, message: 'First name, last name and email are required' });
    }

    const { verificationToken, hashedToken, expiresAt } = generateEmailVerificationToken();

    // pkg_users.register_user also creates the progress row and the "Complete Profile" goal,
    // and rejects roles other than student/teacher.
    const user = await User.register({
      firstName,
      lastName,
      email,
      password,
      role,
      academicLevel,
      institution,
      verifyToken: hashedToken,
      verifyExpire: expiresAt
    });

    // Send verification email only if enabled
    if (isEmailEnabled()) {
      try {
        const verificationUrl = `${process.env.FRONTEND_URL}/verify-email?token=${verificationToken}`;
        await sendEmail({ to: user.email, subject: 'Verify Your Email - Revision Assistant', template: 'emailVerification', data: { firstName: user.firstName, verificationUrl } });
      } catch (emailError) {
        // Non-blocking
      }
    }

    const tokenResponse = createTokenResponse(user);

    res.status(201).json({ success: true, message: 'Registration successful', data: tokenResponse });
  } catch (error) {
    sendError(res, error, 500, 'Server error during registration', 'Register');
  }
};

// @desc    Login user
// @route   POST /api/auth/login
// @access  Private
export const login = async (req, res) => {
  try {
    const { email, password, rememberMe = false } = req.body;
    if (!email || !password) {
      return res.status(400).json({ success: false, message: 'Please provide email and password' });
    }

    const user = await User.findAuthByEmail(email);
    if (!user) {
      return res.status(401).json({ success: false, message: 'Invalid email or password' });
    }
    if (user.isLocked) {
      return res.status(423).json({ success: false, message: 'Account temporarily locked due to too many failed login attempts', lockUntil: user.lockUntil });
    }

    const isPasswordMatch = await User.matchPassword(password, user.passwordHash);
    if (!isPasswordMatch) {
      await User.recordLoginFailure(user._id);
      return res.status(401).json({ success: false, message: 'Invalid email or password' });
    }
    if (!user.isActive) {
      return res.status(401).json({ success: false, message: 'Account is deactivated. Please contact support.' });
    }

    await User.recordLoginSuccess(user._id);
    delete user.passwordHash;

    const tokenResponse = createTokenResponse(user);
    if (rememberMe) {
      const cookieOptions = { httpOnly: true, secure: process.env.NODE_ENV === 'production', sameSite: 'strict', maxAge: 30 * 24 * 60 * 60 * 1000 };
      res.cookie('refreshToken', tokenResponse.refreshToken, cookieOptions);
    }
    res.status(200).json({ success: true, message: 'Login successful', data: tokenResponse });
  } catch (error) {
    sendError(res, error, 500, 'Server error during login', 'Login');
  }
};

// @desc    Logout user
// @route   POST /api/auth/logout
// @access  Private
export const logout = async (req, res) => {
  try {
    res.clearCookie('refreshToken');
    res.status(200).json({ success: true, message: 'Logged out successfully' });
  } catch (error) {
    console.error('Logout error:', error);
    res.status(500).json({ success: false, message: 'Server error during logout' });
  }
};

// @desc    Get current user profile
// @route   GET /api/auth/me
// @access  Private
export const getMe = async (req, res) => {
  try {
    const user = await User.getMe(req.user._id);
    res.status(200).json({ success: true, data: user });
  } catch (error) {
    sendError(res, error, 500, 'Server error fetching user profile', 'Get me');
  }
};

// @desc    Refresh access token
// @route   POST /api/auth/refresh
// @access  Public
export const refreshToken = async (req, res) => {
  try {
    const { refreshToken: tokenFromBody } = req.body;
    const tokenFromCookie = req.cookies?.refreshToken;
    const token = tokenFromBody || tokenFromCookie;

    if (!token) {
      return res.status(401).json({ success: false, message: 'Refresh token not provided' });
    }

    const decoded = verifyRefreshToken(token);
    const user = await User.getSessionUser(decoded.id);

    if (!user || !user.isActive) {
      return res.status(401).json({ success: false, message: 'Invalid refresh token' });
    }

    const tokenResponse = createTokenResponse(user);
    res.status(200).json({ success: true, message: 'Token refreshed successfully', data: tokenResponse });
  } catch (error) {
    console.error('Refresh token error:', error.message);
    res.status(401).json({ success: false, message: 'Invalid refresh token' });
  }
};

// @desc    Verify email address
// @route   GET /api/auth/verify-email/:token
// @access  Public
export const verifyEmail = async (req, res) => {
  try {
    // Raises "Invalid or expired verification token" (400) when nothing matches
    await User.verifyEmail(hashToken(req.params.token));
    res.status(200).json({ success: true, message: 'Email verified successfully' });
  } catch (error) {
    sendError(res, error, 500, 'Server error during email verification', 'Email verification');
  }
};

// @desc    Resend email verification (no-op if email disabled)
// @route   POST /api/auth/resend-verification
// @access  Private
export const resendVerification = async (req, res) => {
  try {
    const user = req.user;
    if (user.isVerified || !isEmailEnabled()) {
      return res.status(200).json({ success: true, message: 'Email sending disabled or already verified' });
    }
    const { verificationToken, hashedToken, expiresAt } = generateEmailVerificationToken();
    await User.setVerificationToken(user._id, hashedToken, expiresAt);
    const verificationUrl = `${process.env.FRONTEND_URL}/verify-email?token=${verificationToken}`;
    await sendEmail({ to: user.email, subject: 'Verify Your Email - Revision Assistant', template: 'emailVerification', data: { firstName: user.firstName, verificationUrl } });
    res.status(200).json({ success: true, message: 'Verification email sent successfully' });
  } catch (error) {
    sendError(res, error, 500, 'Server error sending verification email', 'Resend verification');
  }
};

// @desc    Forgot password (no-op if email disabled)
// @route   POST /api/auth/forgot-password
// @access  Public
export const forgotPassword = async (req, res) => {
  try {
    const { email } = req.body;
    if (!email) {
      return res.status(400).json({ success: false, message: 'Email is required' });
    }
    const user = await User.findAuthByEmail(email);
    const genericReply = { success: true, message: 'If that email is registered, a reset link has been sent.' };
    if (!user) return res.status(200).json(genericReply);
    if (!isEmailEnabled()) return res.status(200).json(genericReply);

    const { resetToken, hashedToken, expiresAt } = generatePasswordResetToken();
    await User.setResetToken(user._id, hashedToken, expiresAt);

    const resetUrl = `${process.env.FRONTEND_URL}/reset-password?token=${resetToken}`;
    await sendEmail({ to: user.email, subject: 'Password Reset Request - Revision Assistant', template: 'passwordReset', data: { firstName: user.firstName, resetUrl } });
    res.status(200).json(genericReply);
  } catch (error) {
    sendError(res, error, 500, 'Server error sending password reset email', 'Forgot password');
  }
};

// @desc    Reset password
// @route   PUT /api/auth/reset-password/:token
// @access  Public
export const resetPassword = async (req, res) => {
  try {
    const { password } = req.body;

    const passwordValidation = validatePasswordStrength(password);
    if (!passwordValidation.isValid) {
      return res.status(400).json({ success: false, message: 'Password does not meet requirements', errors: passwordValidation.errors });
    }

    // Raises "Invalid or expired reset token" (400); also clears login attempts and the lock
    await User.resetPassword(hashToken(req.params.token), password);

    res.status(200).json({ success: true, message: 'Password reset successfully' });
  } catch (error) {
    sendError(res, error, 500, 'Server error during password reset', 'Reset password');
  }
};

// @desc    Change password
// @route   PUT /api/auth/change-password
// @access  Private
export const changePassword = async (req, res) => {
  try {
    const { currentPassword, newPassword } = req.body;

    const account = await User.findAuthByEmail(req.user.email);
    const isCurrentPasswordCorrect = account && currentPassword
      ? await User.matchPassword(currentPassword, account.passwordHash)
      : false;

    if (!isCurrentPasswordCorrect) {
      return res.status(400).json({ success: false, message: 'Current password is incorrect' });
    }

    const passwordValidation = validatePasswordStrength(newPassword);
    if (!passwordValidation.isValid) {
      return res.status(400).json({ success: false, message: 'New password does not meet requirements', errors: passwordValidation.errors });
    }

    await User.changePassword(req.user._id, newPassword);

    res.status(200).json({ success: true, message: 'Password changed successfully' });
  } catch (error) {
    sendError(res, error, 500, 'Server error during password change', 'Change password');
  }
};

export default {
  register,
  login,
  logout,
  getMe,
  refreshToken,
  verifyEmail,
  resendVerification,
  forgotPassword,
  resetPassword,
  changePassword
};
