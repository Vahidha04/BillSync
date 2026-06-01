package com.sibs.servlet;

import com.sibs.dao.DBConnection;
import com.sibs.dao.EmailService;
import jakarta.servlet.ServletException;
import jakarta.servlet.annotation.WebServlet;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;

import java.io.IOException;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;


public class UpdateDeliveryProfileServlet extends HttpServlet {

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {

        HttpSession session = req.getSession(false);
        Integer sessionStaffId = (session != null)
                ? (Integer) session.getAttribute("deliveryStaffId") : null;

        if (sessionStaffId == null) {
            resp.sendRedirect(req.getContextPath() + "/delivery?action=login");
            return;
        }

        // ── Read parameters ──
        String firstName     = trim(req.getParameter("firstName"));
        String lastName      = trim(req.getParameter("lastName"));
        String email         = trim(req.getParameter("email"));
        String phone         = trim(req.getParameter("phone"));
        String gender        = trim(req.getParameter("gender"));
        String vehicleNumber = trim(req.getParameter("vehicleNumber"));
        String newPassword   = req.getParameter("newPassword");  // raw, may be null
        String changePwFlag  = trim(req.getParameter("changePw"));
        boolean changePw     = "1".equals(changePwFlag)
                               && newPassword != null
                               && !newPassword.trim().isEmpty();

        // ── Basic validation ──
        if (firstName.isEmpty() || lastName.isEmpty()
                || email.isEmpty() || phone.isEmpty()) {
            resp.sendRedirect(req.getContextPath()
                + "/deliveryProfile.jsp?error=First+name,+last+name,+email+and+phone+are+required.");
            return;
        }
        if (changePw && newPassword.trim().length() < 8) {
            resp.sendRedirect(req.getContextPath()
                + "/deliveryProfile.jsp?error=Password+must+be+at+least+8+characters.");
            return;
        }

        try (Connection conn = DBConnection.getConnection()) {

            // ── Fetch current values for change-detection & email ──
            String oldEmail = "", oldFirst = "", oldLast = "",
                   oldPhone = "", username = "";
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT first_name, last_name, email, phone, username " +
                    "FROM users WHERE id=?")) {
                ps.setInt(1, sessionStaffId);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) {
                    oldFirst  = rs.getString("first_name") != null ? rs.getString("first_name") : "";
                    oldLast   = rs.getString("last_name")  != null ? rs.getString("last_name")  : "";
                    oldEmail  = rs.getString("email")      != null ? rs.getString("email")      : "";
                    oldPhone  = rs.getString("phone")      != null ? rs.getString("phone")      : "";
                    username  = rs.getString("username")   != null ? rs.getString("username")   : "";
                }
            }

            // ── Build UPDATE query ──
            StringBuilder sql = new StringBuilder(
                "UPDATE users SET first_name=?, last_name=?, email=?, " +
                "phone=?, gender=?, vehicle_number=?");
            if (changePw) sql.append(", password=?");
            sql.append(" WHERE id=?");

            try (PreparedStatement ps = conn.prepareStatement(sql.toString())) {
                int i = 1;
                ps.setString(i++, firstName);
                ps.setString(i++, lastName);
                ps.setString(i++, email);
                ps.setString(i++, phone);
                ps.setString(i++, gender);
                ps.setString(i++, vehicleNumber.isEmpty() ? null : vehicleNumber);
                if (changePw) ps.setString(i++, newPassword.trim()); // plain text — hash if needed
                ps.setInt(i, sessionStaffId);
                ps.executeUpdate();
            }

            // ── Update session name if changed ──
            String fullName = firstName + " " + lastName;
            session.setAttribute("deliveryStaffName", fullName);

            // ── Notifications ──
            String staffIdStr = "ID #" + sessionStaffId;

            // Determine what changed for notification message
            StringBuilder whatChanged = new StringBuilder();
            if (!firstName.equals(oldFirst) || !lastName.equals(oldLast))
                whatChanged.append("Name updated. ");
            if (!email.equals(oldEmail))
                whatChanged.append("Email updated. ");
            if (!phone.equals(oldPhone))
                whatChanged.append("Phone updated. ");
            if (changePw)
                whatChanged.append("Password changed. ");
            String changeDetails = whatChanged.length() > 0
                ? whatChanged.toString().trim()
                : "Profile details updated.";

            // → delivery_notifications (staff's bell)
            try (PreparedStatement np = conn.prepareStatement(
                    "INSERT INTO delivery_notifications " +
                    "(user_id, title, message, type, is_read, created_at) " +
                    "VALUES (?, '👤 Profile Updated', ?, 'PROFILE_UPDATE', 0, NOW())")) {
                np.setInt(1, sessionStaffId);
                np.setString(2, changePw
                    ? changeDetails + " Your new credentials have been emailed to you."
                    : changeDetails);
                np.executeUpdate();
            }

            // → staff_notifications personal
            try (PreparedStatement np = conn.prepareStatement(
                    "INSERT INTO staff_notifications " +
                    "(staff_id, notif_type, title, meta, is_read, created_at) " +
                    "VALUES (?, 'PROFILE_UPDATE', '👤 Profile Updated', ?, 0, NOW())")) {
                np.setInt(1, sessionStaffId);
                np.setString(2, changeDetails);
                np.executeUpdate();
            }

            // → staff_notifications broadcast (admin panel)
            try (PreparedStatement np = conn.prepareStatement(
                    "INSERT INTO staff_notifications " +
                    "(staff_id, notif_type, title, meta, is_read, created_at) " +
                    "VALUES (NULL, 'PROFILE_UPDATE', ?, ?, 0, NOW())")) {
                np.setString(1, fullName + " (" + staffIdStr + ") updated their profile");
                np.setString(2, changeDetails);
                np.executeUpdate();
            }

            // ── Email on password change ──
            if (changePw) {
                final String fe = email, fn = fullName,
                             fu = username, fp = newPassword.trim();
                new Thread(() ->
                    EmailService.sendPasswordChangeNotification(fe, fn, fu, fp)
                ).start();
            }

            // ── Redirect with success ──
            String successMsg = changePw
                ? "Profile+updated+successfully!+Password+changed+%E2%80%94+check+your+email."
                : "Profile+updated+successfully!";
            resp.sendRedirect(req.getContextPath()
                + "/deliveryProfile.jsp?msg=" + successMsg);

        } catch (Exception e) {
            e.printStackTrace();
            resp.sendRedirect(req.getContextPath()
                + "/deliveryProfile.jsp?error=Something+went+wrong:+"
                + e.getMessage().replace(" ", "+").replaceAll("[^a-zA-Z0-9+]", ""));
        }
    }

    private String trim(String s) {
        return s != null ? s.trim() : "";
    }
}