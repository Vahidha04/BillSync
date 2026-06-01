package com.sibs.servlet;
 
import com.sibs.dao.DBConnection;
import com.sibs.dao.EmailService;
 
import jakarta.servlet.ServletException;
import jakarta.servlet.http.*;
 
import java.io.IOException;
import java.sql.*;
 
public class ApproveDeliveryStaffServlet extends HttpServlet {
 
    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        handle(req, resp);
    }
 
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        handle(req, resp);
    }
 
    private void handle(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        // ── Admin-only guard ───────────────────────────────────────
        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("userId") == null) {
            resp.sendRedirect("login.jsp"); return;
        }
        String role = (String) session.getAttribute("role");
        if (!"admin".equalsIgnoreCase(role)) {
            resp.sendRedirect("login.jsp"); return;
        }
 
        String action          = req.getParameter("action");
        String idStr           = req.getParameter("id");
        String rejectionReason = req.getParameter("rejectionReason");
 
        if (idStr == null || action == null) {
            resp.sendRedirect("adminDashboard.jsp?tab=deliveryApprovals&error=Invalid+request");
            return;
        }
 
        int staffId = Integer.parseInt(idStr);
 
        try (Connection conn = DBConnection.getConnection()) {
 
            // ── Fetch staff details — all vars declared here so both branches can use them ──
            String staffEmail = "";
            String staffName  = "";
            String firstName  = "";
            String username   = "";
 
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT email, first_name, last_name, username FROM users WHERE id=?")) {
                ps.setInt(1, staffId);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) {
                    staffEmail = rs.getString("email");
                    firstName  = rs.getString("first_name");
                    staffName  = firstName + " " + rs.getString("last_name");
                    username   = rs.getString("username");
                }
            }
 
            // ══════════════════════════════════════════════════════
            // APPROVE
            // ══════════════════════════════════════════════════════
            if ("approve".equals(action)) {
 
                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE users SET status='ACTIVE', rejection_reason=NULL " +
                        "WHERE id=? AND role='delivery_staff'")) {
                    ps.setInt(1, staffId);
                    ps.executeUpdate();
                }
 
                notifyUser(conn, staffId, "APPROVAL",
                    "🎉 Congratulations! Your delivery staff application has been approved. You can now log in.");
 
                String loginUrl = "http://localhost:8080/SIBS/login.jsp";
                EmailService.send(staffEmail,
                    "🎉 Application Approved — BillSync",
                    buildApprovalEmail(firstName, staffName, username, loginUrl)
                );
 
                resp.sendRedirect("adminDashboard.jsp?tab=deliveryApprovals&msg=Staff+member+approved+successfully");
 
            // ══════════════════════════════════════════════════════
            // REJECT
            // ══════════════════════════════════════════════════════
            } else if ("reject".equals(action)) {

                String reason = (rejectionReason != null && !rejectionReason.trim().isEmpty())
                    ? rejectionReason.trim()
                    : "Your application did not meet our requirements. Please review and resubmit.";

                // ── Fetch current rejection count FIRST ──
                int rejectionCount = 0;
                try (PreparedStatement ps = conn.prepareStatement(
                        "SELECT rejection_count FROM users WHERE id=?")) {
                    ps.setInt(1, staffId);
                    ResultSet rs = ps.executeQuery();
                    if (rs.next()) rejectionCount = rs.getInt("rejection_count");
                }

                int newCount = rejectionCount + 1;
                boolean isPermanentlyBlocked = newCount >= 3;

                String newStatus = isPermanentlyBlocked ? "BLOCKED" : "INACTIVE";
                String finalReason = isPermanentlyBlocked
                    ? "Your account has been permanently blocked after 3 rejections. " +
                      "Last reason: " + reason
                    : reason;

                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE users SET status=?, rejection_reason=?, rejection_count=? " +
                        "WHERE id=? AND role='delivery_staff'")) {
                    ps.setString(1, newStatus);
                    ps.setString(2, finalReason);
                    ps.setInt(3, newCount);
                    ps.setInt(4, staffId);
                    ps.executeUpdate();
                }

                if (isPermanentlyBlocked) {
                    notifyUser(conn, staffId, "BLOCKED",
                        "🚫 Your account has been permanently blocked after 3 rejections. " +
                        "You can no longer resubmit applications.");

                    EmailService.send(staffEmail,
                        "🚫 Account Blocked — BillSync",
                        buildBlockedEmail(firstName, finalReason, username)
                    );

                    resp.sendRedirect("adminDashboard.jsp?tab=deliveryApprovals" +
                        "&msg=Application+rejected+and+account+permanently+blocked+(3+strikes).");
                } else {
                    notifyUser(conn, staffId, "REJECTION",
                        "❌ Your application was rejected (" + newCount + "/3 attempts). " +
                        "Reason: " + reason + " — Please resubmit after making corrections.");

                    EmailService.send(staffEmail,
                        "❌ Application Update — BillSync",
                        buildRejectionEmail(firstName, reason, username, newCount)
                    );

                    resp.sendRedirect("adminDashboard.jsp?tab=deliveryApprovals" +
                        "&msg=Application+rejected.+Attempt+" + newCount + "+of+3.");
                }
            }
        } catch (SQLException e) {
            e.printStackTrace();
            resp.sendRedirect("adminDashboard.jsp?tab=deliveryApprovals&error=Database+error");
        }
    }
 
    // ── DB helpers ─────────────────────────────────────────────────
     // ── UPDATE: add attemptNumber param to show how many strikes remain ──
        private String buildRejectionEmail(String firstName, String reason,
                                           String username, int attemptNumber) {
            int remaining = 3 - attemptNumber;
            String warningHtml = remaining == 1
                ? "<div style='background:#fff3cd;border:1px solid #ffc107;border-radius:8px;" +
                  "padding:12px 16px;margin:12px 0;color:#856404;font-size:.82rem;font-weight:600;'>" +
                  "⚠️ Final warning: This is rejection " + attemptNumber + " of 3. " +
                  "One more rejection will permanently block your account." +
                  "</div>"
                : "<div style='font-size:.78rem;color:#888;margin:8px 0;'>" +
                  "Rejection " + attemptNumber + " of 3 — " + remaining + " attempt(s) remaining." +
                  "</div>";

            return
                "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;" +
                "border:1px solid #f5b3b3;border-radius:12px;overflow:hidden;'>" +

                "<div style='background:#e05050;padding:24px;text-align:center;'>" +
                "<h1 style='color:#fff;margin:0;font-size:1.3rem;'>Application Update</h1>" +
                "</div>" +

                "<div style='padding:28px;font-size:.9rem;line-height:1.7;color:#1a2e2c;'>" +
                "<p>Hi <b>" + firstName + "</b>,</p>" +
                "<p style='margin:10px 0 16px;'>Unfortunately, your BillSync Delivery Staff application " +
                "could not be approved at this time.</p>" +

                "<div style='background:#fdeaea;border:1px solid #f5b3b3;border-radius:8px;" +
                "padding:14px 16px;margin:16px 0;'>" +
                "<b style='color:#8b2010;'>📋 Reason from admin:</b><br>" +
                "<span style='color:#a03020;font-style:italic;'>" + reason + "</span>" +
                "</div>" +

                warningHtml +

                "<p style='margin-bottom:16px;'>Please correct the issue and <b>resubmit your application</b>.</p>" +

                "<a href='http://localhost:8080/SIBS/deliveryStaffRegister.jsp?username=" + username + "' " +
                "style='display:inline-block;background:#e05050;color:#fff;" +
                "padding:12px 28px;border-radius:9px;text-decoration:none;font-weight:700;margin-top:4px;'>" +
                "Resubmit Application →</a>" +
                "</div>" +

                "<div style='background:#f4f6f5;padding:12px;text-align:center;font-size:.76rem;color:#888;'>" +
                "BillSync &middot; Automated Message &middot; Please do not reply</div>" +
                "</div>";
        }

        // ── NEW: permanent block email ──
        private String buildBlockedEmail(String firstName, String reason, String username) {
            return
                "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;" +
                "border:1px solid #c0392b;border-radius:12px;overflow:hidden;'>" +

                "<div style='background:#7b1a1a;padding:24px;text-align:center;'>" +
                "<h1 style='color:#fff;margin:0;font-size:1.3rem;'>🚫 Account Permanently Blocked</h1>" +
                "</div>" +

                "<div style='padding:28px;font-size:.9rem;line-height:1.7;color:#1a2e2c;'>" +
                "<p>Hi <b>" + firstName + "</b>,</p>" +
                "<p style='margin:10px 0 16px;'>Your BillSync Delivery Staff account (<b>" + username + "</b>) " +
                "has been <b style='color:#8b0000;'>permanently blocked</b> after 3 failed application attempts.</p>" +

                "<div style='background:#fdeaea;border:1px solid #c0392b;border-radius:8px;" +
                "padding:14px 16px;margin:16px 0;'>" +
                "<b style='color:#8b0000;'>📋 Final reason:</b><br>" +
                "<span style='color:#a03020;font-style:italic;'>" + reason + "</span>" +
                "</div>" +

                "<p style='color:#888;font-size:.82rem;'>If you believe this is a mistake, " +
                "please contact BillSync support directly. You cannot resubmit using this username.</p>" +
                "</div>" +

                "<div style='background:#f4f6f5;padding:12px;text-align:center;font-size:.76rem;color:#888;'>" +
                "BillSync &middot; Automated Message &middot; Please do not reply</div>" +
                "</div>";
        }
    private void notifyUser(Connection conn, int userId, String type, String message) {
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO notifications (user_id, type, message, is_read) VALUES (?, ?, ?, 0)")) {
            ps.setInt(1, userId);
            ps.setString(2, type);
            ps.setString(3, message);
            ps.executeUpdate();
        } catch (Exception ignored) {}
    }
 
    // ── Email templates ────────────────────────────────────────────
 
    private String buildApprovalEmail(String firstName, String fullName,
                                      String username, String loginUrl) {
        return
            "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;" +
            "border:1px solid #dde;border-radius:12px;overflow:hidden;'>" +
 
            "<div style='background:#0a7e74;padding:24px;text-align:center;'>" +
            "<h1 style='color:#fff;margin:0;font-size:1.4rem;'>🎉 Application Approved!</h1>" +
            "</div>" +
 
            "<div style='padding:28px;font-size:.9rem;line-height:1.7;color:#1a2e2c;'>" +
            "<p>Hi <b>" + firstName + "</b>,</p>" +
            "<p style='margin:10px 0 16px;'>Congratulations! Your BillSync Delivery Staff application has been " +
            "<b style='color:#0a7e74;'>approved</b>. You can now log in and start accepting deliveries.</p>" +
 
            "<table style='width:100%;border-collapse:collapse;border:1px solid #dde;" +
            "border-radius:8px;overflow:hidden;margin:16px 0;'>" +
            "<tr>" +
            "<td style='padding:10px 14px;background:#f4f6f5;font-weight:600;width:35%;'>Full Name</td>" +
            "<td style='padding:10px 14px;background:#f4f6f5;'>" + fullName + "</td>" +
            "</tr><tr>" +
            "<td style='padding:10px 14px;font-weight:600;border-top:1px solid #dde;'>Username</td>" +
            "<td style='padding:10px 14px;font-family:monospace;border-top:1px solid #dde;'>" + username + "</td>" +
            "</tr><tr>" +
            "<td style='padding:10px 14px;background:#f4f6f5;font-weight:600;border-top:1px solid #dde;'>Password</td>" +
            "<td style='padding:10px 14px;background:#f4f6f5;border-top:1px solid #dde;'>" +
            "<em style='color:#888;'>Use the password you set during registration</em></td>" +
            "</tr></table>" +
 
            "<a href='" + loginUrl + "' style='display:inline-block;background:#0a7e74;color:#fff;" +
            "padding:12px 28px;border-radius:9px;text-decoration:none;font-weight:700;" +
            "font-size:.95rem;margin-top:8px;'>Login Now →</a>" +
            "</div>" +
 
            "<div style='background:#f4f6f5;padding:12px;text-align:center;font-size:.76rem;color:#888;'>" +
            "BillSync &middot; Automated Message &middot; Please do not reply</div>" +
            "</div>";
    }
 
    // ── FIX: renamed 3rd param from staffEmail → username ──
    private String buildRejectionEmail(String firstName, String reason, String username) {
        return
            "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;" +
            "border:1px solid #f5b3b3;border-radius:12px;overflow:hidden;'>" +
 
            "<div style='background:#e05050;padding:24px;text-align:center;'>" +
            "<h1 style='color:#fff;margin:0;font-size:1.3rem;'>Application Update</h1>" +
            "</div>" +
 
            "<div style='padding:28px;font-size:.9rem;line-height:1.7;color:#1a2e2c;'>" +
            "<p>Hi <b>" + firstName + "</b>,</p>" +
            "<p style='margin:10px 0 16px;'>Unfortunately, your BillSync Delivery Staff application " +
            "could not be approved at this time.</p>" +
 
            "<div style='background:#fdeaea;border:1px solid #f5b3b3;border-radius:8px;" +
            "padding:14px 16px;margin:16px 0;'>" +
            "<b style='color:#8b2010;'>📋 Reason from admin:</b><br>" +
            "<span style='color:#a03020;font-style:italic;'>" + reason + "</span>" +
            "</div>" +
 
            "<p style='margin-bottom:16px;'>Please correct the issue and <b>resubmit your application</b>. " +
            "Your previously filled details will be pre-loaded on the registration page.</p>" +
 
            "<a href='http://localhost:8080/SIBS/deliveryStaffRegister.jsp?username=" + username + "' " +
            "style='display:inline-block;background:#e05050;color:#fff;" +
            "padding:12px 28px;border-radius:9px;text-decoration:none;font-weight:700;margin-top:4px;'>" +
            "Resubmit Application →</a>" +
            "</div>" +
 
            "<div style='background:#f4f6f5;padding:12px;text-align:center;font-size:.76rem;color:#888;'>" +
            "BillSync &middot; Automated Message &middot; Please do not reply</div>" +
            "</div>";
    }
}