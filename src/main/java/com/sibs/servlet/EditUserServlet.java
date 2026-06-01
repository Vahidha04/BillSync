package com.sibs.servlet;

import java.io.IOException;

import com.sibs.dao.UserDAO;
import com.sibs.model.User;

import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;

public class EditUserServlet extends HttpServlet {
    private final UserDAO userDAO = new UserDAO();

    // ── GET: load user data into edit form ───────────────────
    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {

        // Inline session guard
        HttpSession session = req.getSession(false);
        
        
        if (session == null || session.getAttribute("userId") == null) {
            resp.sendRedirect("login.jsp");
            return;
        }
        if (!"admin".equalsIgnoreCase((String) session.getAttribute("role"))) {
            resp.sendRedirect("login.jsp");
            return;
        }

        String idParam = req.getParameter("id");
        if (idParam == null) {
            resp.sendRedirect("adminDashboard.jsp?error=Missing+user+ID");
            return;
        }

        try {
            int id = Integer.parseInt(idParam);
            User user = userDAO.getUserById(id);
            if (user == null) {
                resp.sendRedirect("adminDashboard.jsp?error=User+not+found");
                return;
            }

            // In your setup you don’t use edit-user.jsp, so just redirect or handle via JS
            resp.sendRedirect("adminDashboard.jsp?tab=users&msg=Ready+to+edit+user+" + user.getId());

        } catch (NumberFormatException e) {
            resp.sendRedirect("adminDashboard.jsp?error=Invalid+user+ID");
        }
    }

    // ── POST: persist changes ────────────────────────────────
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {

        // Inline session guard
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
            int id = Integer.parseInt(req.getParameter("userId"));
            String firstName = req.getParameter("firstName");
            String lastName  = req.getParameter("lastName");
            String email     = req.getParameter("email");
            String gender    = req.getParameter("gender");
            String phone     = req.getParameter("phone");
            String role      = req.getParameter("role");
            String status    = req.getParameter("status");

            User user = userDAO.getUserById(id);
            if (user == null) {
                resp.sendRedirect("adminDashboard.jsp?error=User+not+found");
                return;
            }

            user.setFirstName(firstName);
            user.setLastName(lastName);
            user.setEmail(email);
            user.setGender(gender);
            user.setPhone(phone);
            user.setRole(role);
            user.setStatus(status);

            boolean ok = userDAO.updateUser(user);
            if (ok) {
                resp.sendRedirect("adminDashboard.jsp?tab=users&msg=User+updated+successfully");
            } else {
                resp.sendRedirect("adminDashboard.jsp?error=Update+failed");
            }

        } catch (NumberFormatException e) {
            resp.sendRedirect("adminDashboard.jsp?error=Invalid+user+ID");
        }
    }
}
