package com.sibs.servlet;

import com.sibs.dao.DBConnection;
import com.sibs.dao.EmailService;

import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;

import java.io.IOException;
import java.security.SecureRandom;
import java.sql.*;
import java.util.HexFormat;

public class ForgotPasswordServlet extends HttpServlet {

    @Override
    protected void doPost(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {

        String username = request.getParameter("username").trim();
        String email    = request.getParameter("email").trim();

        try (Connection conn = DBConnection.getConnection()) {

            // 1. Check customers table
            String userType = null;
            int    userId   = -1;
            String fullName = null;
            String matchedEmail = null;

            String sqlCustomer = "SELECT id, first_name, last_name, email FROM customers " +
                                 "WHERE username = ? AND email = ? AND status = 'active'";
            try (PreparedStatement ps = conn.prepareStatement(sqlCustomer)) {
                ps.setString(1, username);
                ps.setString(2, email);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) {
                    userType     = "customer";
                    userId       = rs.getInt("id");
                    fullName     = rs.getString("first_name") + " " + rs.getString("last_name");
                    matchedEmail = rs.getString("email");
                }
            }

            // 2. If not found, check users/staff table
            if (userType == null) {
                String sqlStaff = "SELECT id, first_name, last_name, email FROM users " +
                                  "WHERE username = ? AND email = ? AND status != 'BLOCKED'";
                try (PreparedStatement ps = conn.prepareStatement(sqlStaff)) {
                    ps.setString(1, username);
                    ps.setString(2, email);
                    ResultSet rs = ps.executeQuery();
                    if (rs.next()) {
                        userType     = "staff";
                        userId       = rs.getInt("id");
                        fullName     = rs.getString("first_name") + " " + rs.getString("last_name");
                        matchedEmail = rs.getString("email");
                    }
                }
            }

            if (userType == null) {
                // No match found
                response.sendRedirect(request.getContextPath() +
                    "/forgotPassword.jsp?error=nomatch");
                return;
            }

            // 3. Invalidate any old unused tokens for this user
            String sqlInvalidate = "UPDATE password_reset_tokens SET used = 1 " +
                                   "WHERE user_type = ? AND user_id = ? AND used = 0";
            try (PreparedStatement ps = conn.prepareStatement(sqlInvalidate)) {
                ps.setString(1, userType);
                ps.setInt(2, userId);
                ps.executeUpdate();
            }

            // 4. Generate a secure token (32 random bytes = 64 hex chars)
            SecureRandom rng   = new SecureRandom();
            byte[]       bytes = new byte[32];
            rng.nextBytes(bytes);
            String token = HexFormat.of().formatHex(bytes);

            // 5. Insert token (expires in 30 minutes)
            String sqlInsert = "INSERT INTO password_reset_tokens " +
                               "(user_type, user_id, token, expires_at) " +
                               "VALUES (?, ?, ?, DATE_ADD(NOW(), INTERVAL 30 MINUTE))";
            try (PreparedStatement ps = conn.prepareStatement(sqlInsert)) {
                ps.setString(1, userType);
                ps.setInt(2, userId);
                ps.setString(3, token);
                ps.executeUpdate();
            }

            // 6. Build reset link
            String baseUrl  = request.getScheme() + "://" + request.getServerName()
                            + ":" + request.getServerPort()
                            + request.getContextPath();
            String resetUrl = baseUrl + "/resetPassword.jsp?token=" + token;

            // 7. Send email
            String subject = "BillSync — Password Reset Request";
            String body    =
                "Hi " + fullName + ",\n\n" +
                "We received a request to reset the password for your BillSync account.\n\n" +
                "Click the link below to set a new password (valid for 30 minutes):\n\n" +
                resetUrl + "\n\n" +
                "If you did not request this, you can safely ignore this email.\n\n" +
                "— The BillSync Team";

            EmailService.send(matchedEmail, subject, body);

            response.sendRedirect(request.getContextPath() +
                "/forgotPassword.jsp?sent=true&email=" +
                java.net.URLEncoder.encode(matchedEmail, "UTF-8"));

        } catch (Exception e) {
            e.printStackTrace();
            response.sendRedirect(request.getContextPath() + "/forgotPassword.jsp?error=server");
        }
    }
}