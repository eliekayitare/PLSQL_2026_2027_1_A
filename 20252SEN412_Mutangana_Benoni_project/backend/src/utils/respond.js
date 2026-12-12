// Shared error responder for controllers and routes.
// Errors raised by the PL/SQL packages (DbError) carry their own HTTP status and message;
// everything else is logged and answered with the caller's fallback.
export const sendError = (res, error, fallbackStatus, fallbackMessage, label = 'Request') => {
  if (error?.isDbError) {
    return res.status(error.status).json({ success: false, message: error.message });
  }
  console.error(`${label} error:`, error);
  return res.status(fallbackStatus).json({ success: false, message: fallbackMessage });
};

export default sendError;
