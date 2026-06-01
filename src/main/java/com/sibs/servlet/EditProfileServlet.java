package com.sibs.servlet;

import com.sibs.dao.DBConnection;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;
import java.io.IOException;
import java.sql.Connection;
import java.sql.PreparedStatement;

public class EditProfileServlet extends HttpServlet {

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {

        HttpSession session = req.getSession(false);
        if (session == null) { resp.sendRedirect("login.jsp"); return; }

        String role       = (String)  session.getAttribute("role");
        Integer userId    = (Integer) session.getAttribute("userId");
        Integer customerId = (Integer) session.getAttribute("customerId");

        String firstName = req.getParameter("firstName");
        String lastName  = req.getParameter("lastName");
        String email     = req.getParameter("email");
        String phone     = req.getParameter("phone");
        String gender    = req.getParameter("gender");
        String address   = req.getParameter("address");
        String city      = req.getParameter("city");

        try {
            if ("customer".equalsIgnoreCase(role) && customerId != null) {
                String sql =
                    "UPDATE customers SET first_name=?, last_name=?, email=?, " +
                    "phone=?, gender=?, address=?, city=? WHERE id=?";
                try (Connection c = DBConnection.getConnection();
                     PreparedStatement ps = c.prepareStatement(sql)) {
                    ps.setString(1, firstName);
                    ps.setString(2, lastName);
                    ps.setString(3, email);
                    ps.setString(4, phone);
                    ps.setString(5, gender);
                    ps.setString(6, address);
                    ps.setString(7, city);
                    ps.setInt(8, customerId);
                    ps.executeUpdate();
                }
                // Update session
                session.setAttribute("fullName", firstName + " " + lastName);
                session.setAttribute("phone",    phone);

            } else if (userId != null) {
                String sql =
                    "UPDATE users SET first_name=?, last_name=?, email=?, " +
                    "phone=?, gender=? WHERE id=?";
                try (Connection c = DBConnection.getConnection();
                     PreparedStatement ps = c.prepareStatement(sql)) {
                    ps.setString(1, firstName);
                    ps.setString(2, lastName);
                    ps.setString(3, email);
                    ps.setString(4, phone);
                    ps.setString(5, gender);
                    ps.setInt(6, userId);
                    ps.executeUpdate();
                }
                // Update session
                session.setAttribute("fullName", firstName + " " + lastName);
            }

            resp.sendRedirect("profile.jsp?msg=updated");

        } catch (Exception e) {
            e.printStackTrace();
            resp.sendRedirect("profile.jsp?msg=error");
        }
    }
}