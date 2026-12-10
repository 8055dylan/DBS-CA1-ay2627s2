// Maps PostgreSQL errors raised by the stored procedures/functions to HTTP
// responses. Validation lives in the database (RAISE EXCEPTION ... USING
// ERRCODE = 'U0xxx'), so the message is shown to the user as-is.
const STATUS_BY_CODE = {
  U0400: 400, // invalid input
  U0403: 403, // not allowed / not the owner
  U0404: 404, // record not found
  U0409: 409, // duplicate
  23505: 409, // unique_violation  (constraint safety net)
  23503: 400, // foreign_key_violation
  23514: 400, // check_violation
  "22P02": 400, // invalid_text_representation (e.g. "abc" passed as an id)
  22003: 400, // numeric_value_out_of_range
  22007: 400, // invalid_datetime_format
  22008: 400, // datetime_field_overflow
};

const handleDbError = (res, err) => {
  const status = STATUS_BY_CODE[err.code];
  if (status) {
    const message = String(err.code).startsWith("U0")
      ? err.message
      : "Invalid input. Please check the values you entered.";
    return res.status(status).json({ success: false, message });
  }
  console.error(err);
  return res.status(500).json({ success: false, message: "Server error. Please try again later." });
};

module.exports = { handleDbError };
