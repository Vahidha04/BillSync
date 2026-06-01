package com.sibs.dao;
 
import com.sibs.model.LeaveRequest;
 
import java.sql.*;
import java.util.ArrayList;
import java.util.List;
 
public class LeaveDAO {
 
    // ════════════════════════════════════════════════════════════════
    //  DDL — call once from a servlet @PostConstruct or startup listener
    // ════════════════════════════════════════════════════════════════
    public static void createTableIfAbsent() {
        String sql =
            "CREATE TABLE IF NOT EXISTS staff_leave_requests (" +
            "  leave_id        INT AUTO_INCREMENT PRIMARY KEY, " +
            "  staff_id        INT NOT NULL, " +
            "  leave_type      ENUM('SICK','CASUAL','EARNED','EMERGENCY','OTHER') NOT NULL, " +
            "  from_date       DATE NOT NULL, " +
            "  to_date         DATE NOT NULL, " +
            "  total_days      INT NOT NULL DEFAULT 1, " +
            "  reason          TEXT NOT NULL, " +
            "  status          ENUM('PENDING','APPROVED','REJECTED') NOT NULL DEFAULT 'PENDING', " +
            "  rejection_reason TEXT, " +
            "  reviewed_by     INT, " +
            "  reviewed_at     DATETIME, " +
            "  applied_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, " +
            "  FOREIGN KEY (staff_id)   REFERENCES users(id) ON DELETE CASCADE, " +
            "  FOREIGN KEY (reviewed_by) REFERENCES users(id) ON DELETE SET NULL" +
            ") ENGINE=InnoDB DEFAULT CHARSET=utf8mb4";
        try (Connection c = DBConnection.getConnection();
             Statement  s = c.createStatement()) {
            s.execute(sql);
        } catch (Exception e) { e.printStackTrace(); }
    }
 
