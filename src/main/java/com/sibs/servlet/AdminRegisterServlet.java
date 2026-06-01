package com.sibs.servlet;
 
import java.io.IOException;
 
import com.sibs.dao.EmailService;
import com.sibs.dao.UserDAO;
import com.sibs.model.User;
 
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;
 
public class AdminRegisterServlet extends HttpServlet {
    private final UserDAO userDAO = new UserDAO();
 
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        boolean adminExists = userDAO.isAdminExists();
 
        // ── If an admin already exists, enforce session guard ──
        if (adminExists) {
            HttpSession session = req.getSession(false);
            if (session == null || session.getAttribute("userId") == null) {
                resp.sendRedirect("login.jsp");
                return;
            }
            String callerRole = (String) session.getAttribute("role");
            if (!"admin".equalsIgnoreCase(callerRole)) {
                req.setAttribute("error", "Only administrators can register new users.");
                req.getRequestDispatcher("error.jsp").forward(req, resp);
                return;
            }
        }
 
        // ── Read form fields ──────────────────────────────
        String firstName = req.getParameter("firstName");
        String lastName  = req.getParameter("lastName");
        String username  = req.getParameter("username");
        String email     = req.getParameter("email");
        String password  = req.getParameter("password");
        String confirm   = req.getParameter("confirmPassword");
        String gender    = req.getParameter("gender");
        String phone     = req.getParameter("phone");
        String role      = req.getParameter("role");
        String status    = req.getParameter("status");
 
        // Keep plain-text password for email BEFORE any hashing by DAO
        String plainPassword = password;
 
        // ── Validation ────────────────────────────────────
        if (isBlank(firstName) || isBlank(lastName) || isBlank(username)
         || isBlank(password)  || isBlank(gender)   || isBlank(role)) {
            req.setAttribute("error", "All required fields must be filled.");
            req.getRequestDispatcher("adminRegister.jsp").forward(req, resp);
            return;
        }
        if (!password.equals(confirm)) {
            req.setAttribute("error", "Passwords do not match.");
            req.getRequestDispatcher("adminRegister.jsp").forward(req, resp);
            return;
        }
        if (password.length() < 8) {
            req.setAttribute("error", "Password must be at least 8 characters.");
            req.getRequestDispatcher("adminRegister.jsp").forward(req, resp);
            return;
        }
        if (!role.matches("admin|staff|viewer")) {
            req.setAttribute("error", "Invalid role selected.");
            req.getRequestDispatcher("adminRegister.jsp").forward(req, resp);
            return;
        }
        if (userDAO.usernameExists(username.trim())) {
            req.setAttribute("error", "Username '" + username + "' is already taken.");
            req.getRequestDispatcher("adminRegister.jsp").forward(req, resp);
            return;
        }
 
        // ── Build & save user ─────────────────────────────
        User newUser = new User(
            firstName.trim(), lastName.trim(),
            username.trim(), email,
            password,   // DAO hashes internally
            gender,
            phone,
            role,
            (status != null ? status : "active")
        );
 
        boolean saved = userDAO.createUser(newUser);
 
        if (saved) {
            // ── FIX 4: Send credentials email to the new user ──────────────
            if (email != null && !email.trim().isEmpty()) {
                final String fe       = email.trim();
                final String fn       = firstName.trim() + " " + lastName.trim();
                final String fu       = username.trim();
                final String fp       = plainPassword; // plain-text (before DAO hashing)
                final String fr       = role;
                final String loginUrl = req.getScheme() + "://" +
                                        req.getServerName() + ":" + req.getServerPort() +
                                        req.getContextPath() + "/login.jsp";
                new Thread(() ->
                    EmailService.sendStaffCredentials(fe, fn, fu, fp, fr, loginUrl)
                ).start();
            }
            // ✅ After successful registration, go to admin dashboard
            resp.sendRedirect(req.getContextPath() + "/adminDashboard.jsp?msg=Admin+registered+successfully");
        } else {
            req.setAttribute("error", "Registration failed. Try again.");
            req.getRequestDispatcher("adminRegister.jsp").forward(req, resp);
        }
    }
 
    private boolean isBlank(String s) {
        return s == null || s.trim().isEmpty();
    }
}
 