package com.sibs.servlet;

import java.io.IOException;

import com.sibs.dao.CustomerDAO;

import jakarta.servlet.annotation.WebServlet;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;

public class DeleteCustomerServlet extends HttpServlet {

    private final CustomerDAO customerDAO = new CustomerDAO();

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        HttpSession session = req.getSession(false);
        if (session == null || !"admin".equalsIgnoreCase((String) session.getAttribute("role"))) {
            resp.sendRedirect("login.jsp");
            return;
        }

        String idParam = req.getParameter("id");
        if (idParam == null) {
            resp.sendRedirect("adminDashboard.jsp?tab=customers&error=Missing+customer+ID");
            return;
        }

        try {
            int id = Integer.parseInt(idParam);
            boolean ok = customerDAO.deleteCustomer(id);

            if (ok) {
                resp.sendRedirect("adminDashboard.jsp?tab=customers&msg=Customer+deleted");
            } else {
                resp.sendRedirect("adminDashboard.jsp?tab=customers&error=Delete+failed");
            }

        } catch (NumberFormatException e) {
            resp.sendRedirect("adminDashboard.jsp?tab=customers&error=Invalid+customer+ID");
        }
    }
}
