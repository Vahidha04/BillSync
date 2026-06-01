package com.sibs.servlet;

import com.sibs.dao.CustomerDAO;
import com.sibs.model.Customer;
import jakarta.servlet.*;
import jakarta.servlet.http.*;
import java.io.IOException;

public class UpdateProfileServlet extends HttpServlet {

    private final CustomerDAO customerDAO = new CustomerDAO();

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {

        req.setCharacterEncoding("UTF-8");
        HttpSession session = req.getSession(false);

        if (session == null || session.getAttribute("customerId") == null) {
            resp.sendRedirect("login.jsp?msg=session_expired");
            return;
        }

        int customerId = (Integer) session.getAttribute("customerId");

        String firstName = req.getParameter("firstName");
        String lastName  = req.getParameter("lastName");
        String username  = req.getParameter("username");
        String gender    = req.getParameter("gender");
        String phone     = req.getParameter("phone");
        String email     = req.getParameter("email");
        String city      = req.getParameter("city");

        // Safe trim
        firstName = firstName != null ? firstName.trim() : "";
        lastName  = lastName  != null ? lastName.trim()  : "";
        username  = username  != null ? username.trim()  : "";
        email     = email     != null ? email.trim()     : "";
        phone     = phone     != null ? phone.trim()     : "";
        city      = city      != null ? city.trim()      : "";
        gender    = gender    != null ? gender.trim()    : "";

        if (firstName.isEmpty()) {
            resp.sendRedirect("customerDashboard.jsp?tab=profile&msg=name_required");
            return;
        }

        // Fetch existing customer to preserve password and other fields
        Customer existing = customerDAO.getCustomerById(customerId);
        if (existing == null) {
            resp.sendRedirect("customerDashboard.jsp?tab=profile&msg=error");
            return;
        }

        existing.setFirstName(firstName);
        existing.setLastName(lastName);
        existing.setUsername(username);
        existing.setGender(gender);
        existing.setPhone(phone);
        existing.setEmail(email);
        existing.setCity(city);
        // DO NOT touch password — existing object already has it

        boolean ok = customerDAO.updateCustomer(existing);

        if (ok) {
            session.setAttribute("fullName", firstName + " " + lastName);
            session.setAttribute("username", username);
            session.setAttribute("phone",    phone);
            session.setAttribute("email",    email);
            session.setAttribute("city",     city);
            session.setAttribute("gender",   gender);
            resp.sendRedirect("customerDashboard.jsp?tab=profile&msg=saved");
        } else {
            resp.sendRedirect("customerDashboard.jsp?tab=profile&msg=error");
        }
    }
}