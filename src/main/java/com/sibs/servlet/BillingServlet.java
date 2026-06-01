package com.sibs.servlet;
 
import com.sibs.dao.BillDAO;
import com.sibs.dao.CustomerDAO;
import com.sibs.dao.DBConnection;
import com.sibs.dao.CartDAO;
import com.sibs.model.Bill;
import com.sibs.model.BillItem;
import com.sibs.model.CartItem;
import com.sibs.model.Customer;
import jakarta.servlet.*;
import jakarta.servlet.http.*;
import java.io.IOException;
import java.io.PrintWriter;
import java.math.BigDecimal;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.util.List;
import java.sql.ResultSet;
public class BillingServlet extends HttpServlet {
 
    private final BillDAO     billDAO     = new BillDAO();
    private final CustomerDAO customerDAO = new CustomerDAO();
 
    // ── GET: list / view / viewJson ───────────────────────────────────
    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        String action = req.getParameter("action");
        if (action == null) action = "list";
 
        HttpSession session = req.getSession(false);
        String role      = (session != null) ? (String) session.getAttribute("role") : null;
        String roleUpper = (role != null) ? role.toUpperCase() : "";
 
        switch (action) {
 
            case "list" -> {
                if (!roleUpper.equals("ADMIN") && !roleUpper.equals("STAFF")) {
                    resp.sendRedirect("login.jsp?msg=access_denied");
                    return;
                }
                // ── Mark all bills as read when staff opens the list ──
                try (Connection c = DBConnection.getConnection();
                     PreparedStatement ps = c.prepareStatement(
                         "INSERT INTO staff_bill_alerts (bill_id, is_read) " +
                         "SELECT bill_id, 1 FROM bills " +
                         "ON DUPLICATE KEY UPDATE is_read = 1")) {
                    ps.executeUpdate();
                } catch (Exception ignored) {}
                String orderFilter   = req.getParameter("orderStatus");
                String paymentFilter = req.getParameter("paymentStatus");
                int page = 1;
                try { page = Integer.parseInt(req.getParameter("page")); }
                catch (Exception ignored) {}
 
                List<Bill> bills = billDAO.getAllBillsPaged(orderFilter, paymentFilter);
                BigDecimal revenue = billDAO.getTodayRevenue();
                int        count   = billDAO.getTodayCount();
 
                req.setAttribute("bills",         bills);
                req.setAttribute("currentPage",   page);
                req.setAttribute("orderFilter",   orderFilter   != null ? orderFilter   : "");
                req.setAttribute("paymentFilter", paymentFilter != null ? paymentFilter : "");
                req.setAttribute("todayRevenue",  revenue);
                req.setAttribute("todayCount",    count);
                req.getRequestDispatcher("billList.jsp").forward(req, resp);
            }
 
            case "view" -> {
                int  billId = Integer.parseInt(req.getParameter("billId"));
                Bill bill   = billDAO.getBillWithItems(billId);
                req.setAttribute("bill", bill);
                req.getRequestDispatcher("viewBill.jsp").forward(req, resp);
            }
 
            case "viewJson" -> {
                resp.setContentType("application/json");
                resp.setCharacterEncoding("UTF-8");
                PrintWriter out = resp.getWriter();
 
                int billId = 0;
                try { billId = Integer.parseInt(req.getParameter("billId")); }
                catch (Exception ignored) {}
 
                Bill bill = billDAO.getBillWithItems(billId);
                if (bill == null) { out.print("{\"error\":\"Bill not found\"}"); return; }
 
                Customer customer = null;
                if (bill.getCustomerId() > 0) {
                    customer = customerDAO.getCustomerById(bill.getCustomerId());
                }
 
                StringBuilder json = new StringBuilder();
                json.append("{");
                json.append("\"bill\":{");
                json.append("\"billId\":").append(bill.getBillId()).append(",");
                json.append("\"customerName\":").append(jsonStr(bill.getCustomerName())).append(",");
                json.append("\"customerPhone\":").append(jsonStr(bill.getCustomerPhone())).append(",");
                json.append("\"shippingAddress\":").append(jsonStr(bill.getShippingAddress())).append(",");
                json.append("\"billDate\":").append(jsonStr(bill.getBillDate() != null ? bill.getBillDate().toString() : null)).append(",");
                json.append("\"paymentMethod\":").append(jsonStr(bill.getPaymentMethod())).append(",");
                json.append("\"orderStatus\":").append(jsonStr(bill.getOrderStatus())).append(",");
                json.append("\"paymentStatus\":").append(jsonStr(bill.getPaymentStatus())).append(",");
                json.append("\"subtotal\":").append(bill.getSubtotal()).append(",");
                json.append("\"totalDiscount\":").append(bill.getTotalDiscount()).append(",");
                json.append("\"totalTax\":").append(bill.getTotalTax()).append(",");
                json.append("\"totalAmount\":").append(bill.getTotalAmount()).append(",");
                json.append("\"deliveryCharge\":").append(
                    bill.getDeliveryCharge() != null ? bill.getDeliveryCharge() : BigDecimal.ZERO
                );
                json.append("},");
                if (customer != null) {
                    json.append("\"customer\":{");
                    json.append("\"id\":").append(customer.getId()).append(",");
                    json.append("\"firstName\":").append(jsonStr(customer.getFirstName())).append(",");
                    json.append("\"lastName\":").append(jsonStr(customer.getLastName())).append(",");
                    json.append("\"username\":").append(jsonStr(customer.getUsername())).append(",");
                    json.append("\"email\":").append(jsonStr(customer.getEmail())).append(",");
                    json.append("\"phone\":").append(jsonStr(customer.getPhone())).append(",");
                    json.append("\"gender\":").append(jsonStr(customer.getGender())).append(",");
                    json.append("\"city\":").append(jsonStr(customer.getCity())).append(",");
                    json.append("\"address\":").append(jsonStr(customer.getAddress())).append(",");
                    json.append("\"status\":").append(jsonStr(customer.getStatus()));
                    json.append("},");
                } else {
                    json.append("\"customer\":null,");
                }
 
                json.append("\"items\":[");
                List<BillItem> items = bill.getItems();
                if (items != null) {
                    for (int i = 0; i < items.size(); i++) {
                        BillItem item = items.get(i);
                        if (i > 0) json.append(",");
                        json.append("{");
                        json.append("\"productName\":").append(jsonStr(item.getProductName())).append(",");
                        json.append("\"quantity\":").append(item.getQuantity()).append(",");
                        json.append("\"unitPrice\":").append(item.getUnitPrice()).append(",");
                        json.append("\"discountPct\":").append(item.getDiscountPct()).append(",");
                        json.append("\"gstPct\":").append(item.getGstPct()).append(",");
                        json.append("\"discountAmount\":").append(item.getDiscountAmount()).append(",");
                        json.append("\"taxAmount\":").append(item.getTaxAmount()).append(",");
                        json.append("\"lineTotal\":").append(item.getLineTotal());
                        json.append("}");
                    }
                }
                json.append("]}");
                out.print(json.toString());
            }
 
            default -> resp.sendRedirect("billing?action=list");
        }
    }
 
    // ── POST: checkout / updateOrder / updatePayment / cancel ─────────
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        String      action  = req.getParameter("action");
        HttpSession session = req.getSession(false);
 
        String role      = (session != null) ? (String) session.getAttribute("role") : null;
        String roleUpper = (role != null) ? role.toUpperCase() : "";
 
        switch (action != null ? action : "") {
 
            // ── Customer checkout ─────────────────────────────────────
        case "checkout" -> {
            if (session == null || session.getAttribute("customerId") == null) {
                resp.sendRedirect("login.jsp?msg=session_expired");
                return;
            }

            int    customerId    = (Integer) session.getAttribute("customerId");
            String customerName  = (String)  session.getAttribute("fullName");
            String customerPhone = (String)  session.getAttribute("phone");
            String paymentMethod = req.getParameter("paymentMode");
            String notes         = req.getParameter("notes");
            if (paymentMethod == null || paymentMethod.isBlank()) paymentMethod = "Cash";

            // ── ALWAYS apply the chosen shipping address ──────────────────────
            String shippingAddress = req.getParameter("shippingAddress");
            if (shippingAddress != null && !shippingAddress.trim().isEmpty()) {
                session.setAttribute("shippingAddress", shippingAddress);
                session.setAttribute("address",         shippingAddress); // always override

                String extractedCity  = "";
                String extractedPhone = "";
                for (String line : shippingAddress.split("\n")) {
                    String t = line.trim();
                    if (extractedCity.isEmpty()
                            && t.matches(".*,\\s*[A-Za-z ]+\\s*-\\s*\\d{6}.*")) {
                        extractedCity = t.split(",")[0].trim();
                    }
                    if (extractedPhone.isEmpty()
                            && t.toLowerCase().startsWith("phone:")) {
                        extractedPhone = t.replaceFirst("(?i)phone:\\s*", "").trim();
                    }
                }
                if (!extractedCity.isEmpty())  session.setAttribute("city",  extractedCity);
                if (!extractedPhone.isEmpty()) session.setAttribute("phone", extractedPhone);
            }

            CartDAO        cartDAO = new CartDAO();
            List<CartItem> items   = null;
            BigDecimal     total   = BigDecimal.ZERO;

            String productIdParam  = req.getParameter("productId");
            String singleItemParam = req.getParameter("singleItemProductId");

            if (productIdParam != null && !productIdParam.isBlank()) {
                // PATH 1: Direct Buy Now from product card
                try {
                    int    productId   = Integer.parseInt(productIdParam);
                    String productName = req.getParameter("productName");
                    double price       = Double.parseDouble(req.getParameter("price"));
                    String imagePath   = req.getParameter("imagePath") != null
                                         ? req.getParameter("imagePath") : "";
                    int qty = 1;
                    try { qty = Integer.parseInt(req.getParameter("qty")); }
                    catch (Exception ignored) {}

                    CartItem item = new CartItem();
                    item.setProductId(productId);
                    item.setProductName(productName);
                    item.setPrice(price);
                    item.setImagePath(imagePath);
                    item.setQty(qty);
                    items = List.of(item);
                    total = BigDecimal.valueOf(price * qty);
                } catch (Exception e) {
                    resp.sendRedirect("customerDashboard.jsp?tab=products&msg=error");
                    return;
                }

            } else if (singleItemParam != null && !singleItemParam.isBlank()) {
                // PATH 2: Quick Buy — single item from cart
                try {
                    int singleProductId = Integer.parseInt(singleItemParam);
                    List<CartItem> allItems = cartDAO.getCartItems(customerId);
                    CartItem target = allItems.stream()
                            .filter(ci -> ci.getProductId() == singleProductId)
                            .findFirst().orElse(null);
                    if (target == null) {
                        resp.sendRedirect("viewCart.jsp?msg=empty_cart");
                        return;
                    }
                    items = List.of(target);
                    total = BigDecimal.valueOf(target.getPrice() * target.getQty());
                } catch (Exception e) {
                    resp.sendRedirect("viewCart.jsp?msg=bill_error");
                    return;
                }

            } else if ("true".equals(req.getParameter("buyNow"))) {
                // PATH 3: Session-based buyNow (legacy)
                try {
                    int    productId   = (Integer) session.getAttribute("buyNowProductId");
                    String productName = (String)  session.getAttribute("buyNowProductName");
                    double price       = (Double)  session.getAttribute("buyNowPrice");
                    String imagePath   = (String)  session.getAttribute("buyNowImagePath");
                    int    qty         = (Integer) session.getAttribute("buyNowQty");
                    CartItem item = new CartItem();
                    item.setProductId(productId);
                    item.setProductName(productName);
                    item.setPrice(price);
                    item.setImagePath(imagePath);
                    item.setQty(qty);
                    items   = List.of(item);
                    total   = BigDecimal.valueOf(price * qty);
                    session.removeAttribute("buyNowProductId");
                    session.removeAttribute("buyNowProductName");
                    session.removeAttribute("buyNowPrice");
                    session.removeAttribute("buyNowImagePath");
                    session.removeAttribute("buyNowQty");
                } catch (Exception e) {
                    resp.sendRedirect("customerDashboard.jsp?tab=products&msg=error");
                    return;
                }

            } else {
                // PATH 4: Full cart checkout
                items = cartDAO.getCartItems(customerId);
                if (items == null || items.isEmpty()) {
                    resp.sendRedirect("viewCart.jsp?msg=empty_cart");
                    return;
                }
                for (CartItem ci : items) {
                    total = total.add(BigDecimal.valueOf(ci.getPrice() * ci.getQty()));
                }
            }

            session.setAttribute("checkoutItems",    items);
            session.setAttribute("cartTotal",        total);
            session.setAttribute("pendingPayMethod", paymentMethod);
            session.setAttribute("pendingNotes",     notes);

            resp.sendRedirect("checkout.jsp");
        }
 
            // ── Staff/Admin: update order status ─────────────────────
        case "updateOrder" -> {
            if (!roleUpper.equals("ADMIN") && !roleUpper.equals("STAFF")) {
                resp.sendError(HttpServletResponse.SC_FORBIDDEN); return;
            }
            int    billId = Integer.parseInt(req.getParameter("billId"));
            String status = req.getParameter("orderStatus");
            if ("CANCELLED".equals(status)) {
                billDAO.cancelBill(billId);
                // ── Notify customer ──────────────────────────────────
                notifyCustomerByBill(billId,
                    "Order #" + billId + " Cancelled",
                    "Your order #" + billId + " has been cancelled by our team.",
                    "ORDER_CANCELLED");
                resp.sendRedirect("billing?action=list&msg=cancelled");
            } else {
                billDAO.updateOrderStatus(billId, status);
                // ── Notify customer on meaningful status changes ──────
                String[] title   = notifTitle(status, billId);
                String[] message = notifMessage(status, billId);
                if (title != null) notifyCustomerByBill(billId, title[0], message[0], status);
                resp.sendRedirect("billing?action=list&msg=updated");
            }
        }
            // ── Staff/Admin: update payment status ───────────────────
            case "updatePayment" -> {
                if (!roleUpper.equals("ADMIN") && !roleUpper.equals("STAFF")) {
                    resp.sendError(HttpServletResponse.SC_FORBIDDEN); return;
                }
                int    billId = Integer.parseInt(req.getParameter("billId"));
                String status = req.getParameter("paymentStatus");
                billDAO.updatePaymentStatus(billId, status);
                resp.sendRedirect("billing?action=list&msg=updated");
            }
 
            // ── Staff/Admin: cancel bill ─────────────────────────────
            case "cancel" -> {
                if (!roleUpper.equals("ADMIN") && !roleUpper.equals("STAFF")) {
                    resp.sendError(HttpServletResponse.SC_FORBIDDEN); return;
                }
                int billId = Integer.parseInt(req.getParameter("billId"));
                billDAO.cancelBill(billId);
                // ── Notify customer ──────────────────────────────────────
                notifyCustomerByBill(billId,
                    "Order #" + billId + " Cancelled",
                    "Your order #" + billId + " has been cancelled by our support team.",
                    "ORDER_CANCELLED");
                resp.sendRedirect("billing?action=list&msg=cancelled");
            }
            default -> resp.sendRedirect("billing?action=list");
        }
    }
 // ── Notify customer by billId ─────────────────────────────────────────
    private void notifyCustomerByBill(int billId, String title,
            String message, String type) {
        try (Connection conn = DBConnection.getConnection()) {
            int custId = 0;
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT customer_id FROM bills WHERE bill_id=?")) {
                ps.setInt(1, billId);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) custId = rs.getInt(1);
            }
            if (custId == 0) return;
            try (PreparedStatement ps = conn.prepareStatement(
                    "INSERT INTO customer_notifications " +
                    "(user_id, title, message, type, is_read, created_at) " +
                    "VALUES (?, ?, ?, ?, 0, NOW())")) {
                ps.setInt(1, custId);
                ps.setString(2, title);
                ps.setString(3, message);
                ps.setString(4, type);
                ps.executeUpdate();
            }
        } catch (Exception e) {
            System.err.println("[BillingServlet notif] " + e.getMessage());
        }
    }

    // ── Map order status → notification title ────────────────────────────
    private String[] notifTitle(String status, int billId) {
        return switch (status.toUpperCase()) {
            case "CONFIRMED"        -> new String[]{"Order #" + billId + " Confirmed ✅"};
            case "PROCESSING"       -> new String[]{"Order #" + billId + " is Being Processed 🔄"};
            case "PACKED"           -> new String[]{"Order #" + billId + " Packed 📦"};
            case "OUT_FOR_DELIVERY",
                 "SHIPPED"          -> new String[]{"Order #" + billId + " is On the Way! 🛵"};
            case "DELIVERED"        -> new String[]{"Order #" + billId + " Delivered 🏠✅"};
            case "CANCELLED"        -> new String[]{"Order #" + billId + " Cancelled ✖"};
            default                 -> null;
        };
    }

    // ── Map order status → notification message ───────────────────────────
    private String[] notifMessage(String status, int billId) {
        return switch (status.toUpperCase()) {
            case "CONFIRMED"        -> new String[]{"Great news! Your order #" + billId + " has been confirmed and will be prepared shortly."};
            case "PROCESSING"       -> new String[]{"Your order #" + billId + " is currently being prepared by our team."};
            case "PACKED"           -> new String[]{"Your order #" + billId + " is packed and ready for dispatch."};
            case "OUT_FOR_DELIVERY",
                 "SHIPPED"          -> new String[]{"Your order #" + billId + " is out for delivery. Expect it to arrive soon!"};
            case "DELIVERED"        -> new String[]{"Your order #" + billId + " has been delivered successfully. Enjoy your fresh produce! 🥦"};
            case "CANCELLED"        -> new String[]{"Your order #" + billId + " has been cancelled."};
            default                 -> new String[]{""};
        };
    }
    private String jsonStr(String s) {
        if (s == null) return "null";
        return "\"" + s.replace("\\", "\\\\").replace("\"", "\\\"")
                       .replace("\n", "\\n").replace("\r", "\\r").replace("\t", "\\t") + "\"";
    }
}
 