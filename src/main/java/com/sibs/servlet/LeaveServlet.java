package com.sibs.servlet;
 
import com.sibs.dao.LeaveDAO;
import com.sibs.dao.StaffNotificationHelper;
import com.sibs.model.LeaveRequest;
 
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;
 
import java.io.IOException;
import java.io.PrintWriter;
import java.sql.Date;
import java.util.List;
 
/**
 * LeaveServlet — patched version with full notification hooks.
 *
 * Notification matrix:
 *   apply   → admin panel     LEAVE_REQUEST  (new request from staff)
 *   approve → staff bell      LEAVE_REVIEWED (✅ approved)
 *   reject  → staff bell      LEAVE_REVIEWED (❌ rejected)
 *
 * All serialisation logic is unchanged.
 */
public class LeaveServlet extends HttpServlet {
 
    private static final LeaveDAO leaveDAO = new LeaveDAO();
 
    @Override
    public void init() {
        LeaveDAO.createTableIfAbsent();
    }
 
    // ════════════════════════════════════════════════════════════════
    //  GET  — list requests
    // ════════════════════════════════════════════════════════════════
    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse res)
            throws IOException {
 
        res.setContentType("application/json;charset=UTF-8");
        PrintWriter out = res.getWriter();
 
        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("userId") == null) {
            out.print("{\"success\":false,\"message\":\"Not authenticated\"}");
            return;
        }
 
        String action = req.getParameter("action");
        String role   = (String)  session.getAttribute("role");
        int    userId = (Integer) session.getAttribute("userId");
 
        try {
            if ("myLeaves".equals(action)) {
                List<LeaveRequest> list = leaveDAO.getByStaff(userId);
                out.print("{\"success\":true,\"leaves\":" + toJsonArray(list) + "}");
 
            } else if ("allLeaves".equals(action) && "admin".equalsIgnoreCase(role)) {
                String sf = req.getParameter("status");
                List<LeaveRequest> list = leaveDAO.getAll(sf);
                out.print("{\"success\":true,\"pendingCount\":" + leaveDAO.countPending()
                        + ",\"leaves\":" + toJsonArray(list) + "}");
 
            } else if ("pendingCount".equals(action) && "admin".equalsIgnoreCase(role)) {
                out.print("{\"success\":true,\"count\":" + leaveDAO.countPending() + "}");
 
            } else {
                out.print("{\"success\":false,\"message\":\"Unknown action\"}");
            }
 
        } catch (Exception e) {
            e.printStackTrace();
            out.print("{\"success\":false,\"message\":" + jsonStr(e.getMessage()) + "}");
        }
    }
 
    // ════════════════════════════════════════════════════════════════
    //  POST  — apply / approve / reject
    // ════════════════════════════════════════════════════════════════
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse res)
            throws IOException {
 
        res.setContentType("application/json;charset=UTF-8");
        PrintWriter out = res.getWriter();
 
        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("userId") == null) {
            out.print("{\"success\":false,\"message\":\"Not authenticated\"}");
            return;
        }
 
        String action = req.getParameter("action");
        String role   = (String)  session.getAttribute("role");
        int    userId = (Integer) session.getAttribute("userId");
 
        try {
 
            // ── APPLY ────────────────────────────────────────────────
            if ("apply".equals(action)) {
                String leaveType = req.getParameter("leaveType");
                String fromStr   = req.getParameter("fromDate");
                String toStr     = req.getParameter("toDate");
                String reason    = req.getParameter("reason");
 
                if (leaveType == null || fromStr == null || toStr == null
                        || reason == null || reason.trim().isEmpty()) {
                    out.print("{\"success\":false,\"message\":\"All fields are required\"}");
                    return;
                }
 
                Date from = Date.valueOf(fromStr);
                Date to   = Date.valueOf(toStr);
 
                if (to.before(from)) {
                    out.print("{\"success\":false,\"message\":\"End date must be after start date\"}");
                    return;
                }
 
                // Overlap check against existing pending / approved requests
                for (LeaveRequest lr : leaveDAO.getByStaff(userId)) {
                    if ("REJECTED".equals(lr.getStatus())) continue;
                    if (!from.after(lr.getToDate()) && !to.before(lr.getFromDate())) {
                        out.print("{\"success\":false,\"message\":\"You already have a leave request for overlapping dates\"}");
                        return;
                    }
                }
 
                int id = leaveDAO.applyLeave(userId, leaveType, from, to, reason.trim());
                if (id > 0) {
                    // ── Notification → admin ──────────────────────────────
                    String staffName = StaffNotificationHelper.getStaffName(userId);
                    long days = ((to.getTime() - from.getTime()) / (1000 * 60 * 60 * 24)) + 1;
                    StaffNotificationHelper.pushLeaveRequestToAdmin(
                        userId, staffName,
                        leaveType, fromStr, toStr, (int) days
                    );
                    // ─────────────────────────────────────────────────────
 
                    out.print("{\"success\":true,"
                            + "\"message\":\"Leave request submitted successfully!\","
                            + "\"leaveId\":" + id + "}");
                } else {
                    out.print("{\"success\":false,\"message\":\"Failed to submit leave request\"}");
                }
 
            // ── APPROVE ──────────────────────────────────────────────
            } else if ("approve".equals(action) && "admin".equalsIgnoreCase(role)) {
                int leaveId = Integer.parseInt(req.getParameter("leaveId"));
 
                // Fetch the leave details BEFORE approving so we can notify staff
                LeaveRequest lr = leaveDAO.getById(leaveId);
 
                boolean ok = leaveDAO.approve(leaveId, userId);
                if (ok) {
                    // ── Notification → staff ──────────────────────────────
                    if (lr != null) {
                        StaffNotificationHelper.pushLeaveReviewedToStaff(
                            lr.getStaffId(),
                            true,                            // approved
                            lr.getLeaveType(),
                            lr.getFromDate() != null ? lr.getFromDate().toString() : "",
                            lr.getToDate()   != null ? lr.getToDate().toString()   : "",
                            null                             // no rejection reason
                        );
                    }
                    // ─────────────────────────────────────────────────────
 
                    out.print("{\"success\":true,\"message\":\"Leave approved successfully\"}");
                } else {
                    out.print("{\"success\":false,\"message\":\"Could not approve — already reviewed?\"}");
                }
 
            // ── REJECT ───────────────────────────────────────────────
            } else if ("reject".equals(action) && "admin".equalsIgnoreCase(role)) {
                int    leaveId = Integer.parseInt(req.getParameter("leaveId"));
                String reason  = req.getParameter("rejectionReason");
                if (reason == null || reason.trim().isEmpty()) {
                    out.print("{\"success\":false,\"message\":\"Rejection reason is required\"}");
                    return;
                }
 
                // Fetch the leave details BEFORE rejecting
                LeaveRequest lr = leaveDAO.getById(leaveId);
 
                boolean ok = leaveDAO.reject(leaveId, userId, reason.trim());
                if (ok) {
                    // ── Notification → staff ──────────────────────────────
                    if (lr != null) {
                        StaffNotificationHelper.pushLeaveReviewedToStaff(
                            lr.getStaffId(),
                            false,                           // rejected
                            lr.getLeaveType(),
                            lr.getFromDate() != null ? lr.getFromDate().toString() : "",
                            lr.getToDate()   != null ? lr.getToDate().toString()   : "",
                            reason.trim()
                        );
                    }
                    // ─────────────────────────────────────────────────────
 
                    out.print("{\"success\":true,\"message\":\"Leave request rejected\"}");
                } else {
                    out.print("{\"success\":false,\"message\":\"Could not reject — already reviewed?\"}");
                }
 
            } else {
                out.print("{\"success\":false,\"message\":\"Unknown or unauthorized action\"}");
            }
 
        } catch (Exception e) {
            e.printStackTrace();
            out.print("{\"success\":false,\"message\":" + jsonStr(e.getMessage()) + "}");
        }
    }
 
    // ════════════════════════════════════════════════════════════════
    //  JSON helpers — unchanged from original
    // ════════════════════════════════════════════════════════════════
 
    private static String toJsonArray(List<LeaveRequest> list) {
        StringBuilder sb = new StringBuilder("[");
        for (int i = 0; i < list.size(); i++) {
            if (i > 0) sb.append(",");
            sb.append(toJsonObject(list.get(i)));
        }
        sb.append("]");
        return sb.toString();
    }
 
    private static String toJsonObject(LeaveRequest lr) {
        StringBuilder sb = new StringBuilder("{");
        sb.append("\"leaveId\":").append(lr.getLeaveId());
        appendNum(sb, "staffId",      lr.getStaffId());
        appendStr(sb, "staffName",    lr.getStaffName());
        appendStr(sb, "leaveType",    lr.getLeaveType());
        appendStr(sb, "leaveTypeLabel", lr.getLeaveTypeLabel());
        appendStr(sb, "fromDate",     lr.getFromDate()  != null ? lr.getFromDate().toString()  : null);
        appendStr(sb, "toDate",       lr.getToDate()    != null ? lr.getToDate().toString()    : null);
        appendNum(sb, "totalDays",    lr.getTotalDays());
        appendStr(sb, "reason",       lr.getReason());
        appendStr(sb, "status",       lr.getStatus());
        appendStr(sb, "rejectionReason", lr.getRejectionReason());
        sb.append(",\"reviewedBy\":");
        sb.append(lr.getReviewedBy() != null ? lr.getReviewedBy().toString() : "null");
        appendStr(sb, "reviewedByName", lr.getReviewedByName());
        appendStr(sb, "reviewedAt",  lr.getReviewedAt() != null
                                     ? lr.getReviewedAt().toString().substring(0, 16) : null);
        appendStr(sb, "appliedAt",   lr.getAppliedAt()  != null
                                     ? lr.getAppliedAt().toString().substring(0, 16)  : null);
        sb.append("}");
        return sb.toString();
    }
 
    private static void appendNum(StringBuilder sb, String key, long val) {
        sb.append(",\"").append(key).append("\":").append(val);
    }
 
    private static void appendStr(StringBuilder sb, String key, String val) {
        sb.append(",\"").append(key).append("\":");
        sb.append(val != null ? jsonStr(val) : "null");
    }
 
    private static String jsonStr(String s) {
        if (s == null) return "null";
        StringBuilder sb = new StringBuilder("\"");
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            switch (c) {
                case '"':  sb.append("\\\""); break;
                case '\\': sb.append("\\\\"); break;
                case '\n': sb.append("\\n");  break;
                case '\r': sb.append("\\r");  break;
                case '\t': sb.append("\\t");  break;
                default:   sb.append(c);      break;
            }
        }
        sb.append("\"");
        return sb.toString();
    }
}