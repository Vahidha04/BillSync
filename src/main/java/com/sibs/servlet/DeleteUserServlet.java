package com.sibs.servlet;

import com.sibs.dao.UserDAO;
import java.io.IOException;

import jakarta.servlet.annotation.WebServlet;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;

   
public class DeleteUserServlet extends HttpServlet {
    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        HttpSession session = req.getSession(false);
        if (session == null || !"admin".equalsIgnoreCase((String) session.getAttribute("role"))) {
            resp.sendRedirect("login.jsp");
            return;
        }

        int callerId = (int) session.getAttribute("userId");
        String idParam = req.getParameter("id");
        if (idParam == null) {
            resp.sendRedirect("adminDashboard.jsp?tab=users&error=Missing+user+ID");
            return;
        }

        try {
            int targetId = Integer.parseInt(idParam);
            if (targetId == callerId) {
                resp.sendRedirect("adminDashboard.jsp?tab=users&error=You+cannot+delete+your+own+account");
                return;
            }

            UserDAO userDAO = new UserDAO();
            boolean ok = userDAO.deleteUser(targetId);

            if (ok) {
                resp.sendRedirect("adminDashboard.jsp?tab=users&msg=User+deleted");
            } else {
                resp.sendRedirect("adminDashboard.jsp?tab=users&error=Delete+failed");
            }

        } catch (NumberFormatException e) {
            resp.sendRedirect("adminDashboard.jsp?tab=users&error=Invalid+user+ID");
        }
    }
}
