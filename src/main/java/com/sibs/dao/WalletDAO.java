package com.sibs.dao;
 
import com.sibs.model.User;
 
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.sql.*;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
 
/**
 * Handles:
 *  - Punch in / punch out (delivery_attendance)
 *  - Online / offline flag (users.is_online, users.punched_in_at)
 *  - Wallet credits and debits (wallet_transactions + users.wallet_balance)
 *  - 70% delivery-charge credit after successful delivery
 *  - COD cash debit: deducts collected cash from wallet
 *  - Auto-offline check before pickup when wallet < COD order amount
 */
public class WalletDAO {
 
    // Percentage of delivery charge credited to the staff member
    private static final BigDecimal STAFF_CREDIT_PCT = new BigDecimal("0.70");
 
    // ================================================================
    // PUNCH IN
    // ================================================================
    /**
     * Records a punch-in for today. Creates an open attendance row and
     * sets is_online = 1.  Does nothing if staff is already punched in.
     *
     * @return true  if punch-in succeeded
     *         false if staff was already online (already punched in)
     */
    public boolean punchIn(int staffId) throws SQLException {
        try (Connection conn = DBConnection.getConnection()) {
            conn.setAutoCommit(false);
            try {
                // Check for an already-open attendance row for TODAY
                // (don't just check is_online — forceOffline may have cleared that
                //  without closing the attendance row, or vice versa)
                boolean hasOpenRow = false;
                try (PreparedStatement ps = conn.prepareStatement(
                        "SELECT COUNT(*) FROM delivery_attendance " +
                        "WHERE staff_id = ? AND work_date = CURDATE() AND punch_out IS NULL")) {
                    ps.setInt(1, staffId);
                    ResultSet rs = ps.executeQuery();
                    if (rs.next()) hasOpenRow = rs.getInt(1) > 0;
                }

                if (hasOpenRow) {
                    // Already has an open row — just ensure status is ONLINE
                    try (PreparedStatement ps = conn.prepareStatement(
                            "UPDATE users SET is_online=1, punched_in_at=COALESCE(punched_in_at,NOW()), " +
                            "status='ONLINE' WHERE id=?")) {
                        ps.setInt(1, staffId);
                        ps.executeUpdate();
                    }
                    conn.commit();
                    return false; // not a fresh punch-in
                }

                // Insert new attendance row
                try (PreparedStatement ps = conn.prepareStatement(
                        "INSERT INTO delivery_attendance (staff_id, punch_in, work_date) " +
                        "VALUES (?, NOW(), CURDATE())")) {
                    ps.setInt(1, staffId);
                    ps.executeUpdate();
                }

                // Mark user online
                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE users SET is_online=1, punched_in_at=NOW(), status='ONLINE' WHERE id=?")) {
                    ps.setInt(1, staffId);
                    ps.executeUpdate();
                }

                conn.commit();
                return true;
            } catch (SQLException e) {
                conn.rollback();
                throw e;
            } finally {
                conn.setAutoCommit(true);
            }
        }
    }
    // ================================================================
    // PUNCH OUT
    // ================================================================
    /**
     * Closes the open attendance row, calculates hours_worked, and
     * marks is_online = 0.
     *
     * @return hours worked in this session (or 0 if not punched in)
     */
    public BigDecimal punchOut(int staffId) throws SQLException {
        if (!isOnline(staffId)) return BigDecimal.ZERO;

        try (Connection conn = DBConnection.getConnection()) {
            conn.setAutoCommit(false);
            BigDecimal hours = BigDecimal.ZERO;
            try {
                // Use DB-side TIMESTAMPDIFF — avoids Java clock vs DB clock mismatch
                // and gives the correct delta between punch_in and NOW()
                String updAtt =
                    "UPDATE delivery_attendance " +
                    "SET punch_out = NOW(), " +
                    "    hours_worked = LEAST(" +                      // ← cap at 24 hrs
                    "        ROUND(TIMESTAMPDIFF(SECOND, punch_in, NOW()) / 3600.0, 2), " +
                    "        24.00) " +
                    "WHERE staff_id = ? AND punch_out IS NULL " +
                    "ORDER BY punch_in DESC LIMIT 1";

                try (PreparedStatement ps = conn.prepareStatement(updAtt)) {
                    ps.setInt(1, staffId);
                    ps.executeUpdate();
                }

                // Read back what was actually stored
                String selSql =
                    "SELECT hours_worked FROM delivery_attendance " +
                    "WHERE staff_id = ? AND punch_out IS NOT NULL " +
                    "ORDER BY punch_out DESC LIMIT 1";
                try (PreparedStatement ps = conn.prepareStatement(selSql)) {
                    ps.setInt(1, staffId);
                    ResultSet rs = ps.executeQuery();
                    if (rs.next() && rs.getBigDecimal("hours_worked") != null)
                        hours = rs.getBigDecimal("hours_worked");
                }

                // Mark user offline
                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE users SET is_online=0, punched_in_at=NULL, status='OFFLINE' WHERE id=?")) {
                    ps.setInt(1, staffId);
                    ps.executeUpdate();
                }

                conn.commit();
                return hours;
            } catch (SQLException e) {
                conn.rollback();
                throw e;
            } finally {
                conn.setAutoCommit(true);
            }
        }
    }
    private void addToWallet(int staffId, BigDecimal amount, String type,
                             Integer refId, String note) throws SQLException {
        try (Connection conn = DBConnection.getConnection()) {
            conn.setAutoCommit(false);
            try {
                // Lock the user row for update
                BigDecimal newBal;
                String selSql = "SELECT wallet_balance FROM users WHERE id = ? FOR UPDATE";
                try (PreparedStatement ps = conn.prepareStatement(selSql)) {
                    ps.setInt(1, staffId);
                    try (ResultSet rs = ps.executeQuery()) {
                        newBal = rs.next() ? rs.getBigDecimal("wallet_balance") : BigDecimal.ZERO;
                    }
                }
                newBal = newBal.add(amount).setScale(2, RoundingMode.HALF_UP);
 
                String updSql = "UPDATE users SET wallet_balance = ? WHERE id = ?";
                try (PreparedStatement ps = conn.prepareStatement(updSql)) {
                    ps.setBigDecimal(1, newBal);
                    ps.setInt(2, staffId);
                    ps.executeUpdate();
                }
                insertTxn(conn, staffId, type, amount, newBal, refId, note);
                conn.commit();
            } catch (SQLException e) {
                conn.rollback(); throw e;
            } finally {
                conn.setAutoCommit(true);
            }
        }
    }
    // ================================================================
    // IS ONLINE?
    // ================================================================
    public boolean isOnline(int staffId) throws SQLException {
        String sql = "SELECT status FROM users WHERE id = ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, staffId);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) return false;
                String s = rs.getString("status");
                return "ONLINE".equalsIgnoreCase(s) || "BREAK".equalsIgnoreCase(s);
            }
        }
    }
 
    // ================================================================
    // GET WALLET BALANCE
    // ================================================================
    public BigDecimal getWalletBalance(int staffId) throws SQLException {
        String sql = "SELECT wallet_balance FROM users WHERE id = ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, staffId);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? rs.getBigDecimal("wallet_balance") : BigDecimal.ZERO;
            }
        }
    }
 
    // ================================================================
    // CREDIT WALLET — 70% of delivery charge (called after delivery)
    // ================================================================
    /**
     * Credits 70% of the delivery charge to the staff's wallet.
     * Should be called from DeliveryDAO.verifyOtpAndDeliver() for
     * ONLINE-PAID and COD-QR deliveries.
     *
     * @param staffId        the delivery staff user id
     * @param deliveryCharge the full delivery charge stored on the bill
     * @param assignmentId   for reference in the ledger
     */
    public void creditDeliveryCharge(int staffId, BigDecimal deliveryCharge, int assignmentId)
            throws SQLException {
        if (deliveryCharge == null || deliveryCharge.compareTo(BigDecimal.ZERO) <= 0) return;

        BigDecimal credit = deliveryCharge.multiply(STAFF_CREDIT_PCT)
                                          .setScale(2, RoundingMode.HALF_UP);

        // Credit wallet FIRST
        addToWallet(staffId, credit, "DELIVERY_CREDIT", assignmentId,
                    "70% delivery charge credit for assignment #" + assignmentId);

        // THEN read the updated balance for the email
        try {
            String emailSql = "SELECT email, first_name, wallet_balance FROM users WHERE id=?";
            try (Connection conn = DBConnection.getConnection();
                 PreparedStatement ps = conn.prepareStatement(emailSql)) {
                ps.setInt(1, staffId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (rs.next()) {
                        String email      = rs.getString("email");
                        String firstName  = rs.getString("first_name");
                        BigDecimal newBal = rs.getBigDecimal("wallet_balance");
                        if (email != null && !email.isBlank()) {
                            final String fe     = email;
                            final String fn     = firstName;
                            final BigDecimal fc = credit;
                            final BigDecimal fb = newBal;
                            final int fa        = assignmentId;
                            new Thread(() ->
                                EmailService.sendWalletCreditNotification(fe, fn, fc, fb, fa)
                            ).start();
                        }
                    }
                }
            }
        } catch (Exception ignored) {}
    }/**
     * Force-debits COD cash even if balance goes negative.
     * Used as a fallback when wallet check passed at pickup but
     * balance dropped by delivery time.
     */
    public boolean debitCodCash(int staffId, BigDecimal cashAmount, int assignmentId)
            throws SQLException {
        BigDecimal balance = getWalletBalance(staffId);
        System.out.println("DEBUG debitCodCash: staffId=" + staffId 
                + " cashAmount=" + cashAmount 
                + " currentBalance=" + balance
                + " sufficient=" + (balance.compareTo(cashAmount) >= 0));
        if (balance.compareTo(cashAmount) < 0) return false;

        deductFromWallet(staffId, cashAmount, "COD_DEBIT", assignmentId,
                         "COD cash collected for assignment #" + assignmentId);
        return true;
    }

    // ADD THIS RIGHT HERE ↓
    public void forceDebitCodCash(int staffId, BigDecimal cashAmount, int assignmentId)
            throws SQLException {
        deductFromWallet(staffId, cashAmount, "COD_DEBIT", assignmentId,
                         "COD cash force-debit for assignment #" + assignmentId);
    }
 
    // ================================================================
    // CHECK IF WALLET IS SUFFICIENT BEFORE PICKUP
    // ================================================================
    /**
     * Returns true if the staff's wallet balance is >= the COD order
     * grand total (meaning they can safely accept and carry the order).
     * If false the caller should auto-offline the staff before pickup.
     */
    public boolean isWalletSufficientForCod(int staffId, BigDecimal codAmount)
            throws SQLException {
        BigDecimal balance = getWalletBalance(staffId);
        return balance.compareTo(codAmount) >= 0;
    }
 
    /**
     * Auto-offline: marks the staff offline (without punch-out record
     * so hours are not affected) and returns the current wallet balance.
     * Called when wallet < COD amount before pickup.
     */
    public BigDecimal autoOfflineForLowWallet(int staffId) throws SQLException {
        String sql = "UPDATE users SET is_online=0, status='OFFLINE' WHERE id=?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, staffId);
            ps.executeUpdate();
        }
        return getWalletBalance(staffId);
    }
    // ================================================================
    // ADMIN: MANUAL CREDIT / DEBIT
    // ================================================================
    public void adminCredit(int staffId, BigDecimal amount, String note) throws SQLException {
        addToWallet(staffId, amount, "MANUAL_CREDIT", null, note);
    }
 
    public boolean adminDebit(int staffId, BigDecimal amount, String note) throws SQLException {
        BigDecimal balance = getWalletBalance(staffId);
        if (balance.compareTo(amount) < 0) return false;
        deductFromWallet(staffId, amount, "MANUAL_DEBIT", null, note);
        return true;
    }
 
    // ================================================================
    // GET ATTENDANCE HISTORY (for admin view)
    // ================================================================
    /**
     * Returns list of attendance rows for a staff member or all staff.
     * Each map has: staff_id, staff_name, work_date, punch_in, punch_out, hours_worked.
     *
     * @param staffId pass 0 to fetch for all delivery staff
     */
    public List<Map<String, Object>> getAttendance(int staffId, LocalDate from, LocalDate to)
            throws SQLException {
        StringBuilder sb = new StringBuilder(
            "SELECT da.attendance_id, da.staff_id, " +
            "       CONCAT(u.first_name,' ',COALESCE(u.last_name,'')) AS staff_name, " +
            "       da.work_date, da.punch_in, da.punch_out, da.hours_worked " +
            "FROM delivery_attendance da " +
            "JOIN users u ON u.id = da.staff_id " +
            "WHERE u.role = 'delivery_staff' "
        );
        if (staffId > 0) sb.append("AND da.staff_id = ? ");
        if (from != null) sb.append("AND da.work_date >= ? ");
        if (to   != null) sb.append("AND da.work_date <= ? ");
        sb.append("ORDER BY da.work_date DESC, da.punch_in DESC");
 
        List<Map<String, Object>> rows = new ArrayList<>();
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sb.toString())) {
            int idx = 1;
            if (staffId > 0) ps.setInt(idx++, staffId);
            if (from != null) ps.setDate(idx++, Date.valueOf(from));
            if (to   != null) ps.setDate(idx,   Date.valueOf(to));
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    Map<String, Object> row = new LinkedHashMap<>();
                    row.put("attendance_id", rs.getInt("attendance_id"));
                    row.put("staff_id",      rs.getInt("staff_id"));
                    row.put("staff_name",    rs.getString("staff_name"));
                    row.put("work_date",     rs.getDate("work_date"));
                    row.put("punch_in",      rs.getTimestamp("punch_in"));
                    row.put("punch_out",     rs.getTimestamp("punch_out"));
                    row.put("hours_worked",  rs.getBigDecimal("hours_worked"));
                    rows.add(row);
                }
            }
        }
        return rows;
    }
 
    // ================================================================
    // GET WALLET TRANSACTIONS (for staff view)
    // ================================================================
    public List<Map<String, Object>> getWalletHistory(int staffId, int limit)
            throws SQLException {
        String sql = "SELECT txn_id, txn_type, amount, balance_after, reference_id, note, created_at " +
                     "FROM staff_wallet_transactions WHERE staff_id = ? " +
                     "ORDER BY created_at DESC LIMIT ?";
        List<Map<String, Object>> rows = new ArrayList<>();
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, staffId);
            ps.setInt(2, limit);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    Map<String, Object> row = new LinkedHashMap<>();
                    row.put("txn_id",       rs.getInt("txn_id"));
                    row.put("txn_type",     rs.getString("txn_type"));
                    row.put("amount",       rs.getBigDecimal("amount"));
                    row.put("balance_after",rs.getBigDecimal("balance_after"));
                    row.put("reference_id", rs.getObject("reference_id"));
                    row.put("note",         rs.getString("note"));
                    row.put("created_at",   rs.getTimestamp("created_at"));
                    rows.add(row);
                }
            }
        }
        return rows;
    }
 
    // ================================================================
    // TODAY'S HOURS FOR A STAFF MEMBER (for dashboard)
    // ================================================================
    public BigDecimal getTodayHours(int staffId) throws SQLException {
        String sql = "SELECT COALESCE(SUM(hours_worked), 0) AS hrs " +
                     "FROM delivery_attendance " +
                     "WHERE staff_id = ? AND work_date = CURDATE()";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, staffId);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? rs.getBigDecimal("hrs") : BigDecimal.ZERO;
            }
        }
    }
 
    // ── Private helpers ──────────────────────────────────────────────
 
 
    private void deductFromWallet(int staffId, BigDecimal amount, String type,
                                  Integer refId, String note) throws SQLException {
        try (Connection conn = DBConnection.getConnection()) {
            conn.setAutoCommit(false);
            try {
                BigDecimal newBal;
                String selSql = "SELECT wallet_balance FROM users WHERE id = ? FOR UPDATE";
                try (PreparedStatement ps = conn.prepareStatement(selSql)) {
                    ps.setInt(1, staffId);
                    try (ResultSet rs = ps.executeQuery()) {
                        newBal = rs.next() ? rs.getBigDecimal("wallet_balance") : BigDecimal.ZERO;
                    }
                }
                newBal = newBal.subtract(amount).setScale(2, RoundingMode.HALF_UP);
            
 
                String updSql = "UPDATE users SET wallet_balance = ? WHERE id = ?";
                try (PreparedStatement ps = conn.prepareStatement(updSql)) {
                    ps.setBigDecimal(1, newBal);
                    ps.setInt(2, staffId);
                    ps.executeUpdate();
                }
                insertTxn(conn, staffId, type, amount, newBal, refId, note);
                conn.commit();
            } catch (SQLException e) {
                conn.rollback(); throw e;
            } finally {
                conn.setAutoCommit(true);
            }
        }
    }
 
    private void insertTxn(Connection conn, int staffId, String type, BigDecimal amount,
            BigDecimal balAfter, Integer refId, String note) throws SQLException {
String sql = "INSERT INTO staff_wallet_transactions " +
     "(staff_id, txn_type, amount, balance_after, reference_id, note) " +
     "VALUES (?, ?, ?, ?, ?, ?)";
try (PreparedStatement ps = conn.prepareStatement(sql)) {
ps.setInt(1, staffId);
ps.setString(2, type);
ps.setBigDecimal(3, amount);
ps.setBigDecimal(4, balAfter);
if (refId != null) ps.setInt(5, refId); else ps.setNull(5, Types.INTEGER);
ps.setString(6, note);
ps.executeUpdate();
}

    }
}
 