package com.sibs.servlet;
 
import com.sibs.dao.BillDAO;
import com.sibs.dao.PaymentDAO;
import com.sibs.model.Bill;
import com.sibs.model.CartItem;
import com.sibs.model.Payment;
import com.sibs.dao.EmailService;
 
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;
 
import org.json.JSONObject;
 
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.math.BigDecimal;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.List;
 
public class RazorpayServlet extends HttpServlet {
 
    private static final String RZP_KEY_ID     = "rzp_test_SsFXlDZxUx9KqR";
    private static final String RZP_KEY_SECRET = "om5jXDZncESPuavtk4aKlFaC";
    private static final String CURRENCY       = "INR";
 
    /** Maximum payment retry attempts per order */
    private static final int MAX_PAYMENT_ATTEMPTS = 3;
 
    private static final String SITE_URL = "https://yoursite.com"; // update this
 
    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        String action = req.getParameter("action");
        if (action == null) action = "";
        switch (action) {
            case "create":      handleCreateOrder(req, resp);   break;
            case "retrySetup":  handleRetrySetup(req, resp);    break;
            default:            resp.sendError(HttpServletResponse.SC_BAD_REQUEST);
        }
    }
 
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        String action = req.getParameter("action");
        if (action == null) action = "";
        switch (action) {
            case "verify":        handleVerifyPayment(req, resp);    break;
            case "saveDelivery":  handleSaveDelivery(req, resp);     break;
            case "paymentFailed": handlePaymentFailed(req, resp);    break;
            case "cod":           handleCODOrder(req, resp);         break;
            case "codOnlinePay":  handleCodOnlinePayment(req, resp); break;
            case "walletPay":     handleWalletPayment(req, resp);    break;  // ← ADD THIS
            default:              handleWebhook(req, resp);
        }
    }
 
 
    // ── STEP 0: Save delivery charge ──────────────────────────────────────
    private void handleSaveDelivery(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        HttpSession session = req.getSession(false);
        if (session == null) { resp.setStatus(200); return; }
        try {
            session.setAttribute("deliveryCharge", new BigDecimal(req.getParameter("deliveryCharge")));
            session.setAttribute("distanceKm",     Double.parseDouble(req.getParameter("distanceKm")));
            session.setAttribute("customerLat",    Double.parseDouble(req.getParameter("customerLat")));
            session.setAttribute("customerLng",    Double.parseDouble(req.getParameter("customerLng")));
        } catch (Exception ignored) {}
        resp.setStatus(200);
    }
 
    // ── RETRY SETUP: Restore session from a failed/unpaid bill ────────────
    @SuppressWarnings("unchecked")
    private void handleRetrySetup(HttpServletRequest req, HttpServletResponse resp)
            throws IOException, ServletException {
        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("customerId") == null) {
            resp.sendRedirect("login.jsp?msg=session_expired"); return;
        }
        try {
            int billId     = Integer.parseInt(req.getParameter("billId"));
            int customerId = (Integer) session.getAttribute("customerId");
 
            BillDAO billDAO = new BillDAO();
 
            // Security: verify the bill belongs to this customer
            Bill bill = billDAO.getBillById(billId);
            if (bill == null || bill.getCustomerId() != customerId) {
                resp.sendRedirect("myOrders.jsp?msg=not_found"); return;
            }
 
            // Check attempt limit before allowing retry
            int attempts = new PaymentDAO().getAttemptCount(billId);
            if (attempts >= MAX_PAYMENT_ATTEMPTS) {
                resp.sendRedirect("myOrders.jsp?msg=max_attempts"); return;
            }
 
            // Restore checkout session from the existing bill
            List<CartItem> items = billDAO.getBillItems(billId);
            BigDecimal total     = billDAO.getBillTotal(billId);
            if (total == null) total = BigDecimal.ZERO;
 
            // Subtract delivery charge to get item subtotal
            BigDecimal dc = billDAO.getDeliveryCharge(billId);
            if (dc == null) dc = BigDecimal.ZERO;
            BigDecimal subtotal = total.subtract(dc);
 
            session.setAttribute("checkoutItems",  items);
            session.setAttribute("cartTotal",      subtotal);
            session.setAttribute("deliveryCharge", dc);
            session.setAttribute("retryBillId",    billId);
 
            resp.sendRedirect("checkout.jsp?retry=true&billId=" + billId);
 
        } catch (NumberFormatException e) {
            resp.sendRedirect("myOrders.jsp?msg=invalid");
        } catch (Exception e) {
            e.printStackTrace();
            resp.sendRedirect("myOrders.jsp?msg=error");
        }
    }
 
    // ── STEP 1: Create Razorpay order ─────────────────────────────────────
    private void handleCreateOrder(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("customerId") == null) {
            resp.sendError(HttpServletResponse.SC_UNAUTHORIZED); return;
        }
 
        // ── Check retry attempt limit ─────────────────────────────────────
        Integer billId = (Integer) session.getAttribute("retryBillId");
        if (billId != null) {
            try {
                int attempts = new PaymentDAO().getAttemptCount(billId);
                if (attempts >= MAX_PAYMENT_ATTEMPTS) {
                    resp.setContentType("application/json");
                    resp.getWriter().write("{\"error\":\"Maximum payment attempts (" +
                        MAX_PAYMENT_ATTEMPTS + ") reached. Please contact support.\"}");
                    return;
                }
            } catch (Exception e) {
                e.printStackTrace();
            }
        }
 
        BigDecimal subtotal = (BigDecimal) session.getAttribute("cartTotal");
        if (subtotal == null) {
            resp.sendError(HttpServletResponse.SC_BAD_REQUEST, "Cart total not found"); return;
        }
        BigDecimal deliveryCharge = (BigDecimal) session.getAttribute("deliveryCharge");
        if (deliveryCharge == null) deliveryCharge = BigDecimal.ZERO;
        BigDecimal grandTotal = subtotal.add(deliveryCharge);
        long amountInPaise = grandTotal.multiply(BigDecimal.valueOf(100)).longValue();
 
        try {
            JSONObject orderReq = new JSONObject();
            orderReq.put("amount",   amountInPaise);
            orderReq.put("currency", CURRENCY);
            orderReq.put("receipt",  "rcpt_" + System.currentTimeMillis());
 
            URL url = new URL("https://api.razorpay.com/v1/orders");
            HttpURLConnection conn = (HttpURLConnection) url.openConnection();
            conn.setRequestMethod("POST");
            conn.setRequestProperty("Content-Type", "application/json");
            String auth = Base64.getEncoder().encodeToString(
                    (RZP_KEY_ID + ":" + RZP_KEY_SECRET).getBytes(StandardCharsets.UTF_8));
            conn.setRequestProperty("Authorization", "Basic " + auth);
            conn.setDoOutput(true);
            try (OutputStream os = conn.getOutputStream()) {
                os.write(orderReq.toString().getBytes(StandardCharsets.UTF_8));
            }
 
            if (conn.getResponseCode() != 200) {
                resp.setContentType("application/json");
                resp.getWriter().write("{\"error\":\"Razorpay API error: " + conn.getResponseCode() + "\"}");
                return;
            }
 
            byte[] bytes = conn.getInputStream().readAllBytes();
            JSONObject rzpResp = new JSONObject(new String(bytes, StandardCharsets.UTF_8));
            String rzpOrderId = rzpResp.getString("id");
            session.setAttribute("rzpOrderId", rzpOrderId);
 
            JSONObject result = new JSONObject();
            result.put("rzp_order_id",   rzpOrderId);
            result.put("key_id",         RZP_KEY_ID);
            result.put("amount",         amountInPaise);
            result.put("currency",       CURRENCY);
            result.put("attempts_left",  MAX_PAYMENT_ATTEMPTS -
                (billId != null ? getAttemptsSafe(billId) : 0));
 
            resp.setContentType("application/json;charset=UTF-8");
            resp.getWriter().write(result.toString());
 
        } catch (Exception e) {
            resp.setContentType("application/json");
            resp.getWriter().write("{\"error\":\"" + e.getMessage() + "\"}");
        }
    }
 
    // ── STEP 2: Verify payment + create bill ──────────────────────────────
    @SuppressWarnings("unchecked")
    private void handleVerifyPayment(HttpServletRequest req, HttpServletResponse resp)
            throws IOException, ServletException {
        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("customerId") == null) {
            resp.sendRedirect("login.jsp?msg=session_expired"); return;
        }
     
        String rzpPaymentId  = req.getParameter("razorpay_payment_id");
        String rzpOrderId    = req.getParameter("razorpay_order_id");
        String rzpSignature  = req.getParameter("razorpay_signature");
        String paymentMethod = req.getParameter("payment_method");
        if (paymentMethod == null || paymentMethod.isEmpty()) paymentMethod = "CARD";
     
        // ── HMAC-SHA256 verification ──────────────────────────────────────
        boolean valid = false;
        try {
            String payload = rzpOrderId + "|" + rzpPaymentId;
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(RZP_KEY_SECRET.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            byte[] hash = mac.doFinal(payload.getBytes(StandardCharsets.UTF_8));
            StringBuilder sb = new StringBuilder();
            for (byte b : hash) sb.append(String.format("%02x", b));
            valid = sb.toString().equals(rzpSignature);
        } catch (Exception e) { valid = false; }
     
        if (!valid) {
            // REQ-2: Set error and go to myOrders so popup appears
            session.setAttribute("paymentError",
                    "Payment verification failed. Please try again or contact support.");
            resp.sendRedirect("myOrders.jsp"); return;   // ← changed from checkout.jsp
        }
        BigDecimal subtotalTemp    = (BigDecimal) session.getAttribute("cartTotal");
        BigDecimal delivChargeTemp = (BigDecimal) session.getAttribute("deliveryCharge");
        if (subtotalTemp    == null) subtotalTemp    = BigDecimal.ZERO;
        if (delivChargeTemp == null) delivChargeTemp = BigDecimal.ZERO;
        long capturePaise = subtotalTemp.add(delivChargeTemp)
                                        .multiply(BigDecimal.valueOf(100))
                                        .longValue();
        capturePayment(rzpPaymentId, capturePaise);
     
        // ── Duplicate guard ───────────────────────────────────────────────
        try {
            if (new PaymentDAO().paymentExists(rzpPaymentId)) {
                session.setAttribute("paymentError", "This payment was already processed.");
                resp.sendRedirect("myOrders.jsp"); return;
            }
        } catch (Exception ignored) {}
     
        // ── COD online payment: cod_bill_id param overrides retryBillId ──
        Integer retryBillId = (Integer) session.getAttribute("retryBillId");
        String codBillIdParam = req.getParameter("cod_bill_id");
        if (codBillIdParam != null && !codBillIdParam.isEmpty() && retryBillId == null) {
            try {
                retryBillId = Integer.parseInt(codBillIdParam);
                session.setAttribute("retryBillId", retryBillId);
            } catch (NumberFormatException ignored) {}
        }
     
        try {
            int    customerId    = (int)    session.getAttribute("customerId");
            String customerName  = (String) session.getAttribute("fullName");
            String customerPhone = (String) session.getAttribute("phone");
            String notes         = (String) session.getAttribute("pendingNotes");
            if (customerName  == null) customerName  = "";
            if (customerPhone == null) customerPhone = "";
     
            List<CartItem> items   = (List<CartItem>) session.getAttribute("checkoutItems");
            BigDecimal subtotal    = (BigDecimal) session.getAttribute("cartTotal");
            BigDecimal delivCharge = (BigDecimal) session.getAttribute("deliveryCharge");
            if (delivCharge == null) delivCharge = BigDecimal.ZERO;
            BigDecimal grandTotal  = subtotal.add(delivCharge);
     
            String deliveryAddr  = req.getParameter("delivery_address");
            String deliveryCity  = req.getParameter("delivery_city");
            String deliveryNotes = req.getParameter("notes");
            if (deliveryNotes == null || deliveryNotes.isEmpty()) deliveryNotes = notes;
            String shippingAddress = (deliveryAddr != null ? deliveryAddr : "") +
                                     (deliveryCity != null ? ", " + deliveryCity : "");
     
            BillDAO billDAO = new BillDAO();
            int billId;
     
            if (retryBillId != null) {
                billId = retryBillId;
                billDAO.updateShippingAddress(billId, shippingAddress);
            } else {
                billId = billDAO.createBillFromCart(
                        customerId, customerName, customerPhone,
                        mapPaymentMethod(paymentMethod), items, deliveryNotes);
     
                if (billId <= 0) {
                    // REQ-2: send to myOrders with failure popup
                    session.setAttribute("paymentError", billId == -2
                        ? "Some items ran out of stock while processing payment. Please contact support."
                        : "Order could not be saved after payment. Please contact support immediately.");
                    resp.sendRedirect("myOrders.jsp"); return;  // ← changed
                }
                billDAO.updateShippingAddress(billId, shippingAddress);
            }
     
            billDAO.updateRazorpayDetails(billId, rzpOrderId, rzpPaymentId, rzpSignature,
                    delivCharge, (Double) session.getAttribute("distanceKm"));
     
            Payment payment = new Payment();
            payment.setOrderId(billId);
            payment.setCustomerId(customerId);
            payment.setPaymentMethod(paymentMethod.toUpperCase());
            payment.setAmount(grandTotal);
            payment.setStatus("SUCCESS");
            payment.setTransactionId(rzpPaymentId);
            payment.setRazorpayOrderId(rzpOrderId);
            payment.setRazorpaySignature(rzpSignature);
            new PaymentDAO().recordPayment(payment);
     
            billDAO.updatePaymentStatus(billId, "PAID");
     
            String dcParam = delivCharge.toPlainString();
            clearCheckoutSession(session);
            resp.sendRedirect("billReceipt.jsp?billId=" + billId + "&paid=true&dc=" + dcParam);
     
        } catch (Exception e) {
            e.printStackTrace();
            // REQ-2: go to myOrders so popup appears
            session.setAttribute("paymentError", "Order could not be saved: " + e.getMessage());
            resp.sendRedirect("myOrders.jsp");  // ← changed from checkout.jsp
        }
    }
 // =========================================================================
    // Capture Razorpay Payment (required before refund)
    // =========================================================================
    private void capturePayment(String paymentId, long amountPaise) {
        try {
            URL url = new URL(
                "https://api.razorpay.com/v1/payments/" + paymentId + "/capture");
            HttpURLConnection con = (HttpURLConnection) url.openConnection();
            con.setRequestMethod("POST");
            con.setDoOutput(true);
            con.setConnectTimeout(10_000);
            con.setReadTimeout(15_000);

            String auth = Base64.getEncoder().encodeToString(
                (RZP_KEY_ID + ":" + RZP_KEY_SECRET)
                .getBytes(StandardCharsets.UTF_8));
            con.setRequestProperty("Authorization", "Basic " + auth);
            con.setRequestProperty("Content-Type", "application/json");

            String payload = "{\"amount\":" + amountPaise +
                            ",\"currency\":\"INR\"}";
            try (OutputStream os = con.getOutputStream()) {
                os.write(payload.getBytes(StandardCharsets.UTF_8));
            }

            int code = con.getResponseCode();
         // ADD:
         InputStream cis = (code < 400) ? con.getInputStream() : con.getErrorStream();
         String cbody = new String(cis.readAllBytes(), StandardCharsets.UTF_8);
         System.out.println("[Capture] HTTP=" + code + " response=" + cbody);
            System.out.println("[Capture] paymentId=" + paymentId +
                              " amountPaise=" + amountPaise +
                              " response=" + code);

        } catch (Exception e) {
            System.out.println("[Capture] Error: " + e.getMessage());
        }
    }
    // ── COD order ─────────────────────────────────────────────────────────
    @SuppressWarnings("unchecked")
    private void handleCODOrder(HttpServletRequest req, HttpServletResponse resp)
            throws IOException, ServletException {
 
        HttpSession session = req.getSession(false);
        if (session == null) {
            resp.sendRedirect("login.jsp?msg=session_expired"); return;
        }
        Object cidObj = session.getAttribute("customerId");
        if (cidObj == null) {
            resp.sendRedirect("login.jsp?msg=session_expired"); return;
        }
        int customerId;
        try {
            customerId = (Integer) cidObj;
        } catch (ClassCastException e) {
            resp.sendRedirect("login.jsp?msg=session_expired"); return;
        }
 
        try {
            String customerName  = (String) session.getAttribute("fullName");
            String customerPhone = (String) session.getAttribute("phone");
            String notes         = (String) session.getAttribute("pendingNotes");
            if (customerName  == null) customerName  = "Customer";
            if (customerPhone == null) customerPhone = "";
 
            List<CartItem> items = (List<CartItem>) session.getAttribute("checkoutItems");
            BigDecimal subtotal  = (BigDecimal) session.getAttribute("cartTotal");
 
            if (items == null || items.isEmpty()) {
                session.setAttribute("paymentError", "Your cart is empty. Please add items before placing an order.");
                resp.sendRedirect("viewCart.jsp?msg=empty_cart"); return;
            }
            if (subtotal == null) {
                subtotal = BigDecimal.ZERO;
                for (CartItem ci : items) {
                    subtotal = subtotal.add(BigDecimal.valueOf(ci.getPrice() * ci.getQty()));
                }
            }
 
            BigDecimal delivCharge = (BigDecimal) session.getAttribute("deliveryCharge");
            if (delivCharge == null) delivCharge = BigDecimal.ZERO;
            BigDecimal grandTotal = subtotal.add(delivCharge);
 
            String deliveryAddr  = req.getParameter("delivery_address");
            String deliveryCity  = req.getParameter("delivery_city");
            String deliveryNotes = req.getParameter("notes");
            if (deliveryNotes == null || deliveryNotes.isEmpty()) deliveryNotes = notes;
            String shippingAddress = (deliveryAddr != null ? deliveryAddr : "") +
                                     (deliveryCity != null ? ", " + deliveryCity : "");
 
            BillDAO billDAO = new BillDAO();
            int billId = billDAO.createBillFromCart(
                    customerId, customerName, customerPhone,
                    "COD", items, deliveryNotes);
 
            if (billId <= 0) {
                session.setAttribute("paymentError", billId == -2
                    ? "Some items ran out of stock."
                    : "Order could not be placed.");
                resp.sendRedirect("checkout.jsp"); return;
            }
 
            billDAO.updateShippingAddress(billId, shippingAddress);
            billDAO.updateRazorpayDetails(billId, null, "COD_" + billId, "COD_NA",
                    delivCharge, (Double) session.getAttribute("distanceKm"));
 
            Payment payment = new Payment();
            payment.setOrderId(billId);
            payment.setCustomerId(customerId);
            payment.setPaymentMethod("COD");
            payment.setAmount(grandTotal);
            payment.setStatus("PENDING");
            payment.setTransactionId("COD_PENDING_" + billId);
            payment.setFailureReason("Cash to be collected on delivery");
            new PaymentDAO().recordPayment(payment);
 
            String dcParam = delivCharge.toPlainString();
            clearCheckoutSession(session);
            resp.sendRedirect("billReceipt.jsp?billId=" + billId + "&cod=true&dc=" + dcParam);
 
        } catch (Exception e) {
            e.printStackTrace();
            session.setAttribute("paymentError", "COD order failed: " + e.getMessage());
            resp.sendRedirect("checkout.jsp");
        }
    }
 
    // ── COD ONLINE PAYMENT at delivery time ───────────────────────────────
    // ── COD ONLINE PAYMENT — customer or delivery staff ───────────────────
    private void handleCodOnlinePayment(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        HttpSession session = req.getSession(false);
 
        // Allow: logged-in customer (paying their own bill) OR delivery staff / admin
        boolean isCustomer = session != null && session.getAttribute("customerId") != null;
        boolean isStaff    = session != null && (
            "delivery_staff".equals(session.getAttribute("role")) ||
            "staff".equals(session.getAttribute("role"))          ||
            "admin".equals(session.getAttribute("role"))
        );
 
        if (!isCustomer && !isStaff) {
            resp.sendError(HttpServletResponse.SC_UNAUTHORIZED); return;
        }
 
        try {
            int billId = Integer.parseInt(req.getParameter("billId"));
 
            // Security: if a customer is calling, verify the bill belongs to them
            if (isCustomer && !isStaff) {
                int customerId = (Integer) session.getAttribute("customerId");
                Bill ownerCheck = new BillDAO().getBillById(billId);
                if (ownerCheck == null || ownerCheck.getCustomerId() != customerId) {
                    resp.setContentType("application/json");
                    resp.getWriter().write("{\"error\":\"Unauthorised.\"}");
                    return;
                }
            }
 
            BigDecimal grandTotal = new BillDAO().getBillTotal(billId);
            if (grandTotal == null || grandTotal.compareTo(BigDecimal.ZERO) <= 0) {
                resp.setContentType("application/json");
                resp.getWriter().write("{\"error\":\"Could not retrieve order total.\"}");
                return;
            }
            long amountInPaise = grandTotal.multiply(BigDecimal.valueOf(100)).longValue();
 
            JSONObject orderReq = new JSONObject();
            orderReq.put("amount",   amountInPaise);
            orderReq.put("currency", CURRENCY);
            orderReq.put("receipt",  "cod_online_" + billId + "_" + System.currentTimeMillis());
 
            URL url = new URL("https://api.razorpay.com/v1/orders");
            HttpURLConnection conn = (HttpURLConnection) url.openConnection();
            conn.setRequestMethod("POST");
            conn.setRequestProperty("Content-Type", "application/json");
            String auth = Base64.getEncoder().encodeToString(
                    (RZP_KEY_ID + ":" + RZP_KEY_SECRET).getBytes(StandardCharsets.UTF_8));
            conn.setRequestProperty("Authorization", "Basic " + auth);
            conn.setDoOutput(true);
            try (OutputStream os = conn.getOutputStream()) {
                os.write(orderReq.toString().getBytes(StandardCharsets.UTF_8));
            }
 
            byte[] bytes = conn.getInputStream().readAllBytes();
            JSONObject rzpResp = new JSONObject(new String(bytes, StandardCharsets.UTF_8));
 
            JSONObject result = new JSONObject();
            result.put("rzp_order_id", rzpResp.getString("id"));
            result.put("key_id",       RZP_KEY_ID);
            result.put("amount",       amountInPaise);
            result.put("currency",     CURRENCY);
            result.put("bill_id",      billId);
 
            resp.setContentType("application/json;charset=UTF-8");
            resp.getWriter().write(result.toString());
 
        } catch (Exception e) {
            resp.setContentType("application/json");
            resp.getWriter().write("{\"error\":\"" + e.getMessage() + "\"}");
        }
    }
 
    // ── Payment FAILED recording ──────────────────────────────────────────
    private void handlePaymentFailed(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        HttpSession session = req.getSession(false);
        PaymentDAO paymentDAO = new PaymentDAO();
        try {
            Integer customerId = session != null ? (Integer) session.getAttribute("customerId") : null;
            String  rzpOrderId = req.getParameter("razorpay_order_id");
            String  reason     = req.getParameter("reason");
     
            int orderId = 0;
            try { orderId = paymentDAO.getOrderIdByRzpOrderId(rzpOrderId); } catch (Exception ignored) {}
     
            Payment payment = new Payment();
            payment.setOrderId(orderId);
            payment.setCustomerId(customerId != null ? customerId : 0);
            payment.setPaymentMethod("CARD");
            payment.setAmount(BigDecimal.ZERO);
            payment.setStatus("FAILED");
            payment.setRazorpayOrderId(rzpOrderId);
            payment.setFailureReason(reason);
            paymentDAO.recordPayment(payment);
     
            int attemptsLeft = MAX_PAYMENT_ATTEMPTS;
            if (orderId > 0) {
                int attempts = paymentDAO.incrementAttempts(orderId);
                attemptsLeft = MAX_PAYMENT_ATTEMPTS - attempts;
     
                // REQ-2: persist billId in session so myOrders.jsp retry button works
                if (session != null) {
                    session.setAttribute("retryBillId",  orderId);
                    String failMsg = attemptsLeft > 0
                        ? "Payment failed. You have " + attemptsLeft + " attempt(s) remaining."
                        : "Payment failed. Maximum retry attempts reached. Please contact support.";
                    session.setAttribute("paymentError", failMsg);
                }
     
                try {
                    String customerEmail = session != null ? (String) session.getAttribute("email") : null;
                    String customerName  = session != null ? (String) session.getAttribute("fullName") : "Customer";
                    if (customerEmail != null && !customerEmail.isEmpty()) {
                        final String fe  = customerEmail, fn = customerName;
                        final int    al  = Math.max(attemptsLeft, 0);
                        final String oid = String.valueOf(orderId), fr = reason;
                        new Thread(() ->
                            EmailService.sendPaymentFailureNotice(fe, fn, oid, fr, al,
                                SITE_URL + "/myOrders.jsp")  // ← link now points to myOrders
                        ).start();
                    }
                } catch (Exception ignored) {}
            } else if (session != null) {
                // No bill yet (failed before bill creation – e.g. first attempt, network drop)
                session.setAttribute("paymentError",
                        "Payment was not completed. Please try again.");
            }
     
        } catch (Exception e) {
            e.printStackTrace();
        }
        // REQ-2: Redirect to myOrders.jsp so the failure popup is shown
        resp.sendRedirect("myOrders.jsp");  // ← changed from status 200
    }
     
    // ── Razorpay webhook ──────────────────────────────────────────────────
    private void handleWebhook(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        try {
            byte[] bodyBytes = req.getInputStream().readAllBytes();
            String signature = req.getHeader("X-Razorpay-Signature");
            if (signature == null) { resp.setStatus(200); return; }
 
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(RZP_KEY_SECRET.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            byte[] hash = mac.doFinal(bodyBytes);
            StringBuilder sb = new StringBuilder();
            for (byte b : hash) sb.append(String.format("%02x", b));
            if (!sb.toString().equals(signature)) {
                resp.setStatus(HttpServletResponse.SC_UNAUTHORIZED); return;
            }
 
            JSONObject payload = new JSONObject(new String(bodyBytes, StandardCharsets.UTF_8));
            String event = payload.optString("event");
 
            if ("payment.captured".equals(event)) {
                String rzpPaymentId = payload.getJSONObject("payload")
                        .getJSONObject("payment").getJSONObject("entity").getString("id");
                new PaymentDAO().updatePaymentStatus(0, "SUCCESS", rzpPaymentId, null, null);
 
            } else if ("refund.created".equals(event)) {
                String rzpPaymentId = payload.getJSONObject("payload")
                        .getJSONObject("refund").getJSONObject("entity").getString("payment_id");
                new PaymentDAO().updatePaymentStatus(0, "REFUNDED", rzpPaymentId, null, "Razorpay refund");
            }
 
            resp.setStatus(200);
            resp.getWriter().write("{\"status\":\"ok\"}");
        } catch (Exception e) {
            resp.setStatus(200);
        }
    }
 
    // ── Helpers ───────────────────────────────────────────────────────────
    @SuppressWarnings("unchecked")
    private void handleWalletPayment(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
 
        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("customerId") == null) {
            resp.sendRedirect("login.jsp?msg=session_expired"); return;
        }
 
        try {
            int    customerId   = (Integer) session.getAttribute("customerId");
            String customerName = (String)  session.getAttribute("fullName");
            String customerPhone= (String)  session.getAttribute("phone");
            if (customerName  == null) customerName  = "";
            if (customerPhone == null) customerPhone = "";
 
            List<CartItem> items   = (List<CartItem>) session.getAttribute("checkoutItems");
            BigDecimal subtotal    = (BigDecimal) session.getAttribute("cartTotal");
            BigDecimal delivCharge = (BigDecimal) session.getAttribute("deliveryCharge");
            if (delivCharge == null) delivCharge = BigDecimal.ZERO;
 
            if (items == null || items.isEmpty()) {
                resp.sendRedirect("viewCart.jsp?msg=empty_cart"); return;
            }
            if (subtotal == null) {
                subtotal = BigDecimal.ZERO;
                for (CartItem ci : items)
                    subtotal = subtotal.add(BigDecimal.valueOf(ci.getPrice() * ci.getQty()));
            }
            BigDecimal grandTotal = subtotal.add(delivCharge);
 
            // Delivery details posted from checkout.jsp hidden form
            String deliveryAddr  = req.getParameter("delivery_address");
            String deliveryCity  = req.getParameter("delivery_city");
            String deliveryPhone = req.getParameter("delivery_phone");
            String notes         = req.getParameter("notes");
            String walletAmtStr  = req.getParameter("walletAmountUsed");
            double walletAmtUsed = grandTotal.doubleValue(); // full amount
            try { walletAmtUsed = Double.parseDouble(walletAmtStr != null ? walletAmtStr : "0"); }
            catch (NumberFormatException ignored) {}
 
            String shippingAddress = (deliveryAddr != null ? deliveryAddr : "") +
                                     (deliveryCity  != null ? ", " + deliveryCity : "");
 
            // Create the bill — same flow as COD/verify
            BillDAO billDAO = new BillDAO();
            int billId = billDAO.createBillFromCart(
                    customerId, customerName, customerPhone,
                    "WALLET", items, notes);
 
            if (billId <= 0) {
                session.setAttribute("paymentError", billId == -2
                    ? "Some items ran out of stock."
                    : "Order could not be saved. Please contact support.");
                resp.sendRedirect("checkout.jsp"); return;
            }
 
            billDAO.updateShippingAddress(billId, shippingAddress);
            billDAO.updateRazorpayDetails(billId, null,
                    "WALLET_" + billId, "WALLET_NA",
                    delivCharge, (Double) session.getAttribute("distanceKm"));
            billDAO.updatePaymentStatus(billId, "PAID");
 
            // Record in payments table
            Payment payment = new Payment();
            payment.setOrderId(billId);
            payment.setCustomerId(customerId);
            payment.setPaymentMethod("WALLET");
            payment.setAmount(grandTotal);
            payment.setStatus("SUCCESS");
            payment.setTransactionId("WALLET_" + billId + "_" + System.currentTimeMillis());
            new PaymentDAO().recordPayment(payment);
 
            String dcParam = delivCharge.toPlainString();
            clearCheckoutSession(session);
 
            // Redirect to receipt — same as online pay
            resp.sendRedirect("billReceipt.jsp?billId=" + billId + "&paid=true&dc=" + dcParam);
 
        } catch (Exception e) {
            e.printStackTrace();
            session.setAttribute("paymentError", "Wallet payment failed: " + e.getMessage());
            resp.sendRedirect("checkout.jsp");
        }
    }
 
    private String mapPaymentMethod(String rzpMethod) {
        if (rzpMethod == null) return "Online";
        switch (rzpMethod.toUpperCase()) {
            case "UPI":        return "UPI";
            case "NETBANKING": return "Net Banking";
            case "CARD":       return "Card";
            case "WALLET":     return "Wallet";
            default:           return "Online";
        }
    }
 
    private void clearCheckoutSession(HttpSession session) {
        session.removeAttribute("checkoutItems");
        session.removeAttribute("cartTotal");
        session.removeAttribute("cart");
        session.removeAttribute("rzpOrderId");
        session.removeAttribute("buyNow");
        session.removeAttribute("deliveryCharge");
        session.removeAttribute("distanceKm");
        session.removeAttribute("customerLat");
        session.removeAttribute("customerLng");
        session.removeAttribute("pendingPayMethod");
        session.removeAttribute("pendingNotes");
        session.removeAttribute("retryBillId");
    }
 
    private int getAttemptsSafe(int billId) {
        try { return new PaymentDAO().getAttemptCount(billId); }
        catch (Exception e) { return 0; }
    }
}