    // ════════════════════════════════════════════════════════════════
    //  APPLY LEAVE  (called by staff)
    // ════════════════════════════════════════════════════════════════
    /**
     * Returns the generated leave_id, or -1 on error.
     */
    public int applyLeave(int staffId, String leaveType,
                          java.sql.Date fromDate, java.sql.Date toDate,
                          String reason) {
        // Calculate working days (simple calendar difference; adjust if needed)
        long diff = (toDate.getTime() - fromDate.getTime()) / (1000L * 60 * 60 * 24);
        int totalDays = (int) diff + 1;
 
        String sql =
            "INSERT INTO staff_leave_requests " +
            "(staff_id, leave_type, from_date, to_date, total_days, reason) " +
            "VALUES (?, ?, ?, ?, ?, ?)";
        try (Connection c = DBConnection.getConnection();
             PreparedStatement ps = c.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS)) {
            ps.setInt   (1, staffId);
            ps.setString(2, leaveType);
            ps.setDate  (3, fromDate);
            ps.setDate  (4, toDate);
            ps.setInt   (5, totalDays);
            ps.setString(6, reason);
            ps.executeUpdate();
            ResultSet keys = ps.getGeneratedKeys();
            if (keys.next()) return keys.getInt(1);
        } catch (Exception e) { e.printStackTrace(); }
        return -1;
    }
 
    // ════════════════════════════════════════════════════════════════
    //  GET HISTORY FOR ONE STAFF MEMBER
    // ════════════════════════════════════════════════════════════════
    public List<LeaveRequest> getByStaff(int staffId) {
        List<LeaveRequest> list = new ArrayList<>();
        String sql =
            "SELECT lr.*, CONCAT(u.first_name,' ',COALESCE(u.last_name,'')) AS staff_name, " +
            "       CONCAT(a.first_name,' ',COALESCE(a.last_name,'')) AS reviewed_by_name " +
            "FROM staff_leave_requests lr " +
            "JOIN users u ON u.id = lr.staff_id " +
            "LEFT JOIN users a ON a.id = lr.reviewed_by " +
            "WHERE lr.staff_id = ? " +
            "ORDER BY lr.applied_at DESC";
        try (Connection c = DBConnection.getConnection();
             PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setInt(1, staffId);
            list = mapRows(ps.executeQuery());
        } catch (Exception e) { e.printStackTrace(); }
        return list;
    }
 
    // ════════════════════════════════════════════════════════════════
    //  GET ALL REQUESTS  (admin view, optional status filter)
    // ════════════════════════════════════════════════════════════════
    public List<LeaveRequest> getAll(String statusFilter) {
        List<LeaveRequest> list = new ArrayList<>();
        String sql =
            "SELECT lr.*, CONCAT(u.first_name,' ',COALESCE(u.last_name,'')) AS staff_name, " +
            "       CONCAT(a.first_name,' ',COALESCE(a.last_name,'')) AS reviewed_by_name " +
            "FROM staff_leave_requests lr " +
            "JOIN users u ON u.id = lr.staff_id " +
            "LEFT JOIN users a ON a.id = lr.reviewed_by " +
            (statusFilter != null && !statusFilter.isEmpty()
                ? "WHERE lr.status = ? " : "") +
            "ORDER BY FIELD(lr.status,'PENDING','APPROVED','REJECTED'), lr.applied_at DESC";
        try (Connection c = DBConnection.getConnection();
             PreparedStatement ps = c.prepareStatement(sql)) {
            if (statusFilter != null && !statusFilter.isEmpty()) ps.setString(1, statusFilter);
            list = mapRows(ps.executeQuery());
        } catch (Exception e) { e.printStackTrace(); }
        return list;
    }
 
    // ════════════════════════════════════════════════════════════════
    //  APPROVE
    // ════════════════════════════════════════════════════════════════
    public boolean approve(int leaveId, int adminId) {
        String sql =
            "UPDATE staff_leave_requests SET status='APPROVED', reviewed_by=?, reviewed_at=NOW() " +
            "WHERE leave_id=? AND status='PENDING'";
        try (Connection c = DBConnection.getConnection();
             PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setInt(1, adminId);
            ps.setInt(2, leaveId);
            return ps.executeUpdate() > 0;
        } catch (Exception e) { e.printStackTrace(); }
        return false;
    }
 
    // ════════════════════════════════════════════════════════════════
    //  REJECT
    // ════════════════════════════════════════════════════════════════
    public boolean reject(int leaveId, int adminId, String rejectionReason) {
        String sql =
            "UPDATE staff_leave_requests " +
            "SET status='REJECTED', reviewed_by=?, reviewed_at=NOW(), rejection_reason=? " +
            "WHERE leave_id=? AND status='PENDING'";
        try (Connection c = DBConnection.getConnection();
             PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setInt   (1, adminId);
            ps.setString(2, rejectionReason);
            ps.setInt   (3, leaveId);
            return ps.executeUpdate() > 0;
        } catch (Exception e) { e.printStackTrace(); }
        return false;
    }
 
    // ════════════════════════════════════════════════════════════════
    //  COUNT PENDING  (for sidebar badge)
    // ════════════════════════════════════════════════════════════════
    public int countPending() {
        try (Connection c = DBConnection.getConnection();
             PreparedStatement ps = c.prepareStatement(
                 "SELECT COUNT(*) FROM staff_leave_requests WHERE status='PENDING'")) {
            ResultSet rs = ps.executeQuery();
            if (rs.next()) return rs.getInt(1);
        } catch (Exception e) { e.printStackTrace(); }
        return 0;
    }
 
    // ════════════════════════════════════════════════════════════════
    //  PRIVATE MAPPER
    // ════════════════════════════════════════════════════════════════
    private List<LeaveRequest> mapRows(ResultSet rs) throws SQLException {
        List<LeaveRequest> list = new ArrayList<>();
        while (rs.next()) {
            LeaveRequest lr = new LeaveRequest();
            lr.setLeaveId        (rs.getInt      ("leave_id"));
            lr.setStaffId        (rs.getInt      ("staff_id"));
            lr.setStaffName      (rs.getString   ("staff_name"));
            lr.setLeaveType      (rs.getString   ("leave_type"));
            lr.setFromDate       (rs.getDate     ("from_date"));
            lr.setToDate         (rs.getDate     ("to_date"));
            lr.setTotalDays      (rs.getInt      ("total_days"));
            lr.setReason         (rs.getString   ("reason"));
            lr.setStatus         (rs.getString   ("status"));
            lr.setRejectionReason(rs.getString   ("rejection_reason"));
            int rev = rs.getInt("reviewed_by");
            if (!rs.wasNull()) lr.setReviewedBy(rev);
            lr.setReviewedByName (rs.getString   ("reviewed_by_name"));
            lr.setReviewedAt     (rs.getTimestamp("reviewed_at"));
            lr.setAppliedAt      (rs.getTimestamp("applied_at"));
            list.add(lr);
        }
        return list;
    }
    
    public LeaveRequest getById(int leaveId) {
        String sql =
            "SELECT lr.leave_id, lr.staff_id, " +
            "CONCAT(u.first_name,' ',COALESCE(u.last_name,'')) AS staff_name, " +
            "lr.leave_type, lr.from_date, lr.to_date, " +
            "DATEDIFF(lr.to_date, lr.from_date) + 1 AS total_days, " +
            "lr.reason, lr.status, lr.rejection_reason, " +
            "lr.reviewed_by, lr.reviewed_at, lr.applied_at " +
            "FROM leave_requests lr " +
            "JOIN users u ON u.id = lr.staff_id " +
            "WHERE lr.leave_id = ?";
 
        try (java.sql.Connection conn = com.sibs.dao.DBConnection.getConnection();
             java.sql.PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, leaveId);
            java.sql.ResultSet rs = ps.executeQuery();
            if (rs.next()) {
                com.sibs.model.LeaveRequest lr = new com.sibs.model.LeaveRequest();
                lr.setLeaveId(rs.getInt("leave_id"));
                lr.setStaffId(rs.getInt("staff_id"));
                lr.setStaffName(rs.getString("staff_name"));
                lr.setLeaveType(rs.getString("leave_type"));
                lr.setFromDate(rs.getDate("from_date"));
                lr.setToDate(rs.getDate("to_date"));
                lr.setTotalDays(rs.getInt("total_days"));
                lr.setReason(rs.getString("reason"));
                lr.setStatus(rs.getString("status"));
                lr.setRejectionReason(rs.getString("rejection_reason"));
                int reviewedBy = rs.getInt("reviewed_by");
                if (!rs.wasNull()) lr.setReviewedBy(reviewedBy);
                lr.setReviewedAt(rs.getTimestamp("reviewed_at"));
                lr.setAppliedAt(rs.getTimestamp("applied_at"));
                return lr;
            }
        } catch (Exception e) {
            System.err.println("[LeaveDAO] getById: " + e.getMessage());
        }
        return null;
    }
 
 
}