package com.sibs.servlet;

import com.sibs.dao.DBConnection;
import com.sibs.dao.EmailService;
import com.sibs.dao.PasswordUtil; // your existing SHA-256 hasher

import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;

import java.io.IOException;
import java.sql.*;

public class ResetPasswordServlet extends HttpServlet {

    @Override
    protected void doPost(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {

        String token       = request.getParameter("token");
        String newPassword = request.getParameter("newPassword");
        String confirmPass = request.getParameter("confirmPassword");

        if (token == null || newPassword == null || !newPassword.equals(confirmPass)) {
            response.sendRedirect(request.getContextPath() +
                "/resetPassword.jsp?token=" + token + "&error=mismatch");
            return;
        }
        if (newPassword.length() < 8) {
            response.sendRedirect(request.getContextPath() +
                "/resetPassword.jsp?token=" + token + "&error=short");
            return;
        }

        try (Connection conn = DBConnection.getConnection()) {

            // 1. Validate token
            String sqlToken = "SELECT user_type, user_id FROM password_reset_tokens " +
                              "WHERE token = ? AND used = 0 AND expires_at > NOW()";
            String userType = null;
            int    userId   = -1;

            try (PreparedStatement ps = conn.prepareStatement(sqlToken)) {
                ps.setString(1, token);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) {
                    userType = rs.getString("user_type");
                    userId   = rs.getInt("user_id");
                }
            }

            if (userType == null) {
                response.sendRedirect(request.getContextPath() +
                    "/resetPassword.jsp?token=" + token + "&error=expired");
                return;
            }

            // 2. Hash new password
            String hashed = PasswordUtil.hash(newPassword);

            // 3. Update correct table
            String table = "customer".equals(userType) ? "customers" : "users";
            String sqlUpdate = "UPDATE " + table + " SET password = ? WHERE id = ?";
            try (PreparedStatement ps = conn.prepareStatement(sqlUpdate)) {
                ps.setString(1, hashed);
                ps.setInt(2, userId);
                ps.executeUpdate();
            }

            // 4. Mark token as used
            String sqlUsed = "UPDATE password_reset_tokens SET used = 1 WHERE token = ?";
            try (PreparedStatement ps = conn.prepareStatement(sqlUsed)) {
                ps.setString(1, token);
                ps.executeUpdate();
            }

            // 5. Fetch user details for confirmation email
            String sqlUser = "SELECT first_name, last_name, email, username FROM " + table + " WHERE id = ?";
            String fullName = "", email = "", username = "";
            try (PreparedStatement ps = conn.prepareStatement(sqlUser)) {
                ps.setInt(1, userId);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) {
                    fullName = rs.getString("first_name") + " " + rs.getString("last_name");
                    email    = rs.getString("email");
                    username = rs.getString("username");
                }
            }

            // 6. Send confirmation email
            String subject = "BillSync — Your Password Has Been Reset";
            String body    =
                "Hi " + fullName + ",\n\n" +
                "Your BillSync password has been successfully reset.\n\n" +
                "Your login details:\n" +
                "  Username : " + username + "\n" +
                "  Password : " + newPassword + "\n\n" +
                "If you did not make this change, contact support immediately.\n\n" +
                "— The BillSync Team";

            EmailService.send(email, subject, body);

            response.sendRedirect(request.getContextPath() +
                "/login.jsp?success=passwordreset");

        } catch (Exception e) {
            e.printStackTrace();
            response.sendRedirect(request.getContextPath() +
                "/resetPassword.jsp?token=" + token + "&error=server");
        }
    }
}