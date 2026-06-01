package com.sibs.servlet;

import java.io.IOException;

import com.sibs.dao.CustomerDAO;
import com.sibs.model.Customer;

import jakarta.servlet.ServletException;
import jakarta.servlet.annotation.WebServlet;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;


public class EditCustomerServlet extends HttpServlet {
    private final CustomerDAO customerDAO = new CustomerDAO();

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {

        // ── Inline session guard ─────────────────────────────
        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("userId") == null) {
            resp.sendRedirect("login.jsp");
            return;
        }
        if (!"admin".equalsIgnoreCase((String) session.getAttribute("role"))) {
            resp.sendRedirect("login.jsp");
            return;
        }

        try {
            // ── Read form fields ─────────────────────────────
            int id = Integer.parseInt(req.getParameter("customerId"));
            String firstName = req.getParameter("firstName");
            String lastName  = req.getParameter("lastName");
            String email     = req.getParameter("email");
            String phone     = req.getParameter("phone");
            String gender    = req.getParameter("gender");
            String address   = req.getParameter("address");
            String status    = req.getParameter("status");

            // ── Load existing customer ───────────────────────
            Customer c = customerDAO.getCustomerById(id);
            if (c == null) {
                resp.sendRedirect("adminDashboard.jsp?tab=customers&error=Customer+not+found");
                return;
            }

            // ── Update fields ────────────────────────────────
            c.setFirstName(firstName);
            c.setLastName(lastName);
            c.setEmail(email);
            c.setPhone(phone);
            c.setGender(gender);
            c.setAddress(address);
            c.setStatus(status);

            boolean ok = customerDAO.updateCustomer(c);

            if (ok) {
                resp.sendRedirect("adminDashboard.jsp?tab=customers&msg=Customer+updated+successfully");
            } else {
                resp.sendRedirect("adminDashboard.jsp?tab=customers&error=Update+failed");
            }

        } catch (NumberFormatException e) {
            resp.sendRedirect("adminDashboard.jsp?tab=customers&error=Invalid+customer+ID");
        }
    }
}
