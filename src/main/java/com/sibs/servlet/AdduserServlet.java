package com.sibs.servlet;
 
import com.sibs.dao.CustomerDAO;
import com.sibs.dao.UserDAO;
import com.sibs.model.Customer;
import com.sibs.model.User;
import com.sibs.dao.EmailService;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;
import java.io.IOException;
 
/**
 * Handles adding staff, viewer, delivery_staff, and customer accounts.
 * After saving, sends login-credential email to the staff/delivery_staff.
 *
 * URL mapping: /addUser  (POST)
 */
public class AdduserServlet extends HttpServlet {
 
    private final UserDAO     userDAO     = new UserDAO();
    private final CustomerDAO customerDAO = new CustomerDAO();
 
    // ── Change this to your deployed URL ──────────────────────────────────
    private static final String SITE_URL = "http://localhost:8080/BillSync"; // no trailing slash
 
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        // ── Session guard ────────────────────────────────────
        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("userId") == null) {
            resp.sendRedirect("login.jsp"); return;
        }
        if (!"admin".equalsIgnoreCase((String) session.getAttribute("role"))) {
            resp.sendRedirect("adminDashboard.jsp"); return;
        }
 
        // ── Read common fields ───────────────────────────────
        String userType  = req.getParameter("userType"); // staff | delivery_staff | customer
        String firstName = req.getParameter("firstName");
        String lastName  = req.getParameter("lastName");
        String email     = req.getParameter("email");
        String phone     = req.getParameter("phone");
        String gender    = req.getParameter("gender");
 
        // ── Validate common fields ───────────────────────────
        if (isBlank(firstName) || isBlank(lastName) || isBlank(gender)) {
            req.setAttribute("error", "First name, last name and gender are required.");
            req.getRequestDispatcher("addUser.jsp").forward(req, resp);
            return;
        }
 
        boolean saved = false;
 
        // ══════════════════════════════════════════════════════
        // STAFF / VIEWER — users table (role = staff or viewer)
        // ══════════════════════════════════════════════════════
        if ("staff".equalsIgnoreCase(userType)) {
 
            String username = req.getParameter("username");
            String password = req.getParameter("password");
            String confirm  = req.getParameter("confirmPassword");
            String role     = req.getParameter("role");      // staff | viewer
            String status   = req.getParameter("status");
 
            String validationError = validateStaffFields(username, password, confirm, role);
            if (validationError != null) {
                req.setAttribute("error", validationError);
                req.getRequestDispatcher("addUser.jsp").forward(req, resp);
                return;
            }
            if (userDAO.usernameExists(username.trim())) {
                req.setAttribute("error", "Username '" + username + "' is already taken.");
                req.getRequestDispatcher("addUser.jsp").forward(req, resp);
                return;
            }
 
            User user = new User(
                firstName.trim(), lastName.trim(),
                username.trim(), email,
                password,
                gender, phone,
                role,
                isBlank(status) ? "active" : status
            );
            saved = userDAO.createUser(user);
 
            if (saved && email != null && !email.trim().isEmpty()) {
                // Send credentials email asynchronously so UI doesn't block
                final String finalEmail    = email.trim();
                final String finalName     = firstName.trim() + " " + lastName.trim();
                final String finalUsername = username.trim();
                final String finalPassword = password;
                final String finalRole     = role;
                final String portalUrl     = SITE_URL + "/login.jsp";
 
                new Thread(() ->
                    EmailService.sendCredentials(finalEmail, finalName,
                        finalUsername, finalPassword, finalRole, portalUrl)
                ).start();
            }
 
        // ══════════════════════════════════════════════════════
        // DELIVERY STAFF — now also in users table
        // ══════════════════════════════════════════════════════
        } else if ("delivery_staff".equalsIgnoreCase(userType)) {
 
            String username      = req.getParameter("username");
            String password      = req.getParameter("password");
            String confirm       = req.getParameter("confirmPassword");
            String vehicleNumber = req.getParameter("vehicleNumber");
            String status        = req.getParameter("status");
 
            String validationError = validateStaffFields(username, password, confirm, "delivery_staff");
            if (validationError != null) {
                req.setAttribute("error", validationError);
                req.getRequestDispatcher("addUser.jsp").forward(req, resp);
                return;
            }
            if (userDAO.usernameExists(username.trim())) {
                req.setAttribute("error", "Username '" + username + "' is already taken.");
                req.getRequestDispatcher("addUser.jsp").forward(req, resp);
                return;
            }
 
            User user = new User(
                firstName.trim(), lastName.trim(),
                username.trim(), email,
                password,
                gender, phone,
                "delivery_staff",
                isBlank(status) ? "active" : status
            );
            user.setVehicleNumber(vehicleNumber);
            saved = userDAO.createUser(user);
 
            if (saved && email != null && !email.trim().isEmpty()) {
                final String finalEmail    = email.trim();
                final String finalName     = firstName.trim() + " " + lastName.trim();
                final String finalUsername = username.trim();
                final String finalPassword = password;
                // Delivery staff login portal
                final String portalUrl     = SITE_URL + "/delivery";
 
                new Thread(() ->
                    EmailService.sendCredentials(finalEmail, finalName,
                        finalUsername, finalPassword, "delivery_staff", portalUrl)
                ).start();
            }
 
        // ══════════════════════════════════════════════════════
        // CUSTOMER — customers table (unchanged)
        // ══════════════════════════════════════════════════════
        } else if ("customer".equalsIgnoreCase(userType)) {
 
            String address          = req.getParameter("address");
            String city             = req.getParameter("city");
            String custPassword     = req.getParameter("customerPassword");
            String customerUsername = req.getParameter("customerUsername");
 
            if (isBlank(custPassword) || custPassword.length() < 8) {
                req.setAttribute("error", "Customer password must be at least 8 characters.");
                req.getRequestDispatcher("addUser.jsp").forward(req, resp);
                return;
            }
            if (isBlank(customerUsername)) {
                req.setAttribute("error", "Username is required for customer.");
                req.getRequestDispatcher("addUser.jsp").forward(req, resp);
                return;
            }
 
            Customer customer = new Customer();
            customer.setFirstName(firstName.trim());
            customer.setLastName(lastName.trim());
            customer.setEmail(email);
            customer.setPhone(phone);
            customer.setGender(gender);
            customer.setAddress(address);
            customer.setCity(city);
            customer.setUsername(customerUsername);
            customer.setPassword(custPassword);
            customer.setStatus("active");
 
            saved = customerDAO.createCustomer(customer);
        }
 
        // ── Result ───────────────────────────────────────────
        if (saved) {
            String typeLabel;
            if      ("delivery_staff".equalsIgnoreCase(userType)) typeLabel = "Delivery Staff";
            else if ("customer".equalsIgnoreCase(userType))       typeLabel = "Customer";
            else                                                   typeLabel = "Staff";
 
            req.setAttribute("success", typeLabel + " registered successfully!" +
                (!"customer".equalsIgnoreCase(userType) ? " Credentials emailed." : ""));
        } else {
            req.setAttribute("error", "Registration failed — username may already exist.");
        }
        req.getRequestDispatcher("addUser.jsp").forward(req, resp);
    }
 
    // ── Helpers ──────────────────────────────────────────────
    private String validateStaffFields(String username, String password,
                                        String confirm, String role) {
        if (isBlank(username))             return "Username is required.";
        if (isBlank(password))             return "Password is required.";
        if (isBlank(role))                 return "Role is required.";
        if (!password.equals(confirm))     return "Passwords do not match.";
        if (password.length() < 8)         return "Password must be at least 8 characters.";
        return null;
    }
 
    private boolean isBlank(String s) {
        return s == null || s.trim().isEmpty();
    }
}
 