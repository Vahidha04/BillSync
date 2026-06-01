package com.sibs.servlet;
 
import com.sibs.dao.CustomerDAO;
import com.sibs.dao.EmailService;
import com.sibs.model.Customer;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
 
public class CustomerRegisterServlet extends HttpServlet {
 
    private final CustomerDAO customerDAO = new CustomerDAO();
 
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        // ── Read fields ──────────────────────────────────────────────
        String firstName = req.getParameter("firstName");
        String lastName  = req.getParameter("lastName");
        String username  = req.getParameter("username");
        String email     = req.getParameter("email");
        String phone     = req.getParameter("phone");
        String gender    = req.getParameter("gender");
        String address   = req.getParameter("address");
        String city      = req.getParameter("city");
        String password  = req.getParameter("password");
        String confirm   = req.getParameter("confirmPassword");
 
        // ── Validate ─────────────────────────────────────────────────
        if (isBlank(firstName) || isBlank(lastName) ||
            isBlank(username)  || isBlank(password) || isBlank(gender)) {
            req.setAttribute("error", "All required fields must be filled.");
            req.getRequestDispatcher("customerRegister.jsp").forward(req, resp);
            return;
        }
 
        if (!password.equals(confirm)) {
            req.setAttribute("error", "Passwords do not match.");
            req.getRequestDispatcher("customerRegister.jsp").forward(req, resp);
            return;
        }
 
        if (password.length() < 8) {
            req.setAttribute("error", "Password must be at least 8 characters.");
            req.getRequestDispatcher("customerRegister.jsp").forward(req, resp);
            return;
        }
 
        if (customerDAO.usernameExists(username.trim())) {
            req.setAttribute("error", "Username '" + username + "' is already taken.");
            req.getRequestDispatcher("customerRegister.jsp").forward(req, resp);
            return;
        }
 
        // ── Build customer ───────────────────────────────────────────
        Customer customer = new Customer();
        customer.setFirstName(firstName.trim());
        customer.setLastName(lastName.trim());
        customer.setUsername(username.trim());
        customer.setEmail(email);
        customer.setPhone(phone);
        customer.setGender(gender);
        customer.setAddress(address);
        customer.setCity(city);
        customer.setPassword(password); // DAO hashes it internally
        customer.setStatus("active");
 
        // Keep plain-text password for email BEFORE DAO hashes it
        String plainPassword = password;
 
        boolean saved = customerDAO.createCustomer(customer);
 
        if (saved) {
            // ── Send welcome email ───────────────────────────────────
            String loginUrl = req.getScheme() + "://" +
                              req.getServerName() + ":" +
                              req.getServerPort() +
                              req.getContextPath() + "/login.jsp";
 
            String fullName = firstName.trim() + " " + lastName.trim();
 
            EmailService.sendCustomerWelcome(
                email,               // toEmail
                fullName,            // fullName
                username.trim(),     // username
                plainPassword,       // plain-text password (before hashing)
                loginUrl             // login URL
            );
 
            // ── Redirect to login with success flag ──────────────────
            resp.sendRedirect(req.getContextPath() + "/login.jsp?registered=true");
 
        } else {
            req.setAttribute("error", "Registration failed. Please try again.");
            req.getRequestDispatcher("customerRegister.jsp").forward(req, resp);
        }
    }
 
    // ── Helper ───────────────────────────────────────────────────────
    private boolean isBlank(String s) {
        return s == null || s.trim().isEmpty();
    }
}