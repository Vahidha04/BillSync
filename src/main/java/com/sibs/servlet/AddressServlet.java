package com.sibs.servlet;

import com.sibs.dao.AddressDAO;
import jakarta.servlet.*;
import jakarta.servlet.http.*;

import java.io.IOException;
import java.io.PrintWriter;

public class AddressServlet extends HttpServlet {

    private final AddressDAO addressDAO = new AddressDAO();

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {

        req.setCharacterEncoding("UTF-8");

        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("customerId") == null) {
            resp.sendRedirect("login.jsp");
            return;
        }

        int    customerId = (Integer) session.getAttribute("customerId");
        String action     = req.getParameter("action");
        String ajax       = req.getParameter("ajax"); // "1" if AJAX call
        String returnTo   = req.getParameter("returnTo");
     // Temporary debug — add right after getting action
        System.out.println("DEBUG AddressServlet: customerId = " + customerId);
        System.out.println("DEBUG AddressServlet: action = " + action);
        System.out.println("DEBUG AddressServlet: ajax = " + ajax);
        System.out.println("DEBUG AddressServlet: addressText = " + req.getParameter("addressText"));
        System.out.println("DEBUG AddressServlet: label = " + req.getParameter("label"));

        // Also print ALL parameter names to catch any encoding issue
        System.out.println("DEBUG AddressServlet: all params = " + req.getParameterMap().keySet());
        // ── ADD ──────────────────────────────────────────────────
        if ("add".equals(action)) {

            String label       = req.getParameter("label");
            String addressText = req.getParameter("addressText"); // AJAX path

            // If addressText not sent directly, build it from fields (form path)
            if (addressText == null || addressText.isBlank()) {
                String flat     = req.getParameter("flat");
                String street   = req.getParameter("street");
                String landmark = req.getParameter("landmark");
                String city     = req.getParameter("city");
                String state    = req.getParameter("state");
                String pin      = req.getParameter("pin");
                String phone    = req.getParameter("phone");

                StringBuilder sb = new StringBuilder();
                if (flat     != null && !flat.isBlank())     sb.append(flat);
                if (street   != null && !street.isBlank())   sb.append(", ").append(street);
                if (landmark != null && !landmark.isBlank()) sb.append("\nNear: ").append(landmark);
                if (city     != null && !city.isBlank())     sb.append("\n").append(city);
                if (state    != null && !state.isBlank())    sb.append(", ").append(state);
                if (pin      != null && !pin.isBlank())      sb.append(" - ").append(pin);
                if (phone    != null && !phone.isBlank())    sb.append("\nPhone: ").append(phone);
                addressText = sb.toString().trim();
            }

            if (label == null || label.isBlank()) label = "Home";

            if (addressText.isBlank()) {
                sendJson(resp, false, "Address cannot be empty");
                return;
            }

            boolean ok = addressDAO.addAddress(customerId, label, addressText, false);

            if ("1".equals(ajax)) {
                sendJson(resp, ok, ok ? "Address saved" : "Failed to save address");
            } else {
                resp.sendRedirect(returnTo != null ? returnTo
                        : "customerDashboard.jsp?tab=profile&msg=addr_added");
            }

        // ── REMOVE ───────────────────────────────────────────────
        } else if ("remove".equals(action)) {
            int addressId = Integer.parseInt(req.getParameter("addressId"));
            addressDAO.removeAddress(addressId, customerId);

            if ("1".equals(ajax)) {
                sendJson(resp, true, "Removed");
            } else {
                resp.sendRedirect(returnTo != null ? returnTo
                        : "customerDashboard.jsp?tab=profile");
            }

        // ── SET DEFAULT ──────────────────────────────────────────
        } else if ("setDefault".equals(action)) {
            int addressId = Integer.parseInt(req.getParameter("addressId"));
            boolean ok = addressDAO.setDefault(addressId, customerId);

            if ("1".equals(ajax)) {
                sendJson(resp, ok, ok ? "Default updated" : "Failed");
            } else {
                resp.sendRedirect(returnTo != null ? returnTo
                        : "customerDashboard.jsp?tab=profile");
            }

        } else {
            sendJson(resp, false, "Unknown action");
        }
    }

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        doPost(req, resp);
    }

    private void sendJson(HttpServletResponse resp, boolean success, String msg)
            throws IOException {
        resp.setContentType("application/json");
        resp.setCharacterEncoding("UTF-8");
        resp.getWriter().print("{\"success\":" + success + ",\"message\":\"" + msg + "\"}");
        resp.getWriter().flush();
    }
}