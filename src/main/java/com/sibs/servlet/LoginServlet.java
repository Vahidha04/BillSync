package com.sibs.servlet;

import java.io.IOException;
import com.sibs.dao.UserDAO;
import com.sibs.model.User;
import com.sibs.dao.CustomerDAO;
import com.sibs.model.Customer;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;

public class LoginServlet extends HttpServlet {

    private final UserDAO userDAO = new UserDAO();

    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {

        String username = req.getParameter("username");
        String password = req.getParameter("password");
        String redirect = req.getParameter("redirect");

        // Validation
        if (username == null || username.trim().isEmpty() ||
            password == null || password.trim().isEmpty()) {
            req.setAttribute("error", "Username and password are required.");
            req.getRequestDispatcher("login.jsp").forward(req, resp);
            return;
        }

        // ── Try ADMIN / STAFF / VIEWER login first ──────────────────
        User user = userDAO.authenticate(username.trim(), password);

        if (user != null) {
            HttpSession session = req.getSession(true);
            session.setAttribute("userId",   user.getId());
            session.setAttribute("username", user.getUsername());
            session.setAttribute("role",     user.getRole().toLowerCase());
            session.setAttribute("fullName", user.getFirstName() + " " + user.getLastName());

            String role = user.getRole();
            if ("admin".equalsIgnoreCase(role)) {
                resp.sendRedirect(req.getContextPath() + "/adminDashboard.jsp");
            } else if ("staff".equalsIgnoreCase(role)) {
                resp.sendRedirect(req.getContextPath() + "/staffDashboard.jsp");
            } else if ("viewer".equalsIgnoreCase(role)) {
                if ("products".equals(redirect)) {
                    resp.sendRedirect(req.getContextPath() + "/products.jsp");
                } else {
                    resp.sendRedirect(req.getContextPath() + "/customerDashboard.jsp");
                }
            } else {
                resp.sendRedirect(req.getContextPath() + "/login.jsp");
            }
            return; // ← IMPORTANT: stop here
        }

        // ── Try CUSTOMER login ───────────────────────────────────────
        CustomerDAO customerDAO = new CustomerDAO();
        Customer customer = customerDAO.authenticate(username.trim(), password);

        if (customer != null) {
            HttpSession session = req.getSession(true);
            session.setAttribute("customerId", customer.getId());
            session.setAttribute("username",   customer.getUsername());
            session.setAttribute("role",       "customer");
            session.setAttribute("fullName",   customer.getFirstName() + " " + customer.getLastName());
            session.setAttribute("phone",      customer.getPhone()   != null ? customer.getPhone()   : "");
            session.setAttribute("email",      customer.getEmail()   != null ? customer.getEmail()   : "");
            session.setAttribute("city",       customer.getCity()    != null ? customer.getCity()    : "");
            session.setAttribute("gender",     customer.getGender()  != null ? customer.getGender()  : "");
            session.setAttribute("address",    customer.getAddress() != null ? customer.getAddress() : "");

            if ("products".equals(redirect)) {
                resp.sendRedirect(req.getContextPath() + "/customerHome.jsp?tab=products");
            } else {
                resp.sendRedirect("customerDashboard.jsp");
            }
            return;
        }

        // ── Both failed → show error ─────────────────────────────────
        req.setAttribute("error", "Invalid username or password.");
        req.getRequestDispatcher("login.jsp").forward(req, resp);
    }

    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        resp.sendRedirect(req.getContextPath() + "/login.jsp");
    }
